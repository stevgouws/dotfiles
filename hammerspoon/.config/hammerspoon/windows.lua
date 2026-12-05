--- Resizes the focused window and moves it between displays, and opens new VS Code windows on the
--- right half of the screen with Source Control showing.
local M = {}

-- Hammerspoon animates by resizing the window over and over, and each resize makes the app redraw,
-- so any animation looks choppy.
hs.window.animationDuration = 0

--- Returns a hotkey action that runs `fn` with the focused window, if there is one.
local function withFocusedWindow(fn)
  return function()
    local win = hs.window.focusedWindow()
    if win then fn(win) end
  end
end

local leftHalf = withFocusedWindow(function(win) win:moveToUnit(hs.layout.left50) end)
local rightHalf = withFocusedWindow(function(win) win:moveToUnit(hs.layout.right50) end)
local maximize = withFocusedWindow(function(win) win:maximize() end)

--- Moves the window to `screen`, scaling it to match. Windows moved to the main screen are always
--- maximised: Hammerspoon's move alone leaves a full-size laptop window at roughly 75% there.
--- https://github.com/Hammerspoon/hammerspoon/issues/3739
local function moveToDisplay(win, screen)
  win:moveToScreen(screen)
  if screen:id() == hs.screen.primaryScreen():id() then win:maximize() end
end

local nextDisplay = withFocusedWindow(function(win) moveToDisplay(win, win:screen():next()) end)
local previousDisplay = withFocusedWindow(function(win) moveToDisplay(win, win:screen():previous()) end)

--- Puts the two frontmost windows on the focused screen side by side, with the right one a bit
--- wider. Whichever is further left now stays on the left.
function M.splitFrontTwo()
  local screen = hs.screen.mainScreen()
  local frontTwo = {}
  for _, win in ipairs(hs.window.orderedWindows()) do
    if win:isStandard() and win:screen() == screen then table.insert(frontTwo, win) end
    if #frontTwo == 2 then break end
  end
  if #frontTwo < 2 then return end

  local left, right = frontTwo[1], frontTwo[2]
  if right:frame().x < left:frame().x then left, right = right, left end
  local leftWidth = 860 / 1920
  left:moveToUnit({ 0, 0, leftWidth, 1 })
  right:moveToUnit({ leftWidth, 0, 1 - leftWidth, 1 })
end

-- Kept at module level because Hammerspoon stops a window filter once nothing refers to it.
local vscodeWindows

function M.setup(opts)
  vscodeWindows = hs.window.filter.new("Code")
  vscodeWindows:subscribe(hs.window.filter.windowCreated, function(win)
    win:moveToUnit(hs.layout.right50)
    -- Opens Source Control, which meh+g is bound to in VS Code. The wait lets VS Code finish
    -- restoring the project's last view first, or that would replace it.
    hs.timer.doAfter(1, function() hs.eventtap.keyStroke(opts.meh, "g", nil, win:application()) end)
  end)

  hs.hotkey.bind({ "ctrl" }, "left", leftHalf)
  hs.hotkey.bind({ "ctrl" }, "right", rightHalf)
  hs.hotkey.bind({ "ctrl" }, "up", maximize)

  -- The display keys follow where the laptop sits: left of the main screen at work, below it at home.
  if opts.isWorkMacBook then
    hs.hotkey.bind({ "ctrl", "shift" }, "left", previousDisplay)
    hs.hotkey.bind({ "ctrl", "shift" }, "right", nextDisplay)
  else
    hs.hotkey.bind({ "ctrl", "shift" }, "up", previousDisplay)
    hs.hotkey.bind({ "ctrl", "shift" }, "down", nextDisplay)
  end
end

return M
