--- A desktop widget, on the right half of the MacBook's own screen beside the epic widget, charting
--- how many days late the epic's must-haves would finish as of the end of each working day, to show
--- whether it's catching up or falling further behind, how many points are done today against a
--- day's worth and the pace to hit the due date, and the epic's tickets in review or in progress,
--- marking which to get to Ready for Testing today to catch up when it's short. It reads the history file that widgets/epic.lua writes, and
--- redraws whenever that file or the epic widget's figures change. The card itself is
--- widgets/epic_history.html.
---
--- A switch on the card shows today's figures as if every ticket in review had passed it, e.g. when
--- nobody is around to review. It changes nothing in Jira, Obsidian or the history file.
local M = {}

local epic = require("widgets.epic")

-- Declared up front so the helpers further down stay local to this file but can still be called from setup.
local place, render, todaysSnapshot, withTodaysFigures, readHistory

local TEMPLATE = hs.configdir .. "/widgets/epic_history.html"

-- Past this many tickets, the ticket list's last row says how many more there are.
local MAX_ROWS = 10

--- Options:
--- - historyFile: the CSV that widgets/epic.lua writes, as a full path
--- - title: shown at the top of the widget
--- - style: the look of the card, one of the styles in epic-themes.css (defaults to "glass")
function M.setup(options)
  M.options = options

  M.countReviewAsDone = false
  local messages = hs.webview.usercontent.new("epicHistory"):setCallback(function(message)
    if message.body ~= "toggleReview" then return end
    M.countReviewAsDone = not M.countReviewAsDone
    render()
  end)

  M.webview = hs.webview.new({ x = 0, y = 0, w = 735, h = 923 }, {}, messages)
    :windowStyle({ "borderless" })
    :transparent(true)
    :shadow(false)
    :allowTextEntry(false)
    :level(hs.drawing.windowLevels.desktopIcon)
    :behaviorAsLabels({ "canJoinAllSpaces", "stationary" })

  M.redraw = hs.timer.delayed.new(1, render)
  M.fileWatcher = hs.pathwatcher.new(options.historyFile, function() M.redraw:start() end):start()
  epic.onSnapshot = function() M.redraw:start() end
  M.screenWatcher = hs.screen.watcher.new(place):start()
  -- Picks up the new day after midnight, so today's figure shows as still in progress.
  M.dailyTimer = hs.timer.doEvery(30 * 60, render)

  render()
  place()
end

function place()
  epic.placeHalf(M.webview, "right", render)
end

function render()
  local snapshot = todaysSnapshot()
  local workList = snapshot and snapshot.workList or {}
  M.webview:html(epic.fillTemplate(TEMPLATE, {
    title = M.options.title,
    style = M.options.style or "glass",
    today = os.date("%Y-%m-%d"),
    days = withTodaysFigures(readHistory(), snapshot),
    countReviewAsDone = M.countReviewAsDone,
    workList = workList,
    pointsPerDay = snapshot and snapshot.pointsPerDay,
    mustPointsLeft = snapshot and snapshot.mustPointsLeft,
    workingDaysLeft = snapshot and snapshot.workingDaysLeft,
    -- Not just on working days, as the chart needs it for days recorded before days_late was.
    capacityPerDay = epic.latestSnapshot and epic.latestSnapshot.capacityPerDay,
    maxRows = MAX_ROWS,
  }))
end

--- The epic widget's latest figures, e.g. the tickets to get to Ready for Testing today, with the
--- tickets in review counted as done while the card's switch is on. Nil on a day off, or before the
--- epic widget has worked out today's figures.
function todaysSnapshot()
  local snapshot = epic.latestSnapshot
  if not (snapshot and snapshot.workingDay and snapshot.date == os.date("%Y-%m-%d")) then return end
  if M.countReviewAsDone then return snapshot.ifReviewed end
  return snapshot
end

--- The history with today's line swapped for `snapshot`'s figures, so the headline and chart follow
--- the switch on the card. The history file keeps the real figures.
function withTodaysFigures(days, snapshot)
  local latest = days[#days]
  if not (M.countReviewAsDone and snapshot and latest and latest.date == snapshot.date) then return days end
  days[#days] = {
    date = latest.date,
    daysAhead = snapshot.daysAhead,
    pointsAhead = snapshot.pointsAhead,
    pointsComplete = snapshot.pointsComplete,
    daysLate = snapshot.daysLate,
  }
  return days
end

--- The history file's `date,days_ahead,points_ahead,points_complete,days_late` lines, oldest first.
--- Days recorded before those columns were added don't have them.
function readHistory()
  local days = {}
  for line in epic.readFile(M.options.historyFile):gmatch("[^\n]+") do
    local date, daysAhead, pointsAhead, pointsComplete, daysLate =
      line:match("^(%d%d%d%d%-%d%d%-%d%d),([-%d.]+),?([-%d.]*),?([-%d.]*),?([-%d.]*)")
    if date then
      table.insert(days, {
        date = date,
        daysAhead = tonumber(daysAhead),
        pointsAhead = tonumber(pointsAhead),
        pointsComplete = tonumber(pointsComplete),
        daysLate = tonumber(daysLate),
      })
    end
  end
  return days
end

return M
