-- Everyone's level, class, zone and online state from the guild roster, so the board works
-- for members without the addon. A level that goes up between two reads is a ding; the
-- first read after login only compares with what we saved, for "since you last played".
local _, G = ...
local R = {}
G.Roster = R

local READ_EVERY = 5 -- GUILD_ROSTER_UPDATE comes in bursts
local ASK_EVERY = 60
local lastRead, baseline = -math.huge, false
G.since = {} -- { { m, from, to } } levels gained while we were away, this session

-- rank on the board (1 = leader) and the gap to someone, in levels
function G.Place(m)
  for i, x in ipairs(G.Board()) do
    if x == m then return i end
  end
end

local function GapLine(m)
  local board = G.Board()
  local place = G.Place(m)
  if not place then return "" end
  local me = G.Member(G.MyName())
  local text = " - now " .. G.Ordinal(place) .. " of " .. #board
  if me and me ~= m and me.level then
    local d = G.Progress(m) - G.Progress(me)
    if math.abs(d) >= 0.05 then
      text = text .. (", %.1f levels %s you"):format(math.abs(d),
        d > 0 and "ahead of" or "behind")
    end
  end
  return text
end

-- m reached level; took: played time spent in the level before, when they shared it
function G.Dinged(m, level, took)
  if m.mine then return end
  m.dings[level] = m.dings[level] or G.Now()
  if took then m.took[level - 1] = took end
  if (m.announced or 0) >= level then return end
  m.announced = level
  if baseline and G.UI then G.UI.Flash(m) end
  if not (baseline and G.Option("dingLine")) then return end
  local line = G.Coloured(m) .. " reached level " .. level
  if took then line = line .. " (" .. G.Duration(took) .. " at " .. (level - 1) .. ")" end
  G.Print(line .. GapLine(m))
  if G.UI then G.UI.Dirty() end
end

local function Read()
  local g = G.Guild()
  if not (g and GetNumGuildMembers and GetGuildRosterInfo) then return end
  local count = GetNumGuildMembers()
  -- empty right after login; the full roster's event follows
  if not G.Usable(count) or count == 0 then return end
  lastRead = G.Clock()
  for _, m in pairs(g.members) do m.inRoster = nil end
  local first = not baseline
  local dinged = {}
  for i = 1, count do
    local ok, name, _, _, level, _, zone, _, _, online, _, class = pcall(GetGuildRosterInfo, i)
    if ok and G.Usable(name) and G.Usable(level) and level > 0 then
      local full = G.FullName(name)
      local m = G.Member(full, true)
      local old = m.level
      m.class = G.Usable(class) and class or m.class
      m.zone = G.Usable(zone) and zone or m.zone
      m.online = G.Usable(online) and online or false
      m.inRoster = true
      if m.online then m.seen = G.Now() end
      -- the roster lags behind a ding their addon already announced; levels never drop
      m.level = math.max(level, old or 0)
      if full == G.MyName() then m.mine = true end
      if old and level > old and not m.mine then
        if first then
          -- when they dinged while we were away is unknown unless their addon says
          table.insert(G.since, { m = m, from = old, to = level })
        else
          dinged[#dinged + 1] = m
        end
      end
      if dinged[#dinged] ~= m then m.announced = math.max(m.announced or 0, level) end
    end
  end
  baseline = true
  G.Self.Update()
  -- after the whole roster is in, so places count everyone
  for _, m in ipairs(dinged) do G.Dinged(m, m.level) end
  G.CheckPasses(first)
  table.sort(G.since, function(a, b) return a.to - a.from > b.to - b.from end)
  if G.UI then G.UI.Dirty() end
end

function R.Ask()
  if C_GuildInfo and C_GuildInfo.GuildRoster then C_GuildInfo.GuildRoster()
  elseif GuildRoster then GuildRoster() end
end

function R.Read() Read() end

G.On("GUILD_ROSTER_UPDATE", function()
  if G.Clock() - lastRead < READ_EVERY then
    C_Timer.After(READ_EVERY, function()
      if G.Clock() - lastRead >= READ_EVERY then Read() end
    end)
    return
  end
  Read()
end)

G.On("PLAYER_GUILD_UPDATE", function() R.Ask() end)

G.On("PLAYER_LOGIN", function()
  C_Timer.After(2, R.Ask)
  C_Timer.NewTicker(ASK_EVERY, R.Ask)
end)
