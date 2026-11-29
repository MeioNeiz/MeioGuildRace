-- History tab: everyone's level over the last days, one class-coloured line each, a step
-- at each ding. Ding times come from the member's addon (their history) or from the roster
-- while we were online. Drawn with textures (flat bars and upright bars): a tall step
-- means dings in between whose times we don't know.
local _, G = ...
local UI = G.UI

local MAX_LINES = 8
local MIN_DAYS, MAX_DAYS = 3, 30
local LABEL_W = 70
local DAY = 86400

local pool, used = {}, 0
local labels, usedLabels = {}, 0

local function Bar(canvas, x1, y1, x2, y2, thick, r, g, b, a)
  used = used + 1
  local t = pool[used]
  if not t then
    t = canvas:CreateTexture(nil, "ARTWORK")
    pool[used] = t
  end
  t:ClearAllPoints()
  t:SetColorTexture(r, g, b, a)
  local half = thick / 2
  t:SetPoint("BOTTOMLEFT", canvas, "BOTTOMLEFT", math.min(x1, x2) - half,
    math.min(y1, y2) - half)
  t:SetSize(math.abs(x2 - x1) + thick, math.abs(y2 - y1) + thick)
  t:Show()
end

local function NewLabel(canvas)
  usedLabels = usedLabels + 1
  local fs = labels[usedLabels]
  if not fs then
    fs = canvas:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    labels[usedLabels] = fs
  end
  fs:ClearAllPoints()
  fs:Show()
  return fs
end

local function Colour(m)
  local c = m.class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[m.class]
  if c then return c.r, c.g, c.b end
  return 0.8, 0.8, 0.8
end

-- { { t, level } } oldest first, ending at now
local function Points(m, from)
  local pts = {}
  for lvl, t in pairs(m.dings) do
    if t and lvl <= m.level then pts[#pts + 1] = { t = t, level = lvl } end
  end
  table.sort(pts, function(a, b) return a.t < b.t end)
  -- before the window: the level they had at its start
  local before
  while pts[1] and pts[1].t < from do before = table.remove(pts, 1) end
  if before then table.insert(pts, 1, { t = from, level = before.level }) end
  -- no ding times known: a stub at now, not a line claiming the whole window
  if #pts == 0 then
    local stub = G.Now() - (G.Now() - from) * 0.03
    return { { t = stub, level = m.level }, { t = G.Now(), level = m.level } }
  end
  pts[#pts + 1] = { t = G.Now(), level = m.level }
  return pts
end

local function Build(page)
  page.title = page:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  page.title:SetPoint("TOPLEFT", 4, -2)
  page.canvas = CreateFrame("Frame", nil, page)
  page.canvas:SetPoint("TOPLEFT", 30, -26)
  page.canvas:SetPoint("BOTTOMRIGHT", -LABEL_W, 38)
  local bg = page.canvas:CreateTexture(nil, "BACKGROUND")
  bg:SetAllPoints()
  bg:SetColorTexture(0, 0, 0, 0.25)
  page.note = page:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  page.note:SetPoint("BOTTOMLEFT", 4, 2)
  page.note:SetPoint("RIGHT", -4, 0)
  page.note:SetJustifyH("LEFT")
  page.note:SetWordWrap(false)
end

local function Refresh(page)
  for i = 1, used do pool[i]:Hide() end
  for i = 1, usedLabels do labels[i]:Hide() end
  used, usedLabels = 0, 0
  local board = G.Board()
  local shown = {}
  for _, m in ipairs(board) do
    if #shown < MAX_LINES or m.mine then shown[#shown + 1] = m end
  end
  local now = G.Now()
  local oldest = now
  for _, m in ipairs(shown) do
    for _, t in pairs(m.dings) do if t and t < oldest then oldest = t end end
  end
  local days = math.min(MAX_DAYS, math.max(MIN_DAYS, math.ceil((now - oldest) / DAY)))
  local from = now - days * DAY
  page.title:SetText("Levels over the last " .. days .. " days")
  if #shown == 0 then
    page.note:SetText("|cff999999No guild data yet.|r")
    return
  end
  local all = {}
  local lo, hi = math.huge, 0
  for _, m in ipairs(shown) do
    local pts = Points(m, from)
    all[m] = pts
    for _, p in ipairs(pts) do
      lo, hi = math.min(lo, p.level), math.max(hi, p.level)
    end
  end
  lo, hi = math.max(1, lo - 1), hi + 1
  local canvas = page.canvas
  local cw, ch = canvas:GetWidth(), canvas:GetHeight()
  local function X(t) return (t - from) / (now - from) * cw end
  local function Y(level) return (level - lo) / (hi - lo) * ch end
  -- grid: a line per level (every other when crowded), a label at the left
  local step = (hi - lo) > 14 and 2 or 1
  for lvl = lo, hi, step do
    Bar(canvas, 0, Y(lvl), cw, Y(lvl), 1, 1, 1, 1, 0.08)
    local fs = NewLabel(canvas)
    fs:SetPoint("RIGHT", canvas, "BOTTOMLEFT", -4, Y(lvl))
    fs:SetText("|cff999999" .. lvl .. "|r")
  end
  for d = 0, days, days > 10 and 5 or 1 do
    local t = from + d * DAY
    local fs = NewLabel(canvas)
    fs:SetPoint("TOP", canvas, "BOTTOMLEFT", X(t), -4)
    fs:SetText("|cff999999" .. (d == days and "now" or date("%d %b", t)) .. "|r")
  end
  -- lines: flat while in a level, up at each ding
  local ends = {}
  for _, m in ipairs(shown) do
    local r, g, b = Colour(m)
    local pts = all[m]
    local thick = m.mine and 3 or 2
    for i = 2, #pts do
      local a, z = pts[i - 1], pts[i]
      Bar(canvas, X(a.t), Y(a.level), X(z.t), Y(a.level), thick, r, g, b, 0.9)
      if z.level ~= a.level then
        Bar(canvas, X(z.t), Y(a.level), X(z.t), Y(z.level), thick, r, g, b, 0.9)
      end
    end
    ends[#ends + 1] = { m = m, y = Y(m.level) }
  end
  -- names at the right end, pushed apart so they don't overlap
  table.sort(ends, function(a, b) return a.y > b.y end)
  for i = 2, #ends do
    if ends[i - 1].y - ends[i].y < 11 then ends[i].y = ends[i - 1].y - 11 end
  end
  for _, e in ipairs(ends) do
    local fs = NewLabel(canvas)
    fs:SetPoint("LEFT", canvas, "BOTTOMRIGHT", 4, e.y)
    fs:SetText(G.Coloured(e.m) .. " |cff999999" .. e.m.level .. "|r")
  end
  local hidden = #board - #shown
  page.note:SetText("|cff999999Each step is a ding; a taller step hides dings whose times"
    .. " we don't know." .. (hidden > 0 and (" " .. hidden .. " more not shown.") or "") .. "|r")
end

UI.pages.history = { Build = Build, Refresh = Refresh }
