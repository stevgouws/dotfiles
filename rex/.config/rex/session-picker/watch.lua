-- Keeps a file up to date with the sessions and what Claude is doing in each, for the session picker.
-- Runs until the picker removes the file's folder.
--
-- Usage: rex do watch.lua --args '{"file": "<file to write>", "folders_file": "<file to write>"}'
--
-- Each line is "<session ID><tab><name><tab><working, background, both or 0><tab><blocked, 1 or 0><tab><unseen, 1 or 0>".
-- Working is Claude itself, and background is something it started that's still running, e.g. a shell command.
-- Unseen means Claude finished after you were last in the session, or you marked it as unread. Then come 4 more fields for
-- each pane that's marked as waiting on something: colour, glyph, group and note - see ~/.config/scripts/claude-state.
-- The folders file is written once, with a "<session ID><tab><name><tab><folder>" line for every pane.
local TERMINAL = "com.superlogical.terminal"

local MARKS = os.getenv("HOME") .. "/.local/state/claude-state/rex/"

local SEEN = os.getenv("HOME") .. "/.local/state/rex-session-picker/seen/"

local attached = {}

--- The colour, glyph, group and note that claude-state saved for a pane, or nil when it isn't marked.
local function read_mark(block_id)
  local file = io.open(MARKS .. block_id)
  if not file then return nil end
  local line = file:read("*l")
  file:close()
  return line and line:match("^[^\t]*\t(.*)$")
end

--- When you were last in the session, or "unread" - see remember_seen in init.lua. Empty when it isn't known.
local function last_seen(session_id)
  local file = io.open(SEEN .. session_id)
  if not file then return "" end
  local value = file:read("*l") or ""
  file:close()
  return value
end

--- What Claude is doing in a session, from the status it reports to Rex, and the marks on its panes.
--- Nil when the session has just gone.
local function claude_states(session_id)
  -- Rex only answers questions about a session's panes after attaching to it.
  if not attached[session_id] then
    if not rex.session.attach{ session_id = session_id } then return nil end
    attached[session_id] = true
  end
  local result = rex.call("session.list_blocks", { session_id = session_id })
  if not result then return nil end

  local seen = last_seen(session_id)
  local states, marks = { unseen = seen == "unread" }, {}
  for _, block in ipairs(result.blocks) do
    if block.creator_name == TERMINAL then
      local status = rex.call(TERMINAL .. ".program_status", { session_id = session_id, block_id = block.block_id, args = {} })
      for _, record in ipairs(status and status.records or {}) do
        if record.effective_app == "claude-code" then
          -- Claude reports each background task separately, and only those have an ID.
          local in_background = record.state == "working" and record.id
          states[in_background and "background" or record.state] = true
          -- Both are UTC in the same format, so comparing them as text works. Seconds are precise enough.
          if record.state == "done" and record.updated_at:sub(1, 19) > seen then states.unseen = true end
        end
      end
      table.insert(marks, read_mark(block.block_id))
    end
  end
  return states, marks
end

local function activity(states)
  if states.working and states.background then return "both" end
  return states.working and "working" or states.background and "background" or 0
end

local function one_line(text) return (text:gsub("[\t\n]", " ")) end

local function folder_lines()
  local lines = {}
  for _, session in ipairs(assert(rex.call("session.list", {})).sessions) do
    local result = rex.call("session.list_blocks", { session_id = session.session_id })
    for _, block in ipairs(result and result.blocks or {}) do
      local process = block.creator_name == TERMINAL
        and rex.call(TERMINAL .. ".process", { session_id = session.session_id, block_id = block.block_id, args = {} })
      local folder = process and process.foreground and process.foreground.cwd
      if folder then
        table.insert(lines, session.session_id .. "\t" .. one_line(session.label or "") .. "\t" .. folder .. "\n")
      end
    end
  end
  return table.concat(lines)
end

--- Writes the file in one go, so the picker never reads half of it. Returns false when its folder is gone.
local function write_file(path, text)
  local file = io.open(path .. ".new", "w")
  if not file then return false end
  file:write(text)
  file:close()
  os.rename(path .. ".new", path)
  return true
end

local function session_lines()
  local lines = {}
  for _, session in ipairs(assert(rex.call("session.list", {})).sessions) do
    local states, marks = claude_states(session.session_id)
    if states then
      local fields = {
        session.session_id, one_line(session.label or ""), activity(states), states.blocked and 1 or 0,
        states.unseen and 1 or 0,
      }
      for _, mark in ipairs(marks) do table.insert(fields, mark) end
      table.insert(lines, table.concat(fields, "\t") .. "\n")
    end
  end
  return table.concat(lines)
end

if not write_file(rex.args.file, session_lines()) then return end
write_file(rex.args.folders_file, folder_lines())
repeat rex.sleep(0.5) until not write_file(rex.args.file, session_lines())
