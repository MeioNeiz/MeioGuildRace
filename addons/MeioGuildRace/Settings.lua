-- Settings panel (Esc > Options > AddOns > MeioGuildRace, or /race settings): the
-- checkboxes in the same words as their chat toggles, then the window buttons.
local _, G = ...

local category

local function Toggle(key, name, tip)
  if not (Settings.RegisterProxySetting and Settings.CreateCheckbox) then return end
  local setting = Settings.RegisterProxySetting(category, "MEIOGUILDRACE_" .. key:upper(),
    Settings.VarType.Boolean, name, G.OPTIONS[key].default,
    function() return G.Option(key) end, function(v) G.SetOption(key, v) end)
  Settings.CreateCheckbox(category, setting, tip)
end

local function Register()
  if category or not (Settings and Settings.RegisterVerticalLayoutCategory) then return end
  local layout
  category, layout = Settings.RegisterVerticalLayoutCategory(G.TITLE)
  if layout and CreateSettingsListSectionHeaderInitializer then
    layout:AddInitializer(CreateSettingsListSectionHeaderInitializer("Chat",
      "What " .. G.TITLE .. " says in chat. Type /race help for every command."))
  end
  Toggle("dingLine", "Guild level-ups", "When someone in your guild levels up, one"
    .. " chat line: their new level, how long the last one took and where they now stand"
    .. " (/race ding on||off).")
  if layout and CreateSettingsListSectionHeaderInitializer then
    layout:AddInitializer(CreateSettingsListSectionHeaderInitializer("Sharing",
      "Only guildmates who have " .. G.TITLE .. " see this. Without it they still see your"
      .. " level and zone in the guild roster."))
  end
  Toggle("share", "Share my progress", "Send your XP, rested XP, XP per hour, played time"
    .. " and level times to guildmates with " .. G.TITLE .. " (/race share on||off).")
  if layout and CreateSettingsListSectionHeaderInitializer then
    layout:AddInitializer(CreateSettingsListSectionHeaderInitializer("Board",
      "Members within 1 level of you are tinted green on the board."))
  end
  Toggle("places", "Place numbers", "1st, 2nd... on the board and in the summary. Off for a"
    .. " casual guild: only how far apart you are (/race places on||off).")
  Toggle("alts", "Alts as one row", "A player's characters in the guild share one row, the"
    .. " one online or furthest on; the rest show on its tooltip. Yours always, others' when"
    .. " they have " .. G.TITLE .. " (/race alts on||off).")
  if layout and CreateSettingsListSectionHeaderInitializer then
    layout:AddInitializer(CreateSettingsListSectionHeaderInitializer("Extras",
      "New views, off until you turn them on."))
  end
  Toggle("nearMe", "Near me tab", "A Near me tab: you, the 2 ahead and the 2 behind with a"
    .. " bar for each gap, and who passed whom (/race near on||off).")
  Toggle("replay", "Race replay", "The History tab as a race replay: each line climbs to 60"
    .. " and crosses another where one overtakes; breaks are time offline"
    .. " (/race replay on||off).")
  if layout and CreateSettingsButtonInitializer then
    layout:AddInitializer(CreateSettingsButtonInitializer("Race track", "Open /race",
      function()
        if SettingsPanel and SettingsPanel:IsShown() then HideUIPanel(SettingsPanel) end
        G.UI.Show()
      end, "Close Settings and open the race track.", true))
    layout:AddInitializer(CreateSettingsButtonInitializer("Window position", "Reset",
      G.ResetWindow,
      "Put the window back in the middle of the screen (same as /race reset).", true))
  end
  Settings.RegisterAddOnCategory(category)
end

G.On("PLAYER_LOGIN", function()
  local ok, err = pcall(Register)
  if not ok then geterrorhandler()(err) end
end)

function G.OpenSettings()
  if category then
    Settings.OpenToCategory(category:GetID())
  else
    G.Print("the Settings panel isn't available; /race help lists every command")
  end
end
