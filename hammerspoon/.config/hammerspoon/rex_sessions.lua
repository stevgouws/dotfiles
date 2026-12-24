--- Finds, shows and describes sessions in the Rex terminal.
local M = {}

M.BUNDLE_ID = "com.superlogical.rex"

local REX = "/opt/homebrew/bin/rex"

-- Declared up front so the helpers below stay local to this file while sitting under their caller.
local sessionID, macClientID, runJSON, quoted

--- The session in Rex's front window. Its title is "<tab> - <session>".
function M.current(app)
  local window = app:focusedWindow() or app:mainWindow()
  return window and window:title():match("^.* %- (.+)$")
end

function M.exists(session)
  return sessionID(session) ~= nil
end

--- Switches Rex to the session and brings it to the front. Switching needs Remote Control, in Rex's
--- Settings > General.
function M.show(session)
  hs.application.launchOrFocusByBundleID(M.BUNDLE_ID)
  local id, client = sessionID(session), macClientID()
  if not id or not client then return hs.alert.show("Couldn't find " .. session .. " in Rex") end
  local _, switched = hs.execute(REX .. " -C " .. client .. " do session.select session_id=" .. id)
  if not switched then hs.alert.show("Rex didn't switch. Is Remote Control on in its settings?") end
end

--- The session's project folder: the one named like the session that one of its panes is in, or else
--- the folder of its first pane. Rex doesn't store the folder a session started in.
function M.folder(session, folderNamed)
  local id = sessionID(session)
  local folders = id and runJSON("-s " .. id .. " do --json -e " .. quoted([[
    local folders = {}
    for _, block in ipairs(rex.call("session.list_blocks", { session_id = rex.args.session }).blocks) do
      local process = rex.call("com.superlogical.terminal.process", { session_id = rex.args.session, block_id = block.block_id, args = {} })
      if process and process.foreground then table.insert(folders, process.foreground.cwd) end
    end
    return folders
  ]]) .. " session=" .. id)
  for _, folder in ipairs(folders or {}) do
    local project = folderNamed(folder, session)
    if project then return project end
  end
  return folders and folders[1]
end

function sessionID(session)
  local result = runJSON("ls --json")
  for _, candidate in ipairs(result and result.sessions or {}) do
    if candidate.label == session then return candidate.session_id end
  end
end

--- The Rex app on this Mac, as opposed to e.g. an iPad connected to the same server.
function macClientID()
  local result = runJSON("client ls --json")
  for _, client in ipairs(result and result.clients or {}) do
    local info = client.info or {}
    if info.kind == "app" and info.platform == "macos" and client.principal.transport == "unix" then
      return client.client_id
    end
  end
end

function runJSON(arguments)
  local output, succeeded = hs.execute(REX .. " " .. arguments)
  return succeeded and hs.json.decode(output) or nil
end

function quoted(text)
  return "'" .. text:gsub("'", [['\'']]) .. "'"
end

return M
