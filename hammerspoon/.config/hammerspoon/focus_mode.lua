--- While on, the hotkeys for distracting apps play a sound instead of opening the app, to build
--- the habit of not reaching for them. A menu bar label shows when it's on.
local M = {}

local BLOCKED_BUNDLE_IDS = {
  ["com.tinyspeck.slackmacgap"] = true,
  ["com.microsoft.teams2"] = true,
  ["com.readdle.SparkDesktop"] = true,
}
local SOUND = hs.sound.getByName("Sosumi")
local MENU_BAR_TITLE = "● Focus"
local IS_ON_SETTING = "focusMode.isOn"

M.isOn = false

local menuBarItem
local showMenuBarItem

function M.toggle()
  M.isOn = not M.isOn
  hs.settings.set(IS_ON_SETTING, M.isOn)

  if not M.isOn then
    menuBarItem:delete()
    hs.alert.show("Focus off")
    return
  end

  showMenuBarItem()
  hs.alert.show("Focus on")
end

--- Whether focus is on and the app is one it blocks.
function M.blocks(bundleID)
  return M.isOn and BLOCKED_BUNDLE_IDS[bundleID] == true
end

function M.nag()
  -- Restarts the sound if it's still playing, so pressing quickly plays it each time.
  SOUND:stop()
  SOUND:play()
end

function showMenuBarItem()
  menuBarItem = hs.menubar.new():setTitle(MENU_BAR_TITLE):setClickCallback(M.toggle)
end

-- Hammerspoon forgets everything when its config reloads, so focus mode carries on from the
-- saved setting.
if hs.settings.get(IS_ON_SETTING) then
  M.isOn = true
  showMenuBarItem()
end

return M
