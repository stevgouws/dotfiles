--- Switches between a terminal session and the VS Code window for the same project, and back. The
--- session can be in tmux, in Alacritty, or in Rex. When a project has one in both, it goes back to
--- the one that was on screen last.
---
--- The two are matched by name: a session's directory is opened with `code .`, so the VS Code
--- window's folder name is the same as the session name. This relies on VS Code's
--- `window.title` setting being just `${rootName}`, so the window title is the folder name.
---
--- Going to the terminal from a project with no session yet creates one with the `tx` script first,
--- in whichever terminal was used last.
local M = {}

local axuielement = require("hs.axuielement")
local rexSessions = require("rex_sessions")

local TMUX = "/opt/homebrew/bin/tmux"
local CODE = "/opt/homebrew/bin/code"
local TX = os.getenv("HOME") .. "/.config/scripts/tx"
local VSCODE_BUNDLE_ID = "com.microsoft.VSCode"
local ALACRITTY_BUNDLE_ID = "org.alacritty"
-- Holds when each session was last on screen, by terminal, and which terminal was used last.
local LAST_USED_KEY = "terminalLastUsed"

-- Declared up front so the helpers below stay local to this file while sitting under their caller.
local openInVSCode, currentSession, switchToTerminal, terminalFor, trackLastUsed, recordLastUsed,
  watchRexTitle, lastUsed, lastShownInTmux, showInTmux, switchClient, createSession, projectFolder,
  folderNamed, sessionExists, sessionName, listClients, clientInApp, alacrittyAppFor,
  findVSCodeWindow, exactTarget

-- Hammerspoon can garbage-collect a task that nothing references before it finishes.
local pendingTask
-- The same goes for watchers.
local appWatcher, rexTitleWatcher

function M.setup(opts)
  hs.hotkey.bind(opts.meh, "j", M.toggle)
  trackLastUsed()
end

--- From Alacritty or Rex, goes to the VS Code window for the session on screen. From VS Code, goes
--- to the session for the focused window's project. From anywhere else, just focuses VS Code.
function M.toggle()
  local app = hs.application.frontmostApplication()
  local bundleID = app:bundleID()
  if bundleID == ALACRITTY_BUNDLE_ID or bundleID == rexSessions.BUNDLE_ID then return openInVSCode(app) end
  if bundleID == VSCODE_BUNDLE_ID then return switchToTerminal(app) end
  hs.application.launchOrFocusByBundleID(VSCODE_BUNDLE_ID)
end

function openInVSCode(terminalApp)
  local session, folder = currentSession(terminalApp)
  if not session then return hs.alert.show("No session in this window") end

  local window = findVSCodeWindow(session)
  if window then return window:focus() end

  -- `code` brings the window forward if the folder is already open, e.g. on another Space where
  -- Hammerspoon can't see it, and opens a new window otherwise.
  folder = folder or rexSessions.folder(session, folderNamed)
  if not folder then return hs.alert.show("Couldn't find the folder for " .. session) end
  pendingTask = hs.task.new(CODE, nil, { folder }):start()
end

--- The name of the session on screen, and in tmux its folder too.
function currentSession(terminalApp)
  if terminalApp:bundleID() == rexSessions.BUNDLE_ID then
    local session = rexSessions.current(terminalApp)
    -- Rex's settings window has a title like a session's.
    return session and rexSessions.exists(session) and session or nil
  end
  local client = clientInApp(terminalApp)
  if client then return client.session, client.path end
end

function switchToTerminal(vscodeApp)
  local window = vscodeApp:focusedWindow()
  if not window then return end
  local session = sessionName(window:title())

  local terminal, exists = terminalFor(session)
  local show = terminal == "rex" and rexSessions.show or showInTmux
  if exists then return show(session) end

  local folder = projectFolder(window)
  if not folder then
    return hs.alert.show("Open a file in " .. window:title() .. " to start its terminal session")
  end
  createSession(folder, session, terminal, function() show(session) end)
end

--- Which terminal to open the session in, "rex" or "tmux", and whether it's there already.
function terminalFor(session)
  local inRex, inTmux = rexSessions.exists(session), sessionExists(session)
  local times = lastUsed()
  if inRex and inTmux then
    local rexTime = times.rex[session] or 0
    local tmuxTime = math.max(times.tmux[session] or 0, lastShownInTmux(session))
    return rexTime >= tmuxTime and "rex" or "tmux", true
  end
  if inRex then return "rex", true end
  if inTmux then return "tmux", true end
  return times.terminal or "tmux", false
end

function trackLastUsed()
  local events = hs.application.watcher
  appWatcher = events.new(function(_, event, app)
    if not app then return end
    local bundleID = app:bundleID()
    if bundleID ~= ALACRITTY_BUNDLE_ID and bundleID ~= rexSessions.BUNDLE_ID then return end
    if event == events.launched and bundleID == rexSessions.BUNDLE_ID then watchRexTitle(app) end
    if event == events.activated or event == events.deactivated then recordLastUsed(app) end
  end):start()

  local rex = hs.application.get(rexSessions.BUNDLE_ID)
  if rex then watchRexTitle(rex) end
end

function recordLastUsed(app)
  local times = lastUsed()
  local session
  if app:bundleID() == rexSessions.BUNDLE_ID then
    times.terminal, session = "rex", rexSessions.current(app)
  else
    local client = clientInApp(app)
    times.terminal, session = "tmux", client and client.session
  end
  if session then times[times.terminal][session] = os.time() end
  hs.settings.set(LAST_USED_KEY, times)
end

--- Rex's title changes when it switches session, so this also catches the sessions you go through
--- without leaving Rex.
function watchRexTitle(app)
  if rexTitleWatcher then rexTitleWatcher:stop() end
  rexTitleWatcher = app:newWatcher(function()
    if app:isFrontmost() then recordLastUsed(app) end
  end)
  rexTitleWatcher:start({ hs.uielement.watcher.titleChanged, hs.uielement.watcher.focusedWindowChanged })
end

function lastUsed()
  local times = hs.settings.get(LAST_USED_KEY) or {}
  times.rex, times.tmux = times.rex or {}, times.tmux or {}
  return times
end

function lastShownInTmux(session)
  local output = hs.execute(TMUX .. " list-sessions -F '#{session_last_attached}|#{session_name}'")
  for line in (output or ""):gmatch("[^\n]+") do
    local time, name = line:match("^(%d+)|(.+)$")
    if name == session then return tonumber(time) end
  end
  return 0
end

function showInTmux(session)
  local client = listClients()[1]
  if not client then return hs.alert.show("No terminal is attached to tmux") end
  switchClient(client, session)
end

function switchClient(client, session)
  hs.execute(TMUX .. " switch-client -c " .. client.tty .. " -t " .. exactTarget(session))
  local terminal = alacrittyAppFor(client.pid)
  if terminal then terminal:activate() end
end

--- Runs `tx` in the project folder to create and set up the session, without it opening VS Code
--- or switching to the session itself.
function createSession(folder, session, terminal, onCreated)
  hs.alert.show("Starting " .. terminal .. " session " .. session)
  local arguments = { "--session-name", session, "--detach" }
  if terminal == "rex" then table.insert(arguments, "--rex") end
  pendingTask = hs.task.new(TX, function(exitCode, _, stderr)
    if exitCode ~= 0 then return hs.alert.show("tx failed: " .. stderr) end
    onCreated()
  end, arguments)
    :setWorkingDirectory(folder)
    -- Hammerspoon doesn't get the shell's PATH, which tx needs to find tmux and git.
    :setEnvironment({
      HOME = os.getenv("HOME"),
      LANG = "en_US.UTF-8",
      PATH = "/opt/homebrew/bin:/usr/bin:/bin:/usr/sbin:/sbin",
    })
    :start()
end

--- The window's project folder, found by walking up from the file open in it to the folder named
--- like the window. VS Code only tells other apps about the open file, so with no file open there's
--- no way to find it.
function projectFolder(window)
  local url = axuielement.windowElement(window):attributeValue("AXDocument")
  -- e.g. "file:///Users/me/my%20app/src/index.ts" becomes "/Users/me/my app/src/index.ts".
  local folder = url and url:gsub("^file://", ""):gsub("%%(%x%x)", function(hex)
    return string.char(tonumber(hex, 16))
  end)
  return folder and folderNamed(folder, sessionName(window:title()))
end

--- The path itself, or the closest folder above it, whose name gives this session name.
function folderNamed(path, session)
  while path and path ~= "" do
    local name = path:match("[^/]+$")
    if name and sessionName(name) == session then return path end
    path = path:match("^(.*)/[^/]*$")
  end
end

function sessionExists(session)
  local _, exists = hs.execute(TMUX .. " has-session -t " .. exactTarget(session))
  return exists == true
end

--- tmux swaps "." and ":" in session names for "_", so "my.app" is opened as "my_app". The same
--- rule as in the tx script.
function sessionName(folderName)
  return (folderName:gsub("[.:]", "_"))
end

--- tmux attaches each terminal window as a separate client. Returns them newest activity first.
---
--- The fields are split with "|" rather than tabs because Hammerspoon runs tmux without a UTF-8
--- locale, and tmux then prints tabs as "_".
function listClients()
  local output = hs.execute(TMUX .. " list-clients -F "
    .. "'#{client_activity}|#{client_pid}|#{client_tty}|#{session_name}|#{session_path}'")
  local clients = {}
  for line in (output or ""):gmatch("[^\n]+") do
    local activity, pid, tty, session, path = line:match("^(%d+)|(%d+)|([^|]+)|([^|]+)|(.+)$")
    if activity then
      table.insert(clients, {
        activity = tonumber(activity), pid = tonumber(pid), tty = tty, session = session, path = path,
      })
    end
  end
  table.sort(clients, function(a, b) return a.activity > b.activity end)
  return clients
end

--- The tmux client running inside this Alacritty process, so the right session is picked when
--- several Alacritty windows each show a different one.
function clientInApp(alacrittyApp)
  for _, client in ipairs(listClients()) do
    local app = alacrittyAppFor(client.pid)
    if app and app:pid() == alacrittyApp:pid() then return client end
  end
end

--- Walks up from a tmux client's process (tmux → zsh → login → Alacritty) to its Alacritty app.
function alacrittyAppFor(pid)
  local appByPid = {}
  for _, app in ipairs(hs.application.applicationsForBundleID(ALACRITTY_BUNDLE_ID)) do
    appByPid[app:pid()] = app
  end

  for _ = 1, 6 do
    if appByPid[pid] then return appByPid[pid] end
    -- Wrapped in brackets to pass on only the output: hs.execute also returns a status, which
    -- tonumber would take as the number base.
    pid = tonumber((hs.execute("ps -o ppid= -p " .. pid)))
    if not pid or pid <= 1 then return nil end
  end
end

function findVSCodeWindow(session)
  local vscode = hs.application.get(VSCODE_BUNDLE_ID)
  if not vscode then return nil end
  for _, window in ipairs(vscode:allWindows()) do
    if sessionName(window:title()) == session then return window end
  end
end

--- A leading `=` makes tmux match the session name exactly rather than by prefix, so "UUI-25"
--- can't land on "UUI-2587".
function exactTarget(session)
  return "'=" .. session:gsub("'", "") .. "'"
end

return M
