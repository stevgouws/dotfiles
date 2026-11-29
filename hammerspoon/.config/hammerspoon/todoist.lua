--- Todoist-only shortcuts and typed snippets. They are switched on while Todoist is the frontmost
--- app and off otherwise, so the same keys keep working normally everywhere else.
local M = {}

local TODOIST_BUNDLE_ID = "com.todoist.mac.Todoist"
local CHROME_BUNDLE_ID = "com.google.Chrome"

-- The ID is the last part of the filter's link: right-click the filter > Copy link, e.g.
-- https://app.todoist.com/app/filter/family-2375270905 has the ID 2375270905.
local ACTIVE_OVERVIEW_FILTER_ID = "2186403250"
local FAMILY_FILTER_ID = "2375270905"
local VOXSMART_FILTER_ID = "2375216445"

-- How long each simulated key is held down. Hammerspoon's default is 200ms, and it blocks while
-- holding, so a shortcut that sends several keys would feel slow.
local KEY_HOLD_MICROSECONDS = 20000

--- Sends a keystroke straight to the frontmost app, because a system-wide keystroke picks up the
--- keys still held for the hotkey: Meh+E would send M as Ctrl+Alt+Shift+M.
local function press(mods, key)
  hs.eventtap.keyStroke(mods, key, KEY_HOLD_MICROSECONDS, hs.application.frontmostApplication())
end

local function openURL(url)
  return function() hs.urlevent.openURL(url) end
end

local function openFilter(id)
  return openURL("todoist://filter?id=" .. id)
end

-- Hammerspoon can garbage-collect a timer that nothing references before it fires.
local pendingTimer

--- Pastes `text`, then puts `restoreTo` (by default whatever was there before) back on the
--- clipboard once the app has had time to read it.
local function paste(text, restoreTo)
  restoreTo = restoreTo or hs.pasteboard.getContents()
  hs.pasteboard.setContents(text)
  press({ "cmd" }, "v")
  pendingTimer = hs.timer.doAfter(0.3, function() hs.pasteboard.setContents(restoreTo) end)
end

local function chromeURL()
  if not hs.application.get(CHROME_BUNDLE_ID) then return nil end
  local ok, url = hs.osascript.applescript(
    'tell application id "' .. CHROME_BUNDLE_ID .. '" to return URL of active tab of front window'
  )
  return ok and url or nil
end

--- Turns the selected text into a markdown link to the URL on the clipboard.
local function linkSelection()
  local url = hs.pasteboard.getContents()
  local countBeforeCut = hs.pasteboard.changeCount()
  press({ "cmd" }, "x")
  -- Gives up when nothing was selected, since the cut then never changes the clipboard.
  local deadline = hs.timer.secondsSinceEpoch() + 1
  pendingTimer = hs.timer.waitUntil(function()
    return hs.pasteboard.changeCount() ~= countBeforeCut or hs.timer.secondsSinceEpoch() > deadline
  end, function()
    if hs.pasteboard.changeCount() == countBeforeCut then return end
    paste(("[%s](%s)"):format(hs.pasteboard.getContents(), url), url)
  end, 0.02)
end

--- Pastes text built from the clipboard and the URL of Chrome's current tab, e.g. a link to the PR
--- open in Chrome, titled with the text on the clipboard.
local function withChromeLink(format)
  return function()
    local url = chromeURL()
    if not url then
      hs.alert.show("No Chrome tab to link to")
      return
    end
    paste(format:format(hs.pasteboard.getContents(), url))
  end
end

--- Typing a trigger replaces it with the snippet. A longer trigger must come before any shorter
--- one it ends with, e.g. "wrv;" before "rv;".
local SNIPPETS = {
  { trigger = "wrv;", action = withChromeLink("%s @Review [PR](%s)") },
  { trigger = "pr;", action = function() paste((" • [PR](%s)"):format(hs.pasteboard.getContents())) end },
  { trigger = "rv;", action = withChromeLink("_Review_: [%s](%s)") },
  { trigger = "rd;", action = withChromeLink("_Read_: [%s](%s)") },
}

local typed = ""

local snippetWatcher = hs.eventtap.new({ hs.eventtap.event.types.keyDown }, function(event)
  local flags = event:getFlags()
  local char = event:getCharacters()
  if flags.cmd or flags.ctrl or flags.alt or not (char and char:match("^[%w;]$")) then
    typed = ""
    return false
  end
  typed = (typed .. char):sub(-10)
  for _, snippet in ipairs(SNIPPETS) do
    if typed:sub(-#snippet.trigger) == snippet.trigger then
      typed = ""
      -- The trigger's last key is swallowed here, and the rest of it deleted once this key event
      -- has been handled.
      pendingTimer = hs.timer.doAfter(0, function()
        for _ = 1, #snippet.trigger - 1 do press({}, "delete") end
        snippet.action()
      end)
      return true
    end
  end
  return false
end)

local hotkeys = {}

local function setEnabled(enabled)
  for _, hotkey in ipairs(hotkeys) do
    if enabled then hotkey:enable() else hotkey:disable() end
  end
  typed = ""
  if enabled then snippetWatcher:start() else snippetWatcher:stop() end
end

-- Hammerspoon can garbage-collect a watcher that nothing references, which silently stops it.
local appWatcher

function M.setup(opts)
  local meh = opts.meh
  local linkHotkey = hs.hotkey.new({ "cmd" }, "k", linkSelection)
  hotkeys = {
    linkHotkey,
    -- Cmd+K is Todoist's own command palette, so it's sent with the link hotkey above switched off.
    hs.hotkey.new({ "cmd", "shift" }, "p", function()
      linkHotkey:disable()
      press({ "cmd" }, "k")
      linkHotkey:enable()
    end),
    hs.hotkey.new(meh, "a", openFilter(ACTIVE_OVERVIEW_FILTER_ID)),
    hs.hotkey.new(meh, "e", function() press({}, "m") end),
    hs.hotkey.new(meh, "f", openFilter(FAMILY_FILTER_ID)),
    hs.hotkey.new(meh, "t", openURL("todoist://today")),
    hs.hotkey.new(meh, "v", openFilter(VOXSMART_FILTER_ID)),
  }

  appWatcher = hs.application.watcher.new(function(_, event, app)
    if event == hs.application.watcher.activated then
      setEnabled(app ~= nil and app:bundleID() == TODOIST_BUNDLE_ID)
    end
  end)
  appWatcher:start()
  local frontmost = hs.application.frontmostApplication()
  setEnabled(frontmost ~= nil and frontmost:bundleID() == TODOIST_BUNDLE_ID)
end

return M
