--- A desktop widget, on the left half of the MacBook's own screen, showing how an epic is doing against its
--- due date. Everything it shows comes from Obsidian: the epic's ticket notes, the epic note's due
--- date, and Estimation.md for the points-to-days scale, BAU, bank holidays and leave (the layout the
--- epic-tracking Claude skill sets up). It redraws whenever a note changes. The card itself is
--- widgets/epic.html.
---
--- With `historyFile` set, it also keeps one line per working day with how many days and points ahead
--- or short the epic is, how many points are complete so far, and how many days late the must-haves
--- finish, which widgets/epic_history.lua charts. Each redraw overwrites today's line, so the last
--- one of the day is the end-of-day figure.
local M = {}

-- Declared up front so the helpers further down stay local to this file but can still be called from setup.
local place, placeHalf, builtInScreen, render, fillTemplate, epicData, recordSnapshot, saveSnapshot,
  readFile, frontmatter, unquote, hasValue, asList

local TEMPLATE = hs.configdir .. "/widgets/epic.html"
local THEMES = hs.configdir .. "/widgets/epic-themes.css"


--- Options:
--- - vault: the Obsidian vault folder
--- - title: shown at the top of the widget
--- - epicNote: the epic note, relative to the vault; its `due` property is the due date
--- - tag: the tag on every ticket note in the epic
--- - assignee: only this person's tickets are counted
--- - style: the look of the card, one of the styles in epic.html (defaults to "glass")
--- - historyFile: optional CSV, relative to the vault, to record each day's days and points ahead or short in
function M.setup(options)
  M.options = options

  M.webview = hs.webview.new({ x = 0, y = 0, w = 735, h = 923 })
    :windowStyle({ "borderless" })
    :transparent(true)
    :shadow(false)
    :allowTextEntry(false)
    :level(hs.drawing.windowLevels.desktopIcon)
    :behaviorAsLabels({ "canJoinAllSpaces", "stationary" })
    :navigationCallback(function(action)
      if action == "didFinishNavigation" then recordSnapshot() end
    end)

  M.redraw = hs.timer.delayed.new(2, render)

  -- Obsidian rewrites its own settings in .obsidian all the time, so only notes trigger a redraw.
  M.vaultWatcher = hs.pathwatcher.new(options.vault, function(paths)
    for _, path in ipairs(paths) do
      if path:match("%.md$") then
        M.redraw:start()
        return
      end
    end
  end):start()

  M.screenWatcher = hs.screen.watcher.new(place):start()
  -- Picks up the new day after midnight.
  M.dailyTimer = hs.timer.doEvery(30 * 60, render)

  render()
  place()
end

function place()
  placeHalf(M.webview, "left", render)
end

--- Shows a widget on the left or right half of the built-in screen, at its full height, or hides it
--- when the lid is shut. The card fills the window, so `redraw` is called when the size changes.
function placeHalf(webview, side, redraw)
  local screen = builtInScreen()
  if not screen then
    webview:hide()
    return
  end
  local frame = screen:frame()
  local width = math.floor(frame.w / 2)
  local size = webview:size()
  webview:frame({ x = side == "left" and frame.x or frame.x + frame.w - width, y = frame.y, w = width, h = frame.h }):show()
  if size.w ~= width or size.h ~= frame.h then redraw() end
end

function builtInScreen()
  for _, screen in ipairs(hs.screen.allScreens()) do
    if (screen:name() or ""):match("Built%-in") then
      return screen
    end
  end
end

--- Redraws the card. If reading the notes fails, the card shows the error rather than going blank
--- or staying out of date, and it's printed to the Hammerspoon console.
function render()
  local ok, data = pcall(epicData)
  if not ok then
    print("Epic widget: " .. tostring(data))
    data = { error = tostring(data), style = M.options.style }
  end
  M.webview:html(fillTemplate(TEMPLATE, data))
end

--- A card's HTML with the shared themes and its data filled in.
function fillTemplate(templatePath, data)
  local values = { __THEMES__ = readFile(THEMES), __DATA__ = hs.json.encode(data) }
  -- A table replacement, because a string one would treat any "%" in the values as a capture reference.
  return (readFile(templatePath):gsub("__%u+__", values))
end

function epicData()
  local options = M.options
  local scale = frontmatter(readFile(options.vault .. "/Estimation.md"))
  local epic = frontmatter(readFile(options.vault .. "/" .. options.epicNote))

  local tickets = {}
  local ticketsDir = options.vault .. "/tickets"
  for name in hs.fs.dir(ticketsDir) do
    if name:match("%.md$") then
      local note = frontmatter(readFile(ticketsDir .. "/" .. name))
      if hasValue(note.tags, options.tag) and note.assignee == options.assignee then
        local points = tonumber(note.points)
        table.insert(tickets, {
          key = name:match("^(%u+%-%d+)") or name,
          title = name:match("^%u+%-%d+ %- (.-)%.md$") or name:gsub("%.md$", ""),
          order = tonumber(note.order),
          status = note.status,
          stretch = note.stretch == "true",
          points = points or 0,
          days = points and tonumber(scale["with_ai_" .. points]) or 0,
        })
      end
    end
  end

  local daysOff = {}
  for _, key in ipairs({ "bank_holidays", "leave" }) do
    for _, date in ipairs(asList(scale[key])) do
      table.insert(daysOff, date)
    end
  end

  return {
    title = options.title,
    style = options.style or "glass",
    today = os.date("%Y-%m-%d"),
    due = epic.due,
    bauDaysPerWeek = tonumber(scale["with_ai_" .. tostring(scale.bau_points_per_week)]) or 0,
    tickets = tickets,
    daysOff = daysOff,
  }
end

--- Asks the card for the figures it just worked out, since the sums live in epic.html. They're kept
--- in `M.latestSnapshot`, and `M.onSnapshot` is called when they change, e.g. for epic_history.lua to
--- show which tickets would catch the epic up.
function recordSnapshot()
  M.webview:evaluateJavaScript("typeof snapshot === 'function' && JSON.stringify(snapshot())", function(result)
    local snapshot = type(result) == "string" and hs.json.decode(result)
    if not snapshot then return end
    M.latestSnapshot = snapshot
    if M.options.historyFile and snapshot.workingDay then saveSnapshot(snapshot) end
    if M.onSnapshot then M.onSnapshot() end
  end)
end

--- Writes today's line into the history file, replacing an earlier one from today.
function saveSnapshot(snapshot)
  local path = M.options.vault .. "/" .. M.options.historyFile
  local days = {}
  for line in readFile(path):gmatch("[^\n]+") do
    if line:match("^%d") and line:sub(1, 10) ~= snapshot.date then table.insert(days, line) end
  end
  local pointsAhead = snapshot.pointsAhead and string.format("%.2f", snapshot.pointsAhead) or ""
  table.insert(days, string.format("%s,%.2f,%s,%d,%d", snapshot.date, snapshot.daysAhead, pointsAhead,
    snapshot.pointsComplete, snapshot.daysLate))
  -- ISO dates sort by date as plain text.
  table.sort(days)

  local file = assert(io.open(path, "w"))
  file:write("date,days_ahead,points_ahead,points_complete,days_late\n" .. table.concat(days, "\n") .. "\n")
  file:close()
end

function readFile(path)
  local file = io.open(path)
  if not file then
    return ""
  end
  local text = file:read("a")
  file:close()
  return text
end

--- Just enough YAML for these notes: `key: value` lines, and lists of `- item` lines (a key with no
--- value) or `[]`. An empty value, like `points:` on a ticket that isn't pointed, becomes an empty list.
function frontmatter(text)
  local block = text:match("^%-%-%-\n(.-)\n%-%-%-")
  local result = {}
  local listKey
  for line in ((block or "") .. "\n"):gmatch("(.-)\n") do
    local item = line:match("^%s+%-%s+(.-)%s*$")
    local key, value = line:match("^([%w_-]+):%s*(.-)%s*$")
    if item and listKey then
      table.insert(result[listKey], unquote(item))
    elseif key then
      listKey = nil
      if value == "" or value == "[]" then
        result[key] = {}
        listKey = value == "" and key or nil
      else
        result[key] = unquote(value)
      end
    end
  end
  return result
end

function unquote(value)
  return (value:gsub('^"(.*)"$', "%1"))
end

--- A property as a list, so a single `leave: 2026-12-24` works as well as a list of dates.
function asList(value)
  if type(value) == "table" then
    return value
  end
  return value and { value } or {}
end

function hasValue(list, wanted)
  for _, value in ipairs(asList(list)) do
    if value == wanted then
      return true
    end
  end
  return false
end

M.placeHalf = placeHalf
M.fillTemplate = fillTemplate
M.readFile = readFile

return M
