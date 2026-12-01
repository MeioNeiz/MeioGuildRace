-- The window and its Board tab: one row per guild member, leader first. Level and zone come
-- from the roster for everyone; the XP bar only for members whose addon shares it; XP per
-- hour, ding in and last ding on the row tooltip. Tabs: Track (Track.lua, the default),
-- Board (here), Near me (Near.lua, an extra) and History (Graph.lua).
local _, G = ...
local UI = {}
G.UI = UI

local W, H = 700, 470
local ROW_H = 22
local ROWS = 14
local FRESH = 20 * 60 -- a status older than this is too old for XP/h and time to level
local TABS = { "track", "race", "near", "history" }
local TITLES = { track = "Track", race = "Board", near = "Near me", history = "History" }
local TAB_OPTION = { near = "nearMe" } -- extras: their tab shows only when turned on
UI.pages = {}
UI.H = H

local COLS = {
  { key = "place", label = "#", w = 22, justify = "RIGHT" },
  { key = "name", label = "Name", w = 120, justify = "LEFT" },
  { key = "level", label = "Lvl", w = 26, justify = "RIGHT" },
  { key = "bar", label = "XP", w = 200, justify = "CENTER" },
  { key = "gap", label = "Gap", w = 56, justify = "RIGHT" },
  { key = "zone", label = "Where", w = 200, justify = "LEFT" },
}
local GAP = 6

local frame, current, ticker
local rows, offset = {}, 0

local MUTED, GOOD = "|cff999999", "|cff80ff80"
local NEAR = 1 -- levels either side of you that count as "near"
local FILTERS = { { "all", "All" }, { "online", "Online" }, { "near", "Close by" } }

-- within NEAR levels of you: the catch-up framing (who can you group with, who to help)
local function Near(m, me)
  return me and m ~= me and math.abs(G.Progress(m) - G.Progress(me)) <= NEAR
end
UI.IsNear = Near

local function Fresh(m)
  local s = m.status
  return s and s.level == m.level and m.online and G.Now() - s.at < FRESH and s or nil
end

local function ETA(m)
  local s = Fresh(m)
  if not (s and s.xph and s.xph > 0) then return nil end
  return (s.xpMax - s.xp) / s.xph * 3600
end

local function GapText(m, leader)
  if m == leader then return GOOD .. "leader|r" end
  local pm, exact1 = G.Progress(m)
  local pl, exact2 = G.Progress(leader)
  local d = pl - pm
  if exact1 and exact2 then return ("-%.1f"):format(d) end
  -- level only: counted from the start of their level, so muted
  return MUTED .. ("-%d"):format(math.floor(d + 0.5)) .. "|r"
end

------------------------------------------------------------------------------ rows
local function NewRow(parent, i)
  local row = CreateFrame("Button", nil, parent)
  row:SetHeight(ROW_H)
  row:SetPoint("TOPLEFT", 0, -(i - 1) * ROW_H - 20)
  row:SetPoint("RIGHT")
  row.member = nil -- the member shown, set by FillRow
  row.bg = row:CreateTexture(nil, "BACKGROUND")
  row.bg:SetAllPoints()
  row.bg:SetColorTexture(1, 1, 1, i % 2 == 0 and 0.04 or 0)
  row.cells = {}
  local x = 4
  for _, c in ipairs(COLS) do
    if c.key == "bar" then
      local bar = CreateFrame("StatusBar", nil, row)
      bar:SetPoint("LEFT", x, 0)
      bar:SetSize(c.w, 12)
      bar:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
      bar:SetStatusBarColor(0.58, 0.0, 0.55)
      bar:SetMinMaxValues(0, 1)
      local back = bar:CreateTexture(nil, "BACKGROUND")
      back:SetAllPoints()
      back:SetColorTexture(0, 0, 0, 0.5)
      bar.rested = bar:CreateTexture(nil, "ARTWORK", nil, -1)
      bar.rested:SetTexture("Interface\\TargetingFrame\\UI-StatusBar")
      bar.rested:SetVertexColor(0.0, 0.39, 0.88, 0.6)
      bar.rested:SetPoint("TOP")
      bar.rested:SetPoint("BOTTOM")
      bar.text = bar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
      bar.text:SetPoint("CENTER")
      row.bar = bar
    else
      local fs = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
      fs:SetPoint("LEFT", x, 0)
      fs:SetWidth(c.w)
      fs:SetJustifyH(c.justify)
      fs:SetWordWrap(false)
      row.cells[c.key] = fs
    end
    x = x + c.w + GAP
  end
  row:SetScript("OnEnter", function() UI.Tooltip(row, row.member) end)
  row:SetScript("OnLeave", function() GameTooltip:Hide() end)
  return row
end

local function FillBar(bar, m)
  local s = m.status and m.status.level == m.level and m.status
  if not (s and s.xpMax and s.xpMax > 0) then
    bar:SetValue(0)
    bar.rested:Hide()
    bar.text:SetText(MUTED .. "level only|r")
    return
  end
  local f = s.xp / s.xpMax
  bar:SetValue(f)
  local r = math.min(1, (s.xp + (s.rested or 0)) / s.xpMax) - f
  if r > 0.005 then
    local w = bar:GetWidth()
    bar.rested:ClearAllPoints()
    bar.rested:SetPoint("TOPLEFT", bar, "TOPLEFT", w * f, 0)
    bar.rested:SetPoint("BOTTOMLEFT", bar, "BOTTOMLEFT", w * f, 0)
    bar.rested:SetWidth(w * r)
    bar.rested:Show()
  else
    bar.rested:Hide()
  end
  bar.text:SetText(("%d%%"):format(f * 100))
end

local function FillRow(row, m, place, leader, me, stripe)
  row.member = m
  local c = row.cells
  local name = G.Coloured(m)
  if not m.online then name = MUTED .. G.Short(m.name) .. "|r" end
  local alts = G.AltsOf(m)
  if alts then name = name .. MUTED .. " +" .. #alts .. "|r" end
  c.place:SetText(G.Option("places") and place or "")
  c.name:SetText(name)
  c.level:SetText(m.level)
  FillBar(row.bar, m)
  c.gap:SetText(GapText(m, leader))
  if m.online then
    c.zone:SetText(m.zone or "")
  else
    c.zone:SetText(MUTED .. "offline" .. (m.seen and (", seen " .. G.Ago(m.seen)) or "")
      .. "|r")
  end
  row.near = Near(m, me)
  if m.mine then row.bg:SetColorTexture(1, 0.82, 0, 0.12)
  elseif row.near then row.bg:SetColorTexture(0.3, 1, 0.3, 0.08)
  else row.bg:SetColorTexture(1, 1, 1, stripe % 2 == 0 and 0.04 or 0) end
  row:Show()
end

-- "You're 3rd of 8 - 1.4 levels behind Brannoc, 0.6 ahead of Elowen"
function UI.Summary(board)
  local me = G.Member(G.MyName())
  local place = me and G.Place(me)
  if not place then return "" end
  local text = G.Option("places") and ("You're " .. G.Ordinal(place) .. " of " .. #board)
    or nil
  -- level-only members at the same level tie at 0.0: "level with", as GapLine's 0.05 cut
  local function Gap(other, word)
    local d = math.abs(G.Progress(other) - G.Progress(me))
    if d < 0.05 then return "level with " .. G.Coloured(other) end
    return ("%.1f levels %s %s"):format(d, word, G.Coloured(other))
  end
  local parts = {}
  if place > 1 then parts[#parts + 1] = Gap(board[place - 1], "behind") end
  if place < #board then parts[#parts + 1] = Gap(board[place + 1], "ahead of") end
  if #parts == 0 then return text or "" end
  if not text then return "You're " .. table.concat(parts, ", ") end
  return text .. " - " .. table.concat(parts, ", ")
end

local function SinceLine()
  if #G.since == 0 then return "" end
  local parts = {}
  for i, s in ipairs(G.since) do
    if i > 5 then
      parts[#parts + 1] = "and " .. (#G.since - 5) .. " more"
      break
    end
    parts[#parts + 1] = G.Coloured(s.m) .. " +" .. (s.to - s.from)
  end
  return MUTED .. "Since you last played:|r " .. table.concat(parts, ", ")
end

local function BuildRace(page)
  page.summary = page:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  page.summary:SetPoint("TOPLEFT", 4, -2)
  page.summary:SetJustifyH("LEFT")
  page.since = page:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  page.since:SetPoint("TOPLEFT", 4, -20)
  page.since:SetJustifyH("LEFT")
  local list = CreateFrame("Frame", nil, page)
  page.list = list
  list:SetPoint("TOPLEFT", 0, -38)
  list:SetPoint("BOTTOMRIGHT", 0, 20)
  local x = 4
  for _, c in ipairs(COLS) do
    local h = list:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    h:SetPoint("TOPLEFT", x, -4)
    h:SetWidth(c.w)
    h:SetJustifyH(c.justify)
    h:SetText(c.label)
    x = x + c.w + GAP
  end
  for i = 1, ROWS do rows[i] = NewRow(list, i) end
  list:EnableMouseWheel(true)
  list:SetScript("OnMouseWheel", function(_, delta)
    offset = math.max(0, offset - delta * 3)
    UI.Dirty()
  end)
  page.filters = {}
  local prev
  for i = #FILTERS, 1, -1 do
    local key, label = FILTERS[i][1], FILTERS[i][2]
    local b = CreateFrame("Button", nil, page, "UIPanelButtonTemplate")
    b:SetSize(66, 18)
    b:SetText(label)
    b:SetNormalFontObject("GameFontNormalSmall")
    b:SetHighlightFontObject("GameFontHighlightSmall")
    if prev then b:SetPoint("RIGHT", prev, "LEFT", -2, 0)
    else b:SetPoint("BOTTOMRIGHT", -2, -2) end
    b.key = key
    b:SetScript("OnClick", function()
      G.db.filter, offset = key, 0
      UI.Dirty()
    end)
    page.filters[key] = b
    prev = b
  end
  page.footer = page:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  page.footer:SetPoint("BOTTOMLEFT", 4, 2)
  page.footer:SetPoint("RIGHT", prev, "LEFT", -8, 0)
  page.footer:SetJustifyH("LEFT")
  page.footer:SetWordWrap(false)
end

-- the board through the chosen filter; places stay those of the whole guild
local function Shown(board, me)
  local filter = G.db.filter or "all"
  if filter == "all" then return board end
  local list = {}
  for _, m in ipairs(board) do
    if filter == "online" and (m.online or m.mine)
      or filter == "near" and (m.mine or Near(m, me)) then
      list[#list + 1] = m
    end
  end
  return list
end

local function OwnLine()
  local s = G.Self.Status()
  if not s then return "" end
  local parts = { "You: level " .. s.level }
  if s.xpMax and s.xpMax > 0 then
    parts[#parts + 1] = ("%d%% through (%s XP to %d)"):format(math.floor(s.xp / s.xpMax * 100),
      G.Count(s.xpMax - s.xp), s.level + 1)
    if s.xph and s.xph > 0 then
      parts[#parts + 1] = G.Count(s.xph) .. " XP/h, ding in "
        .. G.Duration((s.xpMax - s.xp) / s.xph * 3600)
    end
  end
  return table.concat(parts, ", ")
end

-- no guild: a small card with your own progress instead of an empty board
local compact = false
local function Compact(page, on)
  page.list:SetShown(not on)
  for _, b in pairs(page.filters) do b:SetShown(not on) end
  page.footer:ClearAllPoints()
  page.footer:SetPoint("BOTTOMLEFT", 4, 2)
  if on then page.footer:SetPoint("RIGHT", -4, 0)
  else page.footer:SetPoint("RIGHT", page.filters.all, "LEFT", -8, 0) end
  if compact ~= on then
    compact = on
    UI.LayoutTabs()
  end
  frame:SetWidth(on and 460 or W)
  if on then frame:SetHeight(150) end
end

local function RefreshRace(page)
  if not G.Guild() then
    Compact(page, true)
    page.summary:SetText("Not in a guild")
    page.since:SetText(OwnLine())
    page.footer:SetText(MUTED .. "Join a guild and this fills in from its roster: everyone's"
      .. " level, and XP/h and time to level from members with " .. G.TITLE .. ".|r")
    page.footer:SetWordWrap(true)
    return
  end
  Compact(page, false)
  page.footer:SetWordWrap(false)
  G.Self.Update()
  local board = G.Board()
  page.summary:SetText(UI.Summary(board))
  page.since:SetText(SinceLine())
  local me = G.Member(G.MyName())
  local shown = Shown(board, me)
  offset = math.max(0, math.min(offset, #shown - ROWS))
  -- fit the window to the rows, 6 at least
  local n = math.max(6, math.min(ROWS, #shown))
  frame:SetHeight(H - (ROWS - n) * ROW_H)
  local leader = board[1]
  for i = 1, ROWS do
    local m = shown[i + offset]
    if m then FillRow(rows[i], m, G.Place(m), leader, me, i + offset)
    else rows[i]:Hide() end
  end
  for key, b in pairs(page.filters) do
    if key == (G.db.filter or "all") then b:LockHighlight() else b:UnlockHighlight() end
  end
  local sharing = 0
  for _, m in ipairs(board) do if m.mine or m.hasAddon then sharing = sharing + 1 end end
  local foot = MUTED .. sharing .. " of " .. #board .. " share XP with " .. G.TITLE
    .. "; the rest show level only. Hover a name for more.|r"
  if #shown > ROWS then
    foot = MUTED .. ("%d-%d of %d, scroll for more. "):format(offset + 1,
      math.min(offset + ROWS, #shown), #shown) .. "|r" .. foot
  end
  page.footer:SetText(foot)
end

UI.pages.race = { Build = BuildRace, Refresh = RefreshRace }

------------------------------------------------------------------------------ tooltip
local function Line(label, value)
  GameTooltip:AddDoubleLine(label, value, NORMAL_FONT_COLOR.r, NORMAL_FONT_COLOR.g,
    NORMAL_FONT_COLOR.b, 1, 1, 1)
end

function UI.Tooltip(owner, m)
  if not m then return end
  GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
  GameTooltip:AddLine(G.Coloured(m, G.Short(m.name)) .. "  " .. MUTED .. "level "
    .. m.level .. "|r")
  local alts = G.AltsOf(m)
  if alts then
    local parts = {}
    for _, a in ipairs(alts) do parts[#parts + 1] = G.Coloured(a) .. " " .. a.level end
    GameTooltip:AddLine(MUTED .. (m.mine and "Your alts: " or "Alts: ") .. "|r"
      .. table.concat(parts, ", "), 1, 1, 1, true)
  end
  local s = m.status and m.status.level == m.level and m.status
  if s then
    Line("XP", ("%s / %s (%d%%)"):format(G.Count(s.xp), G.Count(s.xpMax),
      s.xp / math.max(1, s.xpMax) * 100))
    if (s.rested or 0) > 0 then Line("Rested", G.Count(s.rested)) end
    if s.xph then Line("XP per hour", G.Count(s.xph)) end
    local eta = ETA(m)
    if eta then Line("Ding in", G.Duration(eta)) end
    if s.levelPlayed then Line("Played this level", G.Duration(s.levelPlayed)) end
    if s.played then Line("Played in all", G.Duration(s.played)) end
    if (s.deaths or 0) > 0 then Line("Deaths this level", s.deaths) end
  else
    GameTooltip:AddLine(MUTED .. "No " .. G.TITLE .. ": level and zone from the guild"
      .. " roster only.|r", 1, 1, 1, true)
  end
  local dinged = m.dings[m.level]
  if dinged then Line("Last ding", G.Ago(dinged)) end
  if not m.online then
    Line("Where", MUTED .. "offline" .. (m.seen and (", seen " .. G.Ago(m.seen)) or "") .. "|r")
  elseif m.zone and m.zone ~= "" then
    Line("Where", m.zone)
  end
  -- their time on recent levels against ours
  local me = G.Member(G.MyName())
  local shown = 0
  local limit = IsShiftKeyDown() and 60 or 3
  for lvl = (m.level or 1) - 1, 1, -1 do
    local took = m.took[lvl]
    if took then
      if shown == 0 then GameTooltip:AddLine(" ") GameTooltip:AddLine("Time per level") end
      local mine = me and me ~= m and me.took[lvl]
      Line("Level " .. lvl, G.Duration(took) .. (mine and (MUTED .. " (you "
        .. G.Duration(mine) .. ")|r") or ""))
      shown = shown + 1
      if shown >= limit then break end
    end
  end
  if s then GameTooltip:AddLine(MUTED .. "Updated " .. G.Ago(s.at) .. "|r") end
  if shown >= 3 and not IsShiftKeyDown() and not GameTooltip.meioShiftHint then
    GameTooltip:AddLine(MUTED .. "Shift: more|r")
    GameTooltip.meioShiftHint = true
  end
  GameTooltip:Show()
end

------------------------------------------------------------------------------ window
local function Refresh()
  if not (frame and frame:IsShown()) then return end
  local def, page = UI.pages[current], frame.pages[current]
  if not page.built then
    def.Build(page)
    page.built = true
  end
  def.Refresh(page)
end

local scheduled
function UI.Dirty()
  if scheduled or not (frame and frame:IsShown()) then return end
  scheduled = true
  C_Timer.After(0, function()
    scheduled = false
    Refresh()
  end)
end

local function TabShown(key)
  if compact then return key == "race" end
  local opt = TAB_OPTION[key]
  return not opt or G.Option(opt)
end

-- visible tabs side by side: an extra's tab only when it is on, none on the small card
function UI.LayoutTabs()
  if not frame then return end
  local prev
  for i, key in ipairs(TABS) do
    local t = frame.tabs[i]
    t:ClearAllPoints()
    local show = TabShown(key) and not compact
    t:SetShown(show)
    if show then
      if prev then t:SetPoint("LEFT", prev, "RIGHT", 3, 0)
      else t:SetPoint("TOPLEFT", frame, "BOTTOMLEFT", 12, 2) end
      prev = t
    end
  end
end

function UI.Select(key)
  if not TabShown(key) then key = compact and "race" or "track" end
  current = key
  G.db.tab = key
  if key == "history" then frame:SetHeight(H) end
  for _, k in ipairs(TABS) do frame.pages[k]:SetShown(k == key) end
  PanelTemplates_SetTab(frame, tIndexOf(TABS, key))
  local def = UI.pages[key]
  if def.Enter and frame.pages[key].built then def.Enter(frame.pages[key]) end
  Refresh()
end

function UI.Current() return current end

function UI.OptionChanged(key)
  if not frame then return end
  if key == "nearMe" then
    UI.LayoutTabs()
    if current == "near" and not G.Option(key) then UI.Select("track") end
  end
  UI.Dirty()
end

local function Place()
  local pos = G.db.pos
  frame:ClearAllPoints()
  if pos and pos.point then
    frame:SetPoint(pos.point, UIParent, pos.relPoint, pos.x, pos.y)
  else
    frame:SetPoint("CENTER")
  end
end

function UI.ResetPosition()
  G.db.pos = nil
  if frame then Place() end
end

local function Create()
  frame = CreateFrame("Frame", "MeioGuildRaceFrame", UIParent, "ButtonFrameTemplate")
  ButtonFrameTemplate_HidePortrait(frame)
  frame:SetSize(W, H)
  Place()
  frame:SetFrameStrata("MEDIUM")
  frame:SetToplevel(true)
  frame:EnableMouse(true)
  frame:SetMovable(true)
  frame:SetClampedToScreen(true)
  frame:RegisterForDrag("LeftButton")
  frame:SetScript("OnDragStart", function(self) self:StartMoving() end)
  frame:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    self:SetUserPlaced(false)
    local point, _, relPoint, x, y = self:GetPoint(1)
    if point then G.db.pos = { point = point, relPoint = relPoint, x = x, y = y } end
  end)
  local guild = G.Usable(GetGuildInfo("player")) and GetGuildInfo("player")
  if frame.SetTitle then frame:SetTitle(guild and (guild .. " - Levelling race") or G.TITLE) end
  tinsert(UISpecialFrames, frame:GetName())
  frame.Inset:ClearAllPoints()
  frame.Inset:SetPoint("TOPLEFT", 8, -28)
  frame.Inset:SetPoint("BOTTOMRIGHT", -8, 8)
  frame.pages, frame.tabs = {}, {}
  for i, key in ipairs(TABS) do
    local page = CreateFrame("Frame", nil, frame.Inset)
    page:SetPoint("TOPLEFT", 8, -8)
    page:SetPoint("BOTTOMRIGHT", -8, 8)
    page:Hide()
    frame.pages[key] = page
    local t = CreateFrame("Button", frame:GetName() .. "Tab" .. i, frame,
      "PanelTabButtonTemplate")
    t:SetID(i)
    t:SetText(TITLES[key])
    t:SetScript("OnClick", function()
      PlaySound(SOUNDKIT.IG_CHARACTER_INFO_TAB)
      UI.Select(key)
    end)
    frame.tabs[i] = t
  end
  PanelTemplates_SetNumTabs(frame, #TABS)
  UI.LayoutTabs()
  frame:SetScript("OnShow", function(self)
    self:Raise()
    G.Roster.Ask()
    if G.Comms then G.Comms.Ask() end
    ticker = ticker or C_Timer.NewTicker(5, function() Refresh() end)
  end)
  frame:SetScript("OnHide", function()
    if ticker then ticker:Cancel() ticker = nil end
  end)
  frame:Hide()
end

function UI.Frame() return frame end

function UI.Show(key)
  if not frame then Create() end
  frame:Show()
  frame:SetHeight(H)
  if not G.Guild() then
    compact = true
    UI.LayoutTabs()
    key = "race"
  elseif compact then
    compact = false
    UI.LayoutTabs()
  end
  UI.Select(key or current or G.db.tab or "track")
end

function UI.Toggle(key)
  if frame and frame:IsShown() and (not key or key == current) then
    frame:Hide()
  else
    UI.Show(key)
  end
end
