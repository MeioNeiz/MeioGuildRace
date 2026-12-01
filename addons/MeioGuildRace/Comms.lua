-- Hidden guild addon channel, one prefix. Messages are "<kind><version>;field;field...":
--   S1;class;level;xp;xpMax;rested;xph;played;levelPlayed;deaths;zone   status
--   D1;level;took                                                    I dinged
--   H1;level=dingTime/took,...                                       my level history
--   Q1;wantHistory                                                   everyone: your status?
--   A1;Name-Realm,Name-Realm,...                                     my characters here
-- Sends wait out combat and chat lockdown (secret-value rules on this client) and space
-- themselves out; a throttled or locked-down send is retried, never dropped.
local _, G = ...
local C = {}
G.Comms = C

C.PREFIX = "MeioGR"
local VERSION = 1
local SPACING = 1.2 -- seconds between our sends
local STATUS_EVERY = 300
local HISTORY_CHUNK = 220

local queue = {} -- messages waiting, oldest first; status replaces a waiting status
local lastSend, lastStatus, lastAsk = -math.huge, -math.huge, -math.huge
local sentXP, historySent
local flushing

local function Blocked()
  if InCombatLockdown and InCombatLockdown() then return true end
  local CI = C_ChatInfo
  if CI and CI.InChatMessagingLockdown and CI.InChatMessagingLockdown() then return true end
  return false
end

local RETRY = {}
if Enum and Enum.SendAddonMessageResult then
  local E = Enum.SendAddonMessageResult
  for _, k in ipairs({ "AddonMessageThrottle", "ChannelThrottle", "AddOnMessageLockdown" }) do
    if E[k] then RETRY[E[k]] = true end
  end
end

local Flush
local function Later(secs)
  if flushing then return end
  flushing = true
  C_Timer.After(secs, function() flushing = false Flush() end)
end

Flush = function()
  if #queue == 0 then return end
  if not (IsInGuild and IsInGuild()) then wipe(queue) return end
  if Blocked() then return Later(5) end
  local wait = lastSend + SPACING - G.Clock()
  if wait > 0 then return Later(wait) end
  local msg = table.remove(queue, 1)
  local result = C_ChatInfo.SendAddonMessage(C.PREFIX, msg, "GUILD")
  if RETRY[result] then
    table.insert(queue, 1, msg)
    return Later(10)
  end
  lastSend = G.Clock()
  if #queue > 0 then Later(SPACING) end
end

local function Send(msg, replaceKind)
  if replaceKind then
    for i = #queue, 1, -1 do
      if queue[i]:sub(1, 1) == replaceKind then table.remove(queue, i) end
    end
  end
  queue[#queue + 1] = msg
  Flush()
end

local function Clean(s) return (tostring(s or ""):gsub("[;,=/]", " ")) end
local function Num(v) return v and tostring(math.floor(v + 0.5)) or "" end

function C.SendStatus(force)
  if not G.Option("share") then return end
  local s = G.Self.Status()
  if not s then return end
  if not force then
    local since = G.Clock() - lastStatus
    if since < STATUS_EVERY or (s.xp == sentXP and since < STATUS_EVERY * 3) then return end
  end
  sentXP, lastStatus = s.xp, G.Clock()
  local _, class = UnitClass("player")
  Send(table.concat({ "S" .. VERSION, class or "", s.level, s.xp, s.xpMax, s.rested or 0,
    Num(s.xph), Num(s.played), Num(s.levelPlayed), s.deaths or 0, Clean(s.zone) }, ";"), "S")
end

function C.SendHistory()
  if not G.Option("share") then return end
  local dings, took = G.Self.Dings(), G.Self.Took()
  local levels = {}
  for l in pairs(dings) do levels[l] = true end
  for l in pairs(took) do levels[l] = true end
  local sorted = {}
  for l in pairs(levels) do sorted[#sorted + 1] = l end
  table.sort(sorted)
  local parts, len = {}, 0
  local function Out()
    if #parts > 0 then Send("H" .. VERSION .. ";" .. table.concat(parts, ",")) end
    wipe(parts)
    len = 0
  end
  for _, l in ipairs(sorted) do
    local p = l .. "=" .. Num(dings[l]) .. "/" .. Num(took[l])
    if len + #p > HISTORY_CHUNK then Out() end
    parts[#parts + 1] = p
    len = len + #p + 1
  end
  Out()
  historySent = true
end

function C.SendDing(level, took)
  if not G.Option("share") then return end
  Send(table.concat({ "D" .. VERSION, level, Num(took) }, ";"))
end

-- our characters in this guild, so others can fold them into one row
function C.SendAlts()
  if not G.Option("share") then return end
  local g = G.Guild()
  local names = {}
  for name in pairs(g and g.myChars or {}) do names[#names + 1] = Clean(name) end
  if #names < 2 then return end
  table.sort(names)
  Send("A" .. VERSION .. ";" .. table.concat(names, ","), "A")
end

-- at most once a minute; the first ask of a session wants everyone's history too
function C.Ask()
  if G.Clock() - lastAsk < 60 then return end
  lastAsk = G.Clock()
  Send("Q" .. VERSION .. ";" .. (C.askedHistory and 0 or 1), "Q")
  C.askedHistory = true
end

---------------------------------------------------------------------------- receive
local function Split(s, sep)
  local out = {}
  for field in (s .. sep):gmatch("(.-)" .. sep) do out[#out + 1] = field end
  return out
end

local HANDLERS = {}

HANDLERS.S = function(m, f)
  local level = tonumber(f[3])
  if not level then return end
  if f[2] ~= "" then m.class = f[2] end
  local old = m.level
  m.status = { at = G.Now(), level = level, xp = tonumber(f[4]) or 0,
    xpMax = tonumber(f[5]) or 0, rested = tonumber(f[6]) or 0, xph = tonumber(f[7]),
    played = tonumber(f[8]), levelPlayed = tonumber(f[9]), deaths = tonumber(f[10]) or 0,
    zone = f[11] }
  m.level, m.online, m.seen, m.inRoster = level, true, G.Now(), true
  if f[11] and f[11] ~= "" then m.zone = f[11] end
  if old and level > old then G.Dinged(m, level) end
end

HANDLERS.D = function(m, f)
  local level = tonumber(f[2])
  if not level then return end
  m.level = math.max(m.level or 0, level)
  m.inRoster = true
  G.Dinged(m, level, tonumber(f[3]))
end

HANDLERS.H = function(m, f)
  for _, p in ipairs(Split(f[2] or "", ",")) do
    local l, t, took = p:match("^(%d+)=(%d*)/(%d*)$")
    l = tonumber(l)
    if l then
      if tonumber(t) then m.dings[l] = tonumber(t) end
      if tonumber(took) then m.took[l] = tonumber(took) end
    end
  end
  m.announced = math.max(m.announced or 0, m.level or 0)
end

-- the sender's characters share one person key; lists that overlap join up
HANDLERS.A = function(m, f)
  local g = G.Guild()
  local names, keys = { [m.name] = true }, {}
  for _, n in ipairs(Split(f[2] or "", ",")) do
    if n ~= "" then
      local full = G.FullName(n)
      if not (g.myChars and g.myChars[full]) then names[full] = true end
    end
  end
  local person = m.name
  for full in pairs(names) do
    local x = g.members[full]
    if x and x.person then keys[x.person] = true end
    if full < person then person = full end
  end
  for key in pairs(keys) do if key < person then person = key end end
  for key, x in pairs(g.members) do
    if names[key] or (x.person and keys[x.person]) then x.person = person end
  end
  for full in pairs(names) do
    local x = G.Member(full, true)
    x.person = person
  end
end

HANDLERS.Q = function(_, f)
  -- spread the replies so a whole guild doesn't answer in the same second
  local wantHistory = f[2] == "1"
  C_Timer.After(1 + math.random() * 4, function()
    C.SendStatus(true)
    if wantHistory or not historySent then C.SendHistory() C.SendAlts() end
  end)
end

function C.Receive(prefix, text, channel, sender)
  if not (G.Usable(prefix) and G.Usable(text) and G.Usable(sender)) then return end
  if prefix ~= C.PREFIX or channel ~= "GUILD" then return end
  local full = G.FullName(sender)
  if full == G.MyName() then return end
  local f = Split(text, ";")
  local kind, ver = (f[1] or ""):match("^(%a)(%d+)$")
  if not (kind and HANDLERS[kind]) or tonumber(ver) ~= VERSION then return end
  local m = G.Member(full, true)
  if not m then return end
  m.hasAddon = true
  HANDLERS[kind](m, f)
  if kind == "S" or kind == "D" then G.CheckPasses() end
  if G.UI then G.UI.Dirty() end
end

G.On("CHAT_MSG_ADDON", C.Receive)

G.On("PLAYER_LOGIN", function()
  if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then
    C_ChatInfo.RegisterAddonMessagePrefix(C.PREFIX)
  end
  C_Timer.After(8, function()
    C.Ask()
    C.SendStatus(true)
  end)
  C_Timer.NewTicker(60, function() C.SendStatus(false) end)
end)

G.On("PLAYER_LEVEL_UP", function(newLevel)
  if not G.Usable(newLevel) then return end
  -- after Self.lua has stored the level time and the XP has moved on
  C_Timer.After(2, function()
    local me = G.Member(G.MyName())
    C.SendDing(newLevel, me and me.took[newLevel - 1])
    C.SendStatus(true)
  end)
end)

G.On("PLAYER_REGEN_ENABLED", function() Flush() end)
