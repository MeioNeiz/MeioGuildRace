-- What we share about ourselves: XP, rested, XP/h, played time, deaths this level, dings.
-- MeioStats, when loaded, has the better numbers (AFK left out of XP/h, exact level times);
-- without it a small tracker here does the same job roughly.
local _, G = ...
local S = {}
G.Self = S

local RATE_WINDOW = 900
local gains = {} -- { t = G.Clock(), xp }
local lastXP, lastLevel
local sessionStart
local played -- { total, level, at = G.Clock() } from TIME_PLAYED_MSG
local deaths = 0

local function Stats() return MeioStats and MeioStats.Level end

function S.XPH()
  local L = Stats()
  if L and L.Rates then
    local ok, now, sess = pcall(L.Rates)
    if ok then return (now and now > 0) and now or sess end
  end
  local now = G.Clock()
  local span = math.min(RATE_WINDOW, now - (sessionStart or now))
  if span < 60 then return nil end
  local sum = 0
  for i = #gains, 1, -1 do
    if now - gains[i].t > RATE_WINDOW then break end
    sum = sum + gains[i].xp
  end
  return sum / span * 3600
end

function S.Played()
  local L = Stats()
  local total = L and L.PlayedNow and L.PlayedNow()
  if total then
    local rec = MeioStatsCharDB and MeioStatsCharDB.levels
      and MeioStatsCharDB.levels[UnitLevel("player")]
    local level = rec and rec.startPlayed and total - rec.startPlayed
    return total, level
  end
  if not played then return nil end
  local d = G.Clock() - played.at
  return played.total + d, played.level + d
end

-- played secs of a level just finished; at PLAYER_LEVEL_UP MeioStats may already have opened
-- the new level's record, so read the finished level's own one
local function FinishedTook(level)
  local rec = MeioStatsCharDB and MeioStatsCharDB.levels and MeioStatsCharDB.levels[level]
  local total = Stats() and Stats().PlayedNow and Stats().PlayedNow()
  if rec and rec.played and rec.done then return rec.played end
  if rec and rec.startPlayed and total then return total - rec.startPlayed end
  if played then return played.level + G.Clock() - played.at end
end

function S.Deaths()
  local rec = MeioStatsCharDB and MeioStatsCharDB.levels
    and MeioStatsCharDB.levels[UnitLevel("player")]
  return rec and rec.deaths or deaths
end

-- nil when the numbers are secret right now (try again later)
function S.Status()
  local xp, xpMax, level = UnitXP("player"), UnitXPMax("player"), UnitLevel("player")
  if not (G.Usable(xp) and G.Usable(xpMax) and G.Usable(level)) then return nil end
  local rested = GetXPExhaustion and GetXPExhaustion() or 0
  if not G.Usable(rested) then rested = 0 end
  local total, inLevel = S.Played()
  local zone = GetRealZoneText and GetRealZoneText() or ""
  if not G.Usable(zone) then zone = "" end
  return { at = G.Now(), level = level, xp = xp, xpMax = xpMax, rested = rested or 0,
    xph = S.XPH(), played = total, levelPlayed = inLevel, deaths = S.Deaths(), zone = zone }
end

-- played time of each finished level, from MeioStats' history when there is one
function S.Took()
  local took = {}
  local levels = MeioStatsCharDB and MeioStatsCharDB.levels
  if levels then
    for lvl, rec in pairs(levels) do
      if rec.done and rec.played then took[lvl] = rec.played end
    end
  end
  local me = G.Member(G.MyName())
  if me then
    for lvl, secs in pairs(me.took) do took[lvl] = took[lvl] or secs end
  end
  return took
end

-- when each level was reached: MeioStats marks the level done at the ding
function S.Dings()
  local dings = {}
  local levels = MeioStatsCharDB and MeioStatsCharDB.levels
  if levels then
    for lvl, rec in pairs(levels) do
      if rec.dinged then dings[lvl + 1] = rec.dinged end
    end
  end
  local me = G.Member(G.MyName())
  if me then
    for lvl, t in pairs(me.dings) do dings[lvl] = dings[lvl] or t end
  end
  return dings
end

-- our own row on the board, kept current without waiting for the roster
function S.Update()
  local me = G.Member(G.MyName(), true)
  if not me then return end
  local s = S.Status()
  if not s then return me end
  me.status = s
  local _, class = UnitClass("player")
  me.class, me.level, me.zone, me.online = class, s.level, s.zone, true
  me.seen, me.inRoster, me.mine = G.Now(), true, true
  for lvl, t in pairs(S.Dings()) do me.dings[lvl] = me.dings[lvl] or t end
  for lvl, secs in pairs(S.Took()) do me.took[lvl] = secs end
  return me
end

G.On("PLAYER_ENTERING_WORLD", function()
  sessionStart = sessionStart or G.Clock()
  lastXP, lastLevel = UnitXP("player"), UnitLevel("player")
end)

G.On("PLAYER_XP_UPDATE", function(unit)
  if unit and unit ~= "player" then return end
  local xp, level = UnitXP("player"), UnitLevel("player")
  if not (G.Usable(xp) and G.Usable(level)) then return end
  if lastXP and level == lastLevel and xp > lastXP then
    gains[#gains + 1] = { t = G.Clock(), xp = xp - lastXP }
  elseif lastXP and level > (lastLevel or level) then
    gains[#gains + 1] = { t = G.Clock(), xp = xp }
  end
  lastXP, lastLevel = xp, level
end)

G.On("TIME_PLAYED_MSG", function(total, levelTime)
  if G.Usable(total) and G.Usable(levelTime) then
    played = { total = total, level = levelTime, at = G.Clock() }
  end
end)

G.On("PLAYER_DEAD", function() deaths = deaths + 1 end)

G.On("PLAYER_LEVEL_UP", function(newLevel)
  if not G.Usable(newLevel) then return end
  local me = G.Member(G.MyName(), true)
  if not me then return end
  local took = FinishedTook(newLevel - 1)
  if took then me.took[newLevel - 1] = took end
  me.dings[newLevel] = G.Now()
  me.level = newLevel
  deaths = 0
  if played then played = { total = played.total + G.Clock() - played.at, level = 0,
    at = G.Clock() } end
  if G.UI then G.UI.Flash(me) end
end)
