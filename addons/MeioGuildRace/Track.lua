-- Track tab, the default: the race drawn as lanes, one runner per player at their level
-- plus the XP through it. The track spans the field (the slowest runner's 5 to the
-- leader's next 10), posts at milestones, a chequered flag when 60 is in sight, the top 3
-- on a podium, and a runner glows for a while after a ding.
local _, G = ...
local UI = G.UI

local LANES = 10
local LANE_H = 24
local NAME_W = 124
local PODIUM_H = 76
local SCALE_H = 16 -- milestone numbers above the lanes
local TOP = 22 -- summary line
local RIGHT_PAD = 44 -- room for the runner's label and the flag at the end
local FLASH = 15 -- seconds a runner glows after a ding
local ICON = 18
local MUTED = "|cff999999"
local GOLD = "|cffffd100"

-- gold, silver, bronze steps; height of each
local MEDAL = { { 1, 0.78, 0.1 }, { 0.75, 0.78, 0.84 }, { 0.78, 0.48, 0.24 } }
local STEP_H = { 32, 24, 17 }
local STEP_X = { 0, -104, 104 }

local offset = 0
local flashes = {} -- member name -> G.Clock() of their ding
local posts, chequer = {}, {}

function UI.Flash(m)
  flashes[m.name] = G.Clock()
  UI.Dirty()
end

local function Flashing(m)
  local t = flashes[m.name]
  return t and G.Clock() - t < FLASH
end

-- class icon from the character-create atlas; a question mark when the class is unknown
local function SetClassIcon(tex, class)
  if class and tex.SetAtlas and tex:SetAtlas("classicon-" .. class:lower()) ~= false then
    tex:SetTexCoord(0, 1, 0, 1)
    return
  end
  local coords = class and CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[class]
  if coords then
    tex:SetTexture("Interface\\WorldStateFrame\\Icons-Classes")
    tex:SetTexCoord(unpack(coords))
  else
    tex:SetTexture("Interface\\Icons\\INV_Misc_QuestionMark")
    tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  end
end
UI.SetClassIcon = SetClassIcon

local function ClassRGB(m)
  local c = m.class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[m.class]
  if c then return c.r, c.g, c.b end
  return 0.8, 0.8, 0.8
end

-- the levels the track spans
local function Range(board)
  local lo, hi = 60, 1
  for _, m in ipairs(board) do
    local p = G.Progress(m)
    lo, hi = math.min(lo, p), math.max(hi, p)
  end
  lo = math.max(1, math.floor(lo / 5) * 5)
  hi = math.min(60, math.floor(hi / 10) * 10 + 10)
  if hi - lo < 10 then lo = math.max(1, hi - 10) end
  return lo, hi
end

-- "30 61%", "28" for members whose XP we don't know
local function RunnerText(m)
  local p, exact = G.Progress(m)
  if exact and m.level < 60 then
    return m.level .. " " .. MUTED .. math.floor((p - m.level) * 100) .. "%|r"
  end
  return tostring(m.level)
end

------------------------------------------------------------------------------ lanes
local function NewLane(parent, i)
  local lane = CreateFrame("Button", nil, parent)
  lane:SetHeight(LANE_H)
  lane:SetPoint("TOPLEFT", 0, -(i - 1) * LANE_H)
  lane:SetPoint("RIGHT")
  lane.member = nil -- set by FillLane
  lane.bg = lane:CreateTexture(nil, "BACKGROUND")
  lane.bg:SetAllPoints()
  lane.place = lane:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  lane.place:SetPoint("LEFT", 2, 0)
  lane.place:SetWidth(20)
  lane.place:SetJustifyH("RIGHT")
  lane.name = lane:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  lane.name:SetPoint("LEFT", 26, 0)
  lane.name:SetWidth(NAME_W - 28)
  lane.name:SetJustifyH("LEFT")
  lane.name:SetWordWrap(false)
  -- the running surface and the lane line under it
  lane.surface = lane:CreateTexture(nil, "BORDER")
  lane.surface:SetColorTexture(0.55, 0.28, 0.18, 0.32)
  lane.surface:SetPoint("TOPLEFT", NAME_W, -2)
  lane.surface:SetPoint("BOTTOMRIGHT", -RIGHT_PAD + 8, 2)
  lane.line = lane:CreateTexture(nil, "BORDER", nil, 1)
  lane.line:SetColorTexture(1, 1, 1, 0.18)
  lane.line:SetHeight(1)
  lane.line:SetPoint("BOTTOMLEFT", NAME_W, 1)
  lane.line:SetPoint("BOTTOMRIGHT", -RIGHT_PAD + 8, 1)
  -- the distance covered, from the start to the runner
  lane.trail = lane:CreateTexture(nil, "ARTWORK")
  lane.trail:SetHeight(4)
  lane.glow = lane:CreateTexture(nil, "OVERLAY", nil, -1)
  lane.glow:SetTexture("Interface\\Buttons\\UI-ActionButton-Border")
  lane.glow:SetBlendMode("ADD")
  lane.glow:SetVertexColor(1, 0.82, 0.2)
  lane.glow:SetSize(ICON * 2.6, ICON * 2.6)
  lane.glow:Hide()
  if lane.glow.CreateAnimationGroup then
    local ag = lane.glow:CreateAnimationGroup()
    ag:SetLooping("BOUNCE")
    local a = ag:CreateAnimation("Alpha")
    a:SetFromAlpha(1)
    a:SetToAlpha(0.25)
    a:SetDuration(0.45)
    lane.pulse = ag
  end
  lane.icon = lane:CreateTexture(nil, "OVERLAY")
  lane.icon:SetSize(ICON, ICON)
  lane.label = lane:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  lane:SetScript("OnEnter", function() UI.Tooltip(lane, lane.member) end)
  lane:SetScript("OnLeave", function() GameTooltip:Hide() end)
  return lane
end

local function FillLane(lane, m, place, me, X, x0)
  lane.member = m
  lane.place:SetText(G.Option("places") and place or "")
  local name = m.online and G.Coloured(m) or (MUTED .. G.Short(m.name) .. "|r")
  local alts = G.AltsOf(m)
  if alts then name = name .. MUTED .. " +" .. #alts .. "|r" end
  lane.name:SetText(name)
  if m.mine then lane.bg:SetColorTexture(1, 0.82, 0, 0.12)
  elseif UI.IsNear(m, me) then lane.bg:SetColorTexture(0.3, 1, 0.3, 0.07)
  else lane.bg:SetColorTexture(0, 0, 0, 0) end
  local x = X(G.Progress(m))
  local r, g, b = ClassRGB(m)
  lane.trail:ClearAllPoints()
  lane.trail:SetPoint("LEFT", x0, 0)
  lane.trail:SetWidth(math.max(1, x - x0))
  lane.trail:SetColorTexture(r, g, b, m.online and 0.55 or 0.25)
  lane.icon:ClearAllPoints()
  lane.icon:SetPoint("CENTER", lane, "LEFT", x, 0)
  SetClassIcon(lane.icon, m.class)
  lane.icon:SetDesaturated(not m.online)
  lane.icon:SetAlpha(m.online and 1 or 0.6)
  lane.glow:ClearAllPoints()
  lane.glow:SetPoint("CENTER", lane.icon)
  local text = RunnerText(m)
  if Flashing(m) then
    text = GOLD .. "Ding!|r " .. text
    lane.glow:Show()
    if lane.pulse and not lane.pulse:IsPlaying() then lane.pulse:Play() end
  else
    lane.glow:Hide()
    if lane.pulse then lane.pulse:Stop() end
  end
  lane.label:SetText(text)
  lane.label:ClearAllPoints()
  -- past the last post the label goes left of the runner
  if x > lane:GetWidth() - RIGHT_PAD - 30 then
    lane.label:SetPoint("RIGHT", lane.icon, "LEFT", -3, 0)
  else
    lane.label:SetPoint("LEFT", lane.icon, "RIGHT", 3, 0)
  end
  lane:Show()
end

------------------------------------------------------------------------------ podium
local function NewStep(parent, i)
  local step = CreateFrame("Button", nil, parent)
  step:SetSize(96, PODIUM_H)
  step:SetPoint("BOTTOM", parent, "BOTTOM", STEP_X[i], 0)
  local r, g, b = unpack(MEDAL[i])
  step.block = step:CreateTexture(nil, "ARTWORK")
  step.block:SetColorTexture(r * 0.8, g * 0.8, b * 0.8, 0.95)
  step.block:SetPoint("BOTTOMLEFT", 0, 14)
  step.block:SetPoint("BOTTOMRIGHT", 0, 14)
  step.block:SetHeight(STEP_H[i])
  step.top = step:CreateTexture(nil, "ARTWORK", nil, 1)
  step.top:SetColorTexture(math.min(1, r + 0.15), math.min(1, g + 0.15), math.min(1, b + 0.15))
  step.top:SetPoint("TOPLEFT", step.block)
  step.top:SetPoint("TOPRIGHT", step.block)
  step.top:SetHeight(3)
  step.num = step:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
  step.num:SetPoint("CENTER", step.block, "CENTER", 0, -1)
  step.num:SetTextColor(0.15, 0.1, 0.05)
  step.num:SetText(i)
  step.icon = step:CreateTexture(nil, "OVERLAY")
  step.icon:SetSize(22, 22)
  step.icon:SetPoint("BOTTOM", step.block, "TOP", 0, 2)
  step.name = step:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  step.name:SetPoint("BOTTOM", 0, 0)
  step.name:SetWidth(112)
  step.name:SetWordWrap(false)
  step:SetScript("OnEnter", function() UI.Tooltip(step, step.member) end)
  step:SetScript("OnLeave", function() GameTooltip:Hide() end)
  return step
end

local function FillPodium(page, board)
  for i, step in ipairs(page.steps) do
    local m = board[i]
    step.member = m
    if m then
      SetClassIcon(step.icon, m.class)
      step.name:SetText(G.Coloured(m) .. " " .. MUTED .. m.level .. "|r")
      step:Show()
    else
      step:Hide()
    end
  end
end

------------------------------------------------------------------------------ posts
local function Post(page, i)
  local p = posts[i]
  if not p then
    p = {
      bar = page.lanes:CreateTexture(nil, "ARTWORK", nil, 2),
      flag = page.lanes:CreateTexture(nil, "OVERLAY"),
      label = page.lanes:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall"),
    }
    posts[i] = p
  end
  return p
end

local function Square(page, i)
  local t = chequer[i]
  if not t then
    t = page.lanes:CreateTexture(nil, "OVERLAY", nil, 1)
    chequer[i] = t
  end
  return t
end

-- milestone posts every 10 levels (and 5 on a short track), the start, and the end: a
-- chequered flag at 60, else a post with the finish still to come
local function DrawPosts(page, lo, hi, X, height)
  local n, sq = 0, 0
  local function Add(level, kind)
    n = n + 1
    local p = Post(page, n)
    local x = X(level)
    p.bar:ClearAllPoints()
    p.bar:SetPoint("TOP", page.lanes, "TOPLEFT", x, -SCALE_H + 2)
    p.bar:SetHeight(height + SCALE_H - 2)
    p.bar:SetWidth(kind == "five" and 1 or 2)
    if kind == "five" then p.bar:SetColorTexture(1, 1, 1, 0.12)
    elseif kind == "start" then p.bar:SetColorTexture(1, 1, 1, 0.45)
    else p.bar:SetColorTexture(1, 0.82, 0, 0.6) end
    p.bar:Show()
    p.label:ClearAllPoints()
    p.label:SetPoint("BOTTOM", page.lanes, "TOPLEFT", x, -SCALE_H + 3)
    p.label:SetText(kind == "five" and (MUTED .. level .. "|r") or tostring(level))
    p.label:Show()
    -- a small pennant on each ten
    p.flag:ClearAllPoints()
    if kind == "ten" then
      p.flag:SetColorTexture(0.85, 0.15, 0.1, 0.9)
      p.flag:SetSize(8, 5)
      p.flag:SetPoint("TOPLEFT", page.lanes, "TOPLEFT", x + 1, -SCALE_H + 2)
      p.flag:Show()
    else
      p.flag:Hide()
    end
  end
  Add(lo, "start")
  local step = (hi - lo) <= 15 and 5 or 10
  for level = math.floor(lo / step) * step + step, hi - 1, step do
    Add(level, level % 10 == 0 and "ten" or "five")
  end
  local xEnd = X(hi)
  if hi >= 60 then
    -- chequered strip across the lanes, then the label
    local size = 4
    for row = 0, math.floor(height / size) - 1 do
      for col = 0, 1 do
        sq = sq + 1
        local t = Square(page, sq)
        local dark = (row + col) % 2 == 0
        t:SetColorTexture(dark and 0.05 or 0.95, dark and 0.05 or 0.95, dark and 0.05 or 0.95, 1)
        t:SetSize(size, size)
        t:ClearAllPoints()
        t:SetPoint("TOPLEFT", page.lanes, "TOPLEFT", xEnd - size + col * size, -row * size)
        t:Show()
      end
    end
    n = n + 1
    local p = Post(page, n)
    p.bar:Hide()
    p.flag:Hide()
    p.label:ClearAllPoints()
    p.label:SetPoint("BOTTOM", page.lanes, "TOPLEFT", xEnd, -SCALE_H + 3)
    p.label:SetText(GOLD .. "Finish 60|r")
    p.label:Show()
  else
    Add(hi, hi % 10 == 0 and "ten" or "five")
    n = n + 1
    local p = Post(page, n)
    p.bar:Hide()
    p.flag:Hide()
    p.label:ClearAllPoints()
    p.label:SetPoint("LEFT", page.lanes, "TOPLEFT", xEnd + 14, -SCALE_H / 2 + 1)
    p.label:SetText(MUTED .. "60 >|r")
    p.label:Show()
  end
  for i = n + 1, #posts do
    posts[i].bar:Hide()
    posts[i].flag:Hide()
    posts[i].label:Hide()
  end
  for i = sq + 1, #chequer do chequer[i]:Hide() end
end

------------------------------------------------------------------------------ page
local function Build(page)
  page.summary = page:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  page.summary:SetPoint("TOPLEFT", 4, -2)
  page.summary:SetPoint("RIGHT", -4, 0)
  page.summary:SetJustifyH("LEFT")
  page.summary:SetWordWrap(false)
  page.podium = CreateFrame("Frame", nil, page)
  page.podium:SetPoint("TOPLEFT", 0, -TOP)
  page.podium:SetPoint("RIGHT")
  page.podium:SetHeight(PODIUM_H)
  local base = page.podium:CreateTexture(nil, "BORDER")
  base:SetColorTexture(1, 1, 1, 0.15)
  base:SetHeight(1)
  base:SetPoint("BOTTOMLEFT", page.podium, "BOTTOM", -160, 14)
  base:SetPoint("BOTTOMRIGHT", page.podium, "BOTTOM", 160, 14)
  page.steps = {}
  for i = 1, 3 do page.steps[i] = NewStep(page.podium, i) end
  page.lanes = CreateFrame("Frame", nil, page)
  page.lanes:SetPoint("RIGHT")
  page.lanes:SetHeight(LANES * LANE_H)
  page.lanes.list = {}
  for i = 1, LANES do page.lanes.list[i] = NewLane(page.lanes, i) end
  page.lanes:EnableMouseWheel(true)
  page.lanes:SetScript("OnMouseWheel", function(_, delta)
    offset = math.max(0, offset - delta * 3)
    UI.Dirty()
  end)
  page.footer = page:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  page.footer:SetPoint("BOTTOMLEFT", 4, 2)
  page.footer:SetPoint("RIGHT", -4, 0)
  page.footer:SetJustifyH("LEFT")
  page.footer:SetWordWrap(false)
  page.centre = true
end

-- opening the tab scrolls so your own lane is in view
local function Enter(page) page.centre = true end

local function Refresh(page)
  local board = G.Board()
  local me = G.Member(G.MyName())
  page.summary:SetText(UI.Summary(board))
  local podium = G.Option("places") and #board >= 3
  page.podium:SetShown(podium)
  page.lanes:ClearAllPoints()
  page.lanes:SetPoint("TOPLEFT", 0, -TOP - (podium and PODIUM_H or 0) - SCALE_H)
  page.lanes:SetPoint("RIGHT")
  if podium then FillPodium(page, board) end
  if page.centre then
    page.centre = false
    local place = me and tIndexOf(board, me)
    offset = (place and place > LANES) and (place - math.ceil(LANES / 2)) or 0
  end
  offset = math.max(0, math.min(offset, #board - LANES))
  local n = math.max(4, math.min(LANES, #board))
  local frame = UI.Frame()
  frame:SetHeight(UI.H - 38 - (podium and 0 or PODIUM_H) - (LANES - n) * LANE_H)
  if #board == 0 then
    for _, lane in ipairs(page.lanes.list) do lane:Hide() end
    DrawPosts(page, 1, 10, function() return -1000 end, 0)
    page.footer:SetText(MUTED .. "Waiting for the guild roster.|r")
    return
  end
  local lo, hi = Range(board)
  local width = page.lanes:GetWidth()
  local x0, x1 = NAME_W + 6, width - RIGHT_PAD
  local function X(level) return x0 + (math.min(hi, level) - lo) / (hi - lo) * (x1 - x0) end
  local shown = 0
  for i, lane in ipairs(page.lanes.list) do
    local m = board[i + offset]
    if m then
      FillLane(lane, m, i + offset, me, X, x0)
      shown = shown + 1
    else
      lane:Hide()
    end
  end
  DrawPosts(page, lo, hi, X, shown * LANE_H)
  local foot = "Runners at level plus XP; guildmates without " .. G.TITLE
    .. " start their level. Hover a runner for more."
  if #board > LANES then
    foot = ("%d-%d of %d, scroll for more. "):format(offset + 1,
      math.min(offset + LANES, #board), #board) .. "Hover a runner for XP per hour and more."
  end
  page.footer:SetText(MUTED .. foot .. "|r")
end

UI.pages.track = { Build = Build, Refresh = Refresh, Enter = Enter }
