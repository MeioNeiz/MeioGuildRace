-- MeioGuildRace: the guild's levelling race. Roster.lua reads everyone's level from the
-- guild roster (works for members without the addon); Comms.lua shares XP, XP/h, played
-- time and dings with members who have it; Self.lua is what we share; UI.lua the window
-- and board, Track.lua the race track, Near.lua near me, Graph.lua history and replay.
--   db.guilds[guildKey].members[fullName] = { name, class, level, zone, online, seen,
--     dings = { [level] = time reached }, took = { [level] = played secs spent in it },
--     status = { at, level, xp, xpMax, rested, xph, played, levelPlayed, deaths, zone } }
--   status is what the member's own addon last sent; members without it have none.
--   person: key shared by one player's characters (from their A1 alt list)
--   db.guilds[guildKey].myChars[fullName] = true: our characters in that guild
--   db.guilds[guildKey].ahead[fullName] = true/false: ahead of us at the last check
--   db.guilds[guildKey].passes = { { at, name, theyPassed, away } } newest first
local addonName, G = ...
MeioGuildRace = G

G.TITLE = "MeioGuildRace"

-- scenarios swap in fixed clocks
function G.Now() return time() end
function G.Clock() return GetTime() end

function G.Print(msg)
  DEFAULT_CHAT_FRAME:AddMessage("|cffb090ff" .. G.TITLE .. ":|r " .. msg)
end

-- secret values (combat, chat lockdown) can't be compared or parsed
local canaccess = canaccessvalue or function() return true end
function G.Usable(v) return v ~= nil and canaccess(v) end

function G.Duration(sec)
  if not sec then return "-" end
  sec = math.max(0, math.floor(sec + 0.5))
  local d, h = math.floor(sec / 86400), math.floor(sec / 3600) % 24
  local m = math.floor(sec / 60) % 60
  if d > 0 then return ("%dd %dh"):format(d, h) end
  if h > 0 then return ("%dh %02dm"):format(h, m) end
  return math.max(1, m) .. "m"
end

function G.Ago(t)
  if not t then return "-" end
  local s = G.Now() - t
  if s < 3600 then return math.max(1, math.floor(s / 60)) .. "m ago" end
  if s < 86400 then return math.floor(s / 3600) .. "h ago" end
  return math.floor(s / 86400) .. "d ago"
end

function G.Count(n)
  if not n then return "-" end
  if n >= 1e4 then return ("%.1fk"):format(n / 1e3) end
  return BreakUpLargeNumbers(math.floor(n + 0.5))
end

function G.Short(full) return full and (full:match("^([^%-]+)") or full) end

function G.Coloured(m, text)
  local c = m.class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[m.class]
  text = text or G.Short(m.name)
  return c and c.WrapTextInColorCode and c:WrapTextInColorCode(text) or text
end

function G.Ordinal(n)
  local tail = (n % 100 >= 11 and n % 100 <= 13) and "th"
    or ({ "st", "nd", "rd" })[n % 10] or "th"
  return n .. tail
end

local events = CreateFrame("Frame")
local handlers = {}
function G.On(event, fn)
  if not handlers[event] then
    handlers[event] = {}
    events:RegisterEvent(event)
  end
  table.insert(handlers[event], fn)
end
events:SetScript("OnEvent", function(_, event, ...)
  for _, fn in ipairs(handlers[event]) do fn(...) end
end)

G.OPTIONS = {
  dingLine = { label = "guild level-ups in chat", default = true },
  share = { label = "share my progress", default = true },
  places = { label = "place numbers on the board", default = true },
  alts = { label = "alts as one row", default = true },
  nearMe = { label = "Near me tab", default = false },
  replay = { label = "race replay on the History tab", default = false },
}

function G.Option(key)
  local v = G.db and G.db.options[key]
  if v == nil then return G.OPTIONS[key].default end
  return v
end

function G.SetOption(key, on)
  G.db.options[key] = on
  if key == "share" and on and G.Comms then G.Comms.SendStatus(true) end
  if G.UI and G.UI.OptionChanged then G.UI.OptionChanged(key) end
end

G.On("ADDON_LOADED", function(name)
  if name ~= addonName then return end
  MeioGuildRaceDB = MeioGuildRaceDB or {}
  G.db = MeioGuildRaceDB
  G.db.guilds = G.db.guilds or {}
  G.db.options = G.db.options or {}
  -- the track is the default tab: a tab saved before it existed doesn't count
  if not G.db.trackTab then G.db.tab, G.db.trackTab = nil, true end
end)

-- Forever's GetNormalizedRealmName can answer "" (not only at login)
function G.Realm()
  local r = GetNormalizedRealmName and GetNormalizedRealmName()
  if r and r ~= "" then return r end
  r = select(2, UnitFullName("player"))
  if r and r ~= "" then return r end
  r = GetRealmName and GetRealmName()
  return r and (r:gsub("[%s%-]", "")) or ""
end

-- every name as "Name-Realm". Forever's roster gives "Name Realm" (a space); addon senders
-- "Name-Realm"; old saves "Name Realm-" (realm was "" then)
function G.FullName(name)
  if not name then return name end
  local short, realm = name:match("^([^%s%-]+)[%s%-](.*)$")
  if not short then return name .. "-" .. G.Realm() end
  realm = realm:gsub("[%s%-]", "")
  if realm == "" then realm = G.Realm() end
  return short .. "-" .. realm
end

function G.MyName() return G.FullName((UnitName("player"))) end

-- "Guild-Realm": the same guild name can exist on two realms
function G.GuildKey()
  if not (IsInGuild and IsInGuild()) then return nil end
  local name = GetGuildInfo("player")
  if not G.Usable(name) then return nil end
  return name .. "-" .. G.Realm(), name .. "-"
end

local function Newer(a, b) return (a and a.at or 0) >= (b and b.at or 0) and a or b end

local function Merge(into, from)
  for _, k in ipairs({ "dings", "took" }) do
    into[k] = into[k] or {}
    for lvl, v in pairs(from[k] or {}) do
      if into[k][lvl] == nil then into[k][lvl] = v end
    end
  end
  for _, k in ipairs({ "level", "announced", "seen" }) do
    if from[k] and (not into[k] or from[k] > into[k]) then into[k] = from[k] end
  end
  into.status = Newer(into.status, from.status)
  for k, v in pairs(from) do
    if into[k] == nil then into[k] = v end
  end
end

-- one entry per player: saves from before G.FullName had a member twice (roster and self)
local function Normalise(g)
  local keys = {}
  for key in pairs(g.members) do keys[#keys + 1] = key end
  for _, key in ipairs(keys) do
    local full = G.FullName(key)
    if full ~= key then
      local m = g.members[key]
      g.members[key] = nil
      m.name = full
      if g.members[full] then Merge(g.members[full], m) else g.members[full] = m end
    end
  end
  -- saved account-wide: an alt's entry still says mine
  local me = G.MyName()
  for key, m in pairs(g.members) do m.mine = key == me or nil end
  g.myChars = g.myChars or {}
  g.myChars[me] = true
end

local normalised = {}
function G.Guild()
  local key, oldKey = G.GuildKey()
  if not (key and G.db) then return nil end
  local g = G.db.guilds[key]
  if not g and G.db.guilds[oldKey] then
    g = G.db.guilds[oldKey]
    G.db.guilds[oldKey] = nil
    G.db.guilds[key] = g
  end
  if not g then
    g = { members = {} }
    G.db.guilds[key] = g
  end
  if not normalised[key] then
    normalised[key] = true
    Normalise(g)
  end
  return g, key
end

function G.Member(full, create)
  local g = G.Guild()
  if not g then return nil end
  local m = g.members[full]
  if not m and create then
    m = { name = full, dings = {}, took = {} }
    g.members[full] = m
  end
  return m
end

-- level plus the part of it done, for ranking; members without the addon count from the
-- start of their level (exact = false)
function G.Progress(m)
  local s = m.status
  if s and s.level == m.level and s.xpMax and s.xpMax > 0 then
    return m.level + s.xp / s.xpMax, true
  end
  return m.level or 0, false
end

local function Ahead(a, b)
  local pa, pb = G.Progress(a), G.Progress(b)
  if pa ~= pb then return pa > pb end
  return a.name < b.name
end

-- the other characters folded into a board row, best first
local altsOf = setmetatable({}, { __mode = "k" })
function G.AltsOf(m) return altsOf[m] end

-- the character that stands for a player: you as you are now, else the one online, else
-- the furthest on
local function Better(a, b)
  if a.mine ~= b.mine then return a.mine end
  if (a.online or false) ~= (b.online or false) then return a.online end
  return Ahead(a, b)
end

-- everyone in the guild's last roster read, leader first; one row per player when their
-- alts are known (ours always, others' from their A1 list)
function G.Board()
  local g = G.Guild()
  local list = {}
  if not g then return list end
  wipe(altsOf)
  local group = G.Option("alts")
  local people = {}
  for key, m in pairs(g.members) do
    if m.inRoster and m.level then
      local who = group and ((g.myChars or {})[key] and "@me" or m.person) or nil
      if who then
        people[who] = people[who] or {}
        table.insert(people[who], m)
      else
        list[#list + 1] = m
      end
    end
  end
  for _, chars in pairs(people) do
    table.sort(chars, Better)
    local rep = chars[1]
    list[#list + 1] = rep
    local rest = {}
    for i = 2, #chars do rest[#rest + 1] = chars[i] end
    table.sort(rest, Ahead)
    altsOf[rep] = #rest > 0 and rest or nil
  end
  table.sort(list, Ahead)
  return list
end

-- who passed us and whom we passed: the board's order against the last check. away: the
-- first roster read of a session, so it happened while we were offline
local PASSES_KEPT = 20
local SWAP_BACK = 15 * 60 -- a pass undone this soon was two runners neck and neck
function G.CheckPasses(away)
  local g = G.Guild()
  if not g then return end
  local board = G.Board()
  local me = G.Member(G.MyName())
  local myPlace = me and tIndexOf(board, me)
  if not myPlace then return end
  local old = g.ahead
  g.ahead = {}
  g.passes = g.passes or {}
  for i, m in ipairs(board) do
    if m ~= me then
      local now = i < myPlace
      g.ahead[m.name] = now
      if old and old[m.name] ~= nil and old[m.name] ~= now then
        local last = g.passes[1]
        if last and last.name == m.name and last.theyPassed ~= now
            and G.Now() - last.at < SWAP_BACK then
          table.remove(g.passes, 1)
        else
          table.insert(g.passes, 1, { at = G.Now(), name = m.name, theyPassed = now,
            away = away or nil })
          g.passes[PASSES_KEPT + 1] = nil
        end
      end
    end
  end
end

G.On("PLAYER_LOGIN", function()
  C_Timer.NewTicker(30, function()
    if G.Self then G.Self.Update() end
    G.CheckPasses()
  end)
end)

---------------------------------------------------------------------------- slash
local function Cmd(text) return "|cffffd100" .. text .. "|r" end
local function OnOff(on) return on and "|cff80ff80on|r" or "|cffff8080off|r" end
local function Now(key) return " (now " .. (G.Option(key) and "on" or "off") .. ")" end

local HELP = {
  { "/race", "open or close the race track" },
  { "/race board", "everyone as a table: level, XP bar, gap and zone" },
  { "/race history", "the level history graph" },
  { "/race ding on||off", function()
    return "a chat line when someone in the guild levels up" .. Now("dingLine")
  end },
  { "/race share on||off", function()
    return "send your XP, XP per hour and played time to guildmates with the addon"
      .. Now("share")
  end },
  { "/race places on||off", function()
    return "place numbers (1st, 2nd...) on the board; off shows only how far apart you are"
      .. Now("places")
  end },
  { "/race alts on||off", function()
    return "one row per player: their alts in the guild fold into it" .. Now("alts")
  end },
  { "/race near on||off", function()
    return "a Near me tab: you, the 2 ahead and 2 behind, and who passed whom"
      .. Now("nearMe")
  end },
  { "/race replay on||off", function()
    return "History as a race replay: lines to 60 that cross where one overtakes another"
      .. Now("replay")
  end },
  { "/race reset", "put the window back in the middle of the screen" },
}

local function Help()
  G.Print("your guild's levelling as a race you can watch: runners, overtakes, milestones")
  for _, h in ipairs(HELP) do
    local text = h[2]
    if type(text) == "function" then text = text() end
    DEFAULT_CHAT_FRAME:AddMessage("  " .. Cmd(h[1] --[[@as string]]) .. " - " .. text)
  end
  DEFAULT_CHAT_FRAME:AddMessage("  Settings: Esc > Options > AddOns > " .. G.TITLE .. " ("
    .. Cmd("/race settings") .. ")")
end

local function OptionCmd(key, word, typed)
  local on
  if word == "on" then on = true
  elseif word == "off" then on = false
  elseif word == "" then on = not G.Option(key)
  else
    G.Print('unknown command "' .. typed .. '"')
    return Help()
  end
  G.SetOption(key, on)
  G.Print(G.OPTIONS[key].label .. " " .. OnOff(on))
end

function G.ResetWindow()
  G.UI.ResetPosition()
  G.Print("window moved back to the middle of the screen")
end

local commands = {
  help = Help,
  ["?"] = Help,
  ding = function(rest) return OptionCmd("dingLine", rest:lower(), "ding " .. rest) end,
  share = function(rest) return OptionCmd("share", rest:lower(), "share " .. rest) end,
  places = function(rest)
    OptionCmd("places", rest:lower(), "places " .. rest)
    if G.UI then G.UI.Dirty() end
  end,
  alts = function(rest)
    OptionCmd("alts", rest:lower(), "alts " .. rest)
    if G.UI then G.UI.Dirty() end
  end,
  near = function(rest)
    OptionCmd("nearMe", rest:lower(), "near " .. rest)
    if G.Option("nearMe") then G.UI.Show("near") end
  end,
  replay = function(rest)
    OptionCmd("replay", rest:lower(), "replay " .. rest)
    if G.Option("replay") then G.UI.Show("history") end
  end,
  board = function() G.UI.Show("race") end,
  history = function() G.UI.Show("history") end,
  graph = function() G.UI.Show("history") end,
  reset = function() G.ResetWindow() end,
  settings = function() G.OpenSettings() end,
  options = function() G.OpenSettings() end,
}

local function Slash(msg)
  local cmd, rest = (msg or ""):match("^%s*(%S*)%s*(.-)%s*$")
  cmd = cmd:lower()
  if cmd == "" then return G.UI.Toggle() end
  local fn = commands[cmd]
  if fn then return fn(rest) end
  G.Print('unknown command "' .. cmd .. '"')
  Help()
end

SLASH_MEIOGUILDRACE1 = "/race"
SLASH_MEIOGUILDRACE2 = "/guildrace"
SlashCmdList.MEIOGUILDRACE = Slash

function MeioGuildRace_OnAddonCompartmentClick() G.UI.Toggle() end
