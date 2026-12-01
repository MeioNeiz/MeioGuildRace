-- Near me tab (an extra, off at first): you, the 2 ahead and the 2 behind, each with a bar
-- for the gap to you, and the latest overtakes ("Mossrun passed you"). A small race you can
-- win, whatever the top of the guild does.
local _, G = ...
local UI = G.UI

local AROUND = 2
local ROW_H = 30
local NAME_X, BAR_X = 54, 250
local BAR_HALF = 170
local PASSES = 6
local MUTED = "|cff999999"
local AHEAD_RGB = { 1, 0.6, 0.2 } -- to catch
local BEHIND_RGB = { 0.45, 0.75, 1 } -- to hold off

local function NewRow(parent, i)
  local row = CreateFrame("Button", nil, parent)
  row:SetHeight(ROW_H)
  row:SetPoint("TOPLEFT", 0, -(i - 1) * ROW_H)
  row:SetPoint("RIGHT")
  row.member = nil -- set by Fill
  row.bg = row:CreateTexture(nil, "BACKGROUND")
  row.bg:SetAllPoints()
  row.place = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  row.place:SetPoint("LEFT", 2, 0)
  row.place:SetWidth(22)
  row.place:SetJustifyH("RIGHT")
  row.icon = row:CreateTexture(nil, "ARTWORK")
  row.icon:SetSize(20, 20)
  row.icon:SetPoint("LEFT", 28, 0)
  row.name = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  row.name:SetPoint("LEFT", NAME_X, 0)
  row.name:SetWidth(BAR_X - NAME_X - 70)
  row.name:SetJustifyH("LEFT")
  row.name:SetWordWrap(false)
  row.level = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  row.level:SetPoint("RIGHT", row, "LEFT", BAR_X - 8, 0)
  row.level:SetJustifyH("RIGHT")
  row.bar = row:CreateTexture(nil, "ARTWORK")
  row.bar:SetHeight(12)
  row.gap = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  row:SetScript("OnEnter", function() UI.Tooltip(row, row.member) end)
  row:SetScript("OnLeave", function() GameTooltip:Hide() end)
  return row
end

-- you in the middle, 2 either side; at the front or back of the field the window slides
local function Window(board, place)
  local first = math.max(1, place - AROUND)
  local last = math.min(#board, first + AROUND * 2)
  first = math.max(1, last - AROUND * 2)
  return first, last
end

local function Fill(row, m, place, me, scale)
  row.member = m
  row.place:SetText(G.Option("places") and place or "")
  UI.SetClassIcon(row.icon, m.class)
  row.name:SetText(m.mine and (G.Coloured(m) .. MUTED .. " (you)|r") or G.Coloured(m))
  local p, exact = G.Progress(m)
  row.level:SetText("level " .. m.level .. (exact and m.level < 60
    and (MUTED .. " " .. math.floor((p - m.level) * 100) .. "%|r") or ""))
  row.bg:SetColorTexture(1, 0.82, 0, m.mine and 0.12 or 0)
  local mid = BAR_X + BAR_HALF
  row.bar:ClearAllPoints()
  row.gap:ClearAllPoints()
  if m.mine then
    row.bar:SetColorTexture(1, 0.82, 0, 1)
    row.bar:SetSize(3, 22)
    row.bar:SetPoint("CENTER", row, "LEFT", mid, 0)
    row.gap:SetPoint("LEFT", row, "LEFT", mid + 8, 0)
    row.gap:SetText(MUTED .. "you|r")
  else
    local d = p - G.Progress(me)
    local w = math.max(2, math.abs(d) * scale)
    row.bar:SetSize(w, 12)
    local c = d > 0 and AHEAD_RGB or BEHIND_RGB
    row.bar:SetColorTexture(c[1], c[2], c[3], 0.85)
    local text = math.abs(d) < 0.05 and "level with you"
      or ("%.1f %s"):format(math.abs(d), d > 0 and "ahead" or "behind")
    if d > 0 then
      row.bar:SetPoint("LEFT", row, "LEFT", mid, 0)
      row.gap:SetPoint("LEFT", row.bar, "RIGHT", 4, 0)
    else
      row.bar:SetPoint("RIGHT", row, "LEFT", mid, 0)
      row.gap:SetPoint("RIGHT", row.bar, "LEFT", -4, 0)
    end
    row.gap:SetText(text)
  end
  row:Show()
end

local function PassText(p)
  local g = G.Guild()
  local m = g and g.members[p.name] or { name = p.name }
  local who = G.Coloured(m)
  local text = p.theyPassed and (who .. " passed you") or ("You passed " .. who)
  return text .. MUTED .. " - " .. (p.away and "while you were away" or G.Ago(p.at)) .. "|r"
end

local function Build(page)
  page.summary = page:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  page.summary:SetPoint("TOPLEFT", 4, -2)
  page.summary:SetPoint("RIGHT", -4, 0)
  page.summary:SetJustifyH("LEFT")
  page.summary:SetWordWrap(false)
  page.axis = page:CreateTexture(nil, "BORDER")
  page.axis:SetColorTexture(1, 0.82, 0, 0.25)
  page.axis:SetWidth(1)
  page.rows = CreateFrame("Frame", nil, page)
  page.rows:SetPoint("TOPLEFT", 0, -26)
  page.rows:SetPoint("RIGHT")
  page.rows:SetHeight((AROUND * 2 + 1) * ROW_H)
  page.list = {}
  for i = 1, AROUND * 2 + 1 do page.list[i] = NewRow(page.rows, i) end
  page.axis:SetPoint("TOP", page.rows, "TOPLEFT", BAR_X + BAR_HALF, 0)
  page.axis:SetPoint("BOTTOM", page.rows, "BOTTOMLEFT", BAR_X + BAR_HALF, 0)
  page.head = page:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  page.head:SetPoint("TOPLEFT", page.rows, "BOTTOMLEFT", 4, -14)
  page.head:SetText("Overtakes")
  page.passes = {}
  for i = 1, PASSES do
    local fs = page:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    fs:SetPoint("TOPLEFT", page.head, "BOTTOMLEFT", 0, -4 - (i - 1) * 16)
    fs:SetJustifyH("LEFT")
    page.passes[i] = fs
  end
  page.footer = page:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  page.footer:SetPoint("BOTTOMLEFT", 4, 2)
  page.footer:SetPoint("RIGHT", -4, 0)
  page.footer:SetJustifyH("LEFT")
  page.footer:SetWordWrap(false)
end

local function Refresh(page)
  local board = G.Board()
  local me = G.Member(G.MyName())
  local place = me and tIndexOf(board, me)
  page.summary:SetText(UI.Summary(board))
  UI.Frame():SetHeight(UI.H - 110)
  for _, row in ipairs(page.list) do row:Hide() end
  if place then
    local first, last = Window(board, place)
    local far = 0.5
    for i = first, last do far = math.max(far, math.abs(G.Progress(board[i]) - G.Progress(me))) end
    local scale = (BAR_HALF - 80) / far
    for i = first, last do Fill(page.list[i - first + 1], board[i], i, me, scale) end
  end
  local g = G.Guild()
  local passes = g and g.passes or {}
  for i, fs in ipairs(page.passes) do
    local p = passes[i]
    fs:SetText(p and PassText(p) or "")
  end
  if #passes == 0 then
    page.passes[1]:SetText(MUTED .. "None yet. When someone passes you, or you pass them,"
      .. " it shows here.|r")
  end
  page.footer:SetText(MUTED .. "Bars: how far ahead (orange) or behind (blue) of you, in"
    .. " levels.|r")
end

UI.pages.near = { Build = Build, Refresh = Refresh }
