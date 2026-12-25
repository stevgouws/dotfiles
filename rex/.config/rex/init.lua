local TERMINAL = "com.superlogical.terminal"

-- cmd+k clears the terminal, so the session picker moves to another key.
rex.bind("cmd+k", "com.superlogical.terminal.clear")
rex.bind("alt+shift+enter", "leave_session", { action = "session.switch" })

-- tmux
rex.bind("ctrl+s>ctrl+s", "pane.send_key", { key = "ctrl+s" })
rex.bind("ctrl+s>shift+k", "com.superlogical.terminal.clear")
rex.bind("ctrl+s>ctrl+l", "pane.send_key", { key = "ctrl+l" })
rex.bind("alt+shift+k", "pane.send_key", { key = "ctrl+k" })
rex.bind("ctrl+s>shift+/", "client.key_hints.show")
rex.bind("ctrl+s>shift+;", "client.palette.toggle")
rex.bind("ctrl+s>r", "client.config.reload")
rex.bind("ctrl+s>shift+r", "client.config.reload")

-- tmux panes. shift+5 is % and shift+' is ".
rex.bind("ctrl+s>shift+5", "pane.split", { direction = "right" })
rex.bind("ctrl+s>shift+'", "pane.split", { direction = "down" })
rex.bind("ctrl+s>x", "pane.close")
rex.bind("ctrl+s>z", "pane.zoom")
rex.bind("ctrl+s>o", "pane.focus_next")
rex.bind("ctrl+s>;", "client.navigate.back")
rex.bind("ctrl+s>shift+1", "pane.move_to_new_tab")
rex.bind("ctrl+s>shift+e", "pane.balance")
for _, direction in ipairs({ "left", "right", "up", "down" }) do
  rex.bind("ctrl+s>" .. direction, "focus_pane", { direction = direction })
  rex.bind("ctrl+s>ctrl+" .. direction, "pane.resize", { direction = direction, amount = 1 })
  rex.bind("ctrl+s>alt+" .. direction, "pane.resize", { direction = direction, amount = 5 })
end

-- tmux windows, which Rex calls tabs
rex.bind("ctrl+s>c", "client.tab.new")
rex.bind("ctrl+s>n", "client.tab.next")
rex.bind("ctrl+s>p", "client.tab.previous")
rex.bind("ctrl+s>ctrl+n", "client.tab.next")
rex.bind("ctrl+s>ctrl+p", "client.tab.previous")
rex.bind("ctrl+s>,", "client.tab.rename")
rex.bind("ctrl+s>shift+7", "client.tab.close")
rex.bind("ctrl+s>w", "pane.go_to")
rex.bind("ctrl+s>f", "pane.go_to")
for index = 1, 8 do
  rex.bind("ctrl+s>" .. index, "client.tab.goto", { index = index })
end
rex.bind("ctrl+s>9", "client.tab.goto", { index = -1 })
rex.bind("cmd+9", "client.tab.goto", { index = -1 })

-- tmux sessions
rex.bind("ctrl+s>s", "leave_session", { action = "session.switch" })
rex.bind("ctrl+s>shift+4", "session.rename")
rex.bind("ctrl+s>shift+9", "leave_session", { action = "session.previous" })
rex.bind("ctrl+s>shift+0", "leave_session", { action = "session.next" })

-- When you were last in each session, so the session picker can mark the ones where Claude has finished since.
-- Each file is named after a session and holds the time in UTC, or "unread".
local SEEN = os.getenv("HOME") .. "/.local/state/rex-session-picker/seen/"

local function remember_seen(session_id, value)
  local file = io.open(SEEN .. session_id, "w")
  -- The folder is missing until the picker has been opened once.
  if not file then return end
  file:write(value or os.date("!%Y-%m-%dT%H:%M:%S"))
  file:close()
end

-- The sessions you used last, newest first. The session picker reads and updates it too.
local RECENT_FOLDER = (os.getenv("XDG_CACHE_HOME") or os.getenv("HOME") .. "/.cache") .. "/rex-session-picker"
local RECENT = RECENT_FOLDER .. "/recent"

local function recent_sessions()
  local ids = {}
  local file = io.open(RECENT)
  if not file then return ids end
  for id in file:lines() do table.insert(ids, id) end
  file:close()
  return ids
end

local function remember_session(session_id)
  local lines = { session_id }
  for _, id in ipairs(recent_sessions()) do
    if id ~= session_id and #lines < 100 then table.insert(lines, id) end
  end
  local file = io.open(RECENT, "w")
  if not file then
    rex.exec{ "/bin/mkdir", "-p", RECENT_FOLDER }
    file = assert(io.open(RECENT, "w"))
  end
  file:write(table.concat(lines, "\n"), "\n")
  file:close()
end

--- Rex's own focus history only steps further back each time, so it can't switch back and forth between two sessions.
local function go_to_last_session(session_id)
  local open = {}
  for _, session in ipairs(assert(rex.call("session.list", {})).sessions) do open[session.session_id] = true end

  remember_session(session_id)
  for _, id in ipairs(recent_sessions()) do
    if id ~= session_id and open[id] then
      remember_session(id)
      remember_seen(id)
      return rex.client.queue("session.select", { session_id = id })
    end
  end
end

-- Rex's own ways to switch, after noting which session you were in.
rex.action{
  name = "leave_session",
  title = "Switch Session and Remember This One",
  args = { action = "string" },
  run = function(ctx, args)
    remember_session(ctx.session_id)
    rex.client.queue(args.action)
  end,
}

rex.action{
  name = "last_session",
  title = "Go to Last Session",
  run = function(ctx)
    remember_seen(ctx.session_id)
    go_to_last_session(ctx.session_id)
  end,
}
rex.bind("ctrl+s>l", "last_session")
rex.bind("ctrl+s>shift+l", "last_session")

rex.action{
  name = "unread_and_back",
  title = "Mark Tab as Unread and Go to Last Session",
  run = function(ctx)
    rex.client.queue("client.tab.unread", { unread = true })
    remember_seen(ctx.session_id, "unread")
    go_to_last_session(ctx.session_id)
  end,
}
rex.bind("ctrl+s>b", "unread_and_back")

-- tmux copy mode
rex.bind("ctrl+s>]", "pane.paste")

-- How many times K has been pressed in each pane, since entering copy mode or pressing J.
local k_presses = {}

local function half_screen()
  local size = rex.block.call(TERMINAL, "size", {})
  return size and math.ceil(size.rows / 2) or 20
end

local function move_copy_cursor(to, count)
  rex.client.queue("pane.copy_mode.move", { to = to, count = count or 1 })
end

rex.action{
  name = "copy_mode",
  title = "Enter Copy Mode with K and J Like tmux",
  run = function(ctx)
    k_presses[ctx.block_id] = 0
    rex.client.queue("pane.copy_mode.enter")
  end,
}
rex.bind("ctrl+s>[", "copy_mode")
rex.bind("ctrl+alt+shift+v", "copy_mode")
rex.bind("shift+cmd+c", "copy_mode")

--- K twice lands on the first line above the screen, as in tmux: the first press goes about halfway there
--- and the second goes the rest. From there, K moves half a screen.
rex.action{
  name = "copy_mode_k",
  title = "Move Copy Mode Cursor Up Half a Screen",
  repeats = true,
  run = function(ctx)
    local presses = (k_presses[ctx.block_id] or 0) + 1
    k_presses[ctx.block_id] = presses
    if presses ~= 2 then return move_copy_cursor("up", half_screen()) end
    move_copy_cursor("screen_top")
    move_copy_cursor("up")
  end,
}
rex.bind("copy/shift+k", "copy_mode_k")

rex.action{
  name = "copy_mode_j",
  title = "Move Copy Mode Cursor Down Half a Screen",
  repeats = true,
  run = function(ctx)
    k_presses[ctx.block_id] = 0
    move_copy_cursor("down", half_screen())
  end,
}
rex.bind("copy/shift+j", "copy_mode_j")

local visit_count = 0
local last_visit = {}

local function remember_visit(block_id)
  visit_count = visit_count + 1
  last_visit[block_id] = visit_count
end

local function collect_rects(layout, rects)
  if layout.block_id then rects[layout.block_id] = layout.rect end
  if layout.split then
    collect_rects(layout.split.before, rects)
    collect_rects(layout.split.after, rects)
  end
  return rects
end

local function tiled_rects(window)
  local rects = {}
  for _, layer in ipairs(window.layers) do
    if layer.kind == "tiled" then collect_rects(layer.layout, rects) end
  end
  return rects
end

--- Whether pane `b` touches the side of pane `a` that `direction` names. Each rect is { x, y, width, height }.
local function is_beside(a, b, direction)
  local function touches(p, q) return math.abs(p - q) < 0.001 end
  local function overlaps(axis)
    return math.min(a[axis] + a[axis + 2], b[axis] + b[axis + 2]) - math.max(a[axis], b[axis]) > 0.001
  end
  if direction == "left" then return touches(b[1] + b[3], a[1]) and overlaps(2) end
  if direction == "right" then return touches(a[1] + a[3], b[1]) and overlaps(2) end
  if direction == "up" then return touches(b[2] + b[4], a[2]) and overlaps(1) end
  return touches(a[2] + a[4], b[2]) and overlaps(1)
end

local function last_visited_beside(window, direction)
  local rects = tiled_rects(window)
  local from = rects[window.focused_block_id]
  if not from then return nil end

  local latest
  for block_id, rect in pairs(rects) do
    if last_visit[block_id] and is_beside(from, rect, direction)
      and (not latest or last_visit[block_id] > last_visit[latest]) then
      latest = block_id
    end
  end
  return latest
end

--- The session's tabs, and the ID of the active one.
local function windows()
  local result = rex.session.view{}
  local view = result and (result.view or result)
  return view and view.windows or {}, view and view.active_window_id
end

local function active_window()
  local all, active_id = windows()
  for _, window in ipairs(all) do
    if window.window_id == active_id then return window end
  end
end

--- Moves to the next pane in a direction. When several panes are next to this one, picks the one you
--- were in last, as tmux does. Rex's own pane.focus always picks the same one.
local function focus_pane(direction)
  local window = active_window()
  if window and window.focused_block_id then remember_visit(window.focused_block_id) end

  local target = window and last_visited_beside(window, direction)
  if not target then return rex.session.focus_direction{ direction = direction } end
  remember_visit(target)
  return rex.session.focus_block{ block_id = target }
end

rex.action{
  name = "focus_pane",
  title = "Focus Last Used Pane in Direction",
  args = { direction = "string" },
  repeats = true,
  run = function(_, args) focus_pane(args.direction) end,
}

-- ctrl+h/j/k/l move between panes, except in Vim and fzf, which use those keys themselves.
local KEEPS_CTRL_HJKL = {
  vi = true, vim = true, nvim = true, view = true, vimdiff = true, nvimdiff = true, fzf = true,
}

local function keeps_ctrl_hjkl()
  local process = rex.block.call(TERMINAL, "process", {})
  local foreground = process and process.foreground
  return foreground ~= nil and KEEPS_CTRL_HJKL[foreground.name] == true
end

for key, direction in pairs({ h = "left", j = "down", k = "up", l = "right" }) do
  rex.bind("ctrl+" .. key, function()
    if keeps_ctrl_hjkl() then return false end
    focus_pane(direction)
    return true
  end)
end

-- Pickers
local function client_info(client_id)
  local result = rex.call("client.list", {})
  for _, client in ipairs(result and result.clients or {}) do
    if client.client_id == client_id then return client.info or {} end
  end
  return {}
end

local function is_ios(client_id)
  return client_info(client_id).platform == "ios"
end

--- The app an action was run from. When `rex do` ran it, that's the app its pane was last used in.
local function app_client(ctx)
  if client_info(ctx.client_id).kind ~= "cli" then return ctx.client_id end
  local result = rex.call("session.list_blocks", { session_id = ctx.session_id })
  for _, block in ipairs(result and result.blocks or {}) do
    if block.block_id == ctx.block_id then return block.owner or ctx.client_id end
  end
  return ctx.client_id
end

--- The tab and pane an action was run from. The iPad app can show a different tab from the one the server
--- calls active, and then ctx.block_id is in the wrong tab. But it owns the panes of the tab it's showing.
local function origin(ctx)
  local client_id = app_client(ctx)
  if not is_ios(client_id) then return active_window(), ctx.block_id end

  local owned = {}
  local result = rex.call("session.list_blocks", { session_id = ctx.session_id })
  for _, block in ipairs(result and result.blocks or {}) do
    if block.owner == client_id and block.window_id then owned[block.window_id] = true end
  end
  for _, window in ipairs(windows()) do
    if owned[window.window_id] then return window, window.focused_block_id end
  end
  return active_window(), ctx.block_id
end

local function call_terminal(ctx, block_id, method, args)
  return rex.call(TERMINAL .. "." .. method, { session_id = ctx.session_id, block_id = block_id, args = args or {} })
end

local PANE_PICKER = os.getenv("HOME") .. "/.config/tmux/scripts/pane-picker"
local MAX_LINES = 1000
-- Comfortably more than 1,000 lines take up, colours included.
local MAX_BYTES = 256 * 1024

local function last_lines(text, count)
  local starts = { 1 }
  for newline in text:gmatch("()\n") do table.insert(starts, newline + 1) end
  return text:sub(starts[math.max(1, #starts - count + 1)])
end

--- The last MAX_LINES lines of the pane's output, with the escape codes that hold the targets of links hidden behind text.
local function recent_output(ctx, block_id)
  local result, err = call_terminal(ctx, block_id, "format", { format = "vt", unwrap = true, trim = true, max_bytes = MAX_BYTES })
  if not result then error(err, 0) end
  if not result.id then return last_lines(result.content, MAX_LINES) end
  -- The first reply holds the oldest output, so read the end of it separately.
  local parts, offset = {}, result.total - MAX_BYTES
  repeat
    local part
    part, err = call_terminal(ctx, block_id, "blob_read", { id = result.id, offset = offset, max_bytes = MAX_BYTES })
    if not part then error(err, 0) end
    table.insert(parts, part.data)
    offset = offset + #part.data
  until part.eof or #part.data == 0
  return last_lines(table.concat(parts), MAX_LINES)
end

--- The share of the window's width that this many columns take up. Rex only takes the size of a floating pane as a share.
local function width_of_columns(columns, ctx, window, block_id)
  local size = call_terminal(ctx, block_id, "size")
  if not size or not window then return 0.3 end
  local pane = tiled_rects(window)[block_id]
  local window_columns = size.columns / (pane and pane[3] or 1)
  return math.min(columns / window_columns, 0.9)
end

local function session_name(session_id)
  local result = rex.call("session.list", {})
  for _, session in ipairs(result and result.sessions or {}) do
    if session.session_id == session_id then return session.label end
  end
end

--- Runs a picker in a floating pane named after the session. Returns an error message if it fails.
local function show_picker(ctx, window, bounds, options)
  options.shell = "none"
  options.login = false
  options.path_prepend = { "/opt/homebrew/bin" }
  local _, err = rex.session.new_layer{
    window_id = window and window.window_id,
    bounds = bounds,
    focus = true,
    layout = rex.layout.block{
      flavor = "com.superlogical.terminal.shell",
      label = session_name(ctx.session_id),
      options = options,
    },
  }
  return err
end

-- Goes back to the pane the picker was opened from. Otherwise Rex picks one when the floating pane closes.
local PICKER_COMMAND = '"$0" "$1" <"$2"; rm -f "$2"; rex focus "$3"'

--- Opens the picker that tmux uses too.
local function open_picker(kind, ctx)
  local window, block_id = origin(ctx)
  local process = call_terminal(ctx, block_id, "process")
  local output_file = os.tmpname()
  local file = assert(io.open(output_file, "w"))
  file:write(recent_output(ctx, block_id))
  file:close()

  -- 40% of the window, or wider when that would cut the links off, e.g. on an iPad.
  local width = math.max(0.4, width_of_columns(50, ctx, window, block_id))
  local err = show_picker(ctx, window, { (1 - width) / 2, 0.3, width, 0.3 }, {
    command = { "/bin/sh", "-c", PICKER_COMMAND, PANE_PICKER, kind, output_file, block_id },
    cwd = process and process.foreground and process.foreground.cwd,
  })
  if err then
    os.remove(output_file)
    error(err, 0)
  end
end

rex.action{
  name = "open_link",
  title = "Open Link from Pane…",
  run = function(ctx) open_picker("link", ctx) end,
}
rex.bind("ctrl+alt+shift+l", "open_link")

rex.action{
  name = "open_file",
  title = "Open File from Pane…",
  run = function(ctx) open_picker("file", ctx) end,
}
rex.bind("ctrl+alt+shift+f", "open_file")

-- Session picker
local SESSION_PICKER = os.getenv("HOME") .. "/.config/rex/session-picker/picker"
local WATCH = os.getenv("HOME") .. "/.config/rex/session-picker/watch.lua"
-- As wide as the tmux popup.
local SESSION_PICKER_COLUMNS = 37

local WATCH_COMMAND = [[
PATH="/opt/homebrew/bin:$PATH"
mkdir "$1" || exit 1
rex do "$0" --args "{\"file\": \"$1/sessions\", \"folders_file\": \"$1/pane-folders\"}" 2>"$1/error"
[ -d "$1" ] && touch "$1/failed"
]]

--- Starts collecting what the session picker shows, and returns the folder it goes in. It runs while the
--- picker's pane is still opening, so the list is there sooner. It stops when the picker removes the folder.
local function start_watching()
  local file = os.tmpname()
  os.remove(file)
  local folder = file .. ".picker"
  assert(rex.exec.start({ "/bin/sh", "-c", WATCH_COMMAND, WATCH, folder }, { detach = true }))
  return folder
end

rex.action{
  name = "session_picker",
  title = "Switch Session with Claude's Status…",
  run = function(ctx)
    local folder = start_watching()
    local window, block_id = origin(ctx)
    local width = width_of_columns(SESSION_PICKER_COLUMNS, ctx, window, block_id)
    local err = show_picker(ctx, window, { (1 - width) / 2, 0.25, width, 0.45 }, {
      command = { SESSION_PICKER, ctx.session_id, block_id, app_client(ctx), folder },
    })
    if err then
      -- The folder might not have been made yet.
      rex.exec{ "/bin/sh", "-c", 'sleep 0.5; rm -rf "$0"', folder }
      error(err, 0)
    end
  end,
}
rex.bind("ctrl+alt+shift+enter", "session_picker")

-- Alacritty
rex.bind("ctrl+alt+shift+w", "pane.go_to")
-- alt+v is Claude Code's voice dictation key.
rex.bind("ctrl+alt+shift+m", "pane.send_key", { key = "alt+v" })
-- Accepts a greyed-out suggestion in zsh or Claude Code and runs it, by sending the right arrow and then enter.
rex.bind("ctrl+alt+shift+k", function()
  rex.block.call(TERMINAL, "write", { data = "\27[C\r" })
  return true
end)
-- alt+j joins lines in nvim.
rex.bind("cmd+j", "pane.send_key", { key = "alt+j" })
