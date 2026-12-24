-- Keeps a file up to date with the sessions and what Claude is doing in each, for the session picker.
-- Runs until the picker removes the file's folder.
--
-- Usage: rex do watch.lua --args '{"file": "<file to write>"}'
--
-- Each line is "<session ID><tab><name><tab><working, 1 or 0><tab><blocked, 1 or 0>".
local TERMINAL = "com.superlogical.terminal"

local attached = {}

--- What Claude is doing in a session, from the status it reports to Rex. Nil when the session has just gone.
local function claude_states(session_id)
  -- Rex only answers questions about a session's panes after attaching to it.
  if not attached[session_id] then
    if not rex.session.attach{ session_id = session_id } then return nil end
    attached[session_id] = true
  end
  local result = rex.call("session.list_blocks", { session_id = session_id })
  if not result then return nil end

  local states = {}
  for _, block in ipairs(result.blocks) do
    if block.creator_name == TERMINAL then
      local status = rex.call(TERMINAL .. ".program_status", { session_id = session_id, block_id = block.block_id, args = {} })
      for _, record in ipairs(status and status.records or {}) do
        if record.effective_app == "claude-code" then states[record.state] = true end
      end
    end
  end
  return states
end

local function session_lines()
  local lines = {}
  for _, session in ipairs(assert(rex.call("session.list", {})).sessions) do
    local states = claude_states(session.session_id)
    if states then
      local name = (session.label or ""):gsub("[\t\n]", " ")
      table.insert(lines, table.concat({
        session.session_id, name, states.working and 1 or 0, states.blocked and 1 or 0,
      }, "\t") .. "\n")
    end
  end
  return table.concat(lines)
end

while true do
  local lines = session_lines()
  local file = io.open(rex.args.file .. ".new", "w")
  if not file then return end
  file:write(lines)
  file:close()
  -- Swapped in one go, so the picker never reads half of it.
  os.rename(rex.args.file .. ".new", rex.args.file)
  rex.sleep(0.5)
end
