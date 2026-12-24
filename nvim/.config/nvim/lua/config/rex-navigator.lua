local M = {}

local DIRECTIONS = { h = "Left", j = "Down", k = "Up", l = "Right" }

local navigate

--- Makes vim-tmux-navigator's commands move to the next Rex pane when there is no Neovim split left
--- in that direction. Does nothing outside Rex, or in tmux, where the plugin already does this.
function M.setup()
  if vim.g.vscode or not vim.env.REX_BLOCK or vim.env.TMUX then return end

  for key, direction in pairs(DIRECTIONS) do
    vim.api.nvim_create_user_command("TmuxNavigate" .. direction, function()
      navigate(key, direction:lower())
    end, { force = true })
  end
end

function navigate(key, direction)
  local window = vim.api.nvim_get_current_win()
  -- wincmd raises an error in the command-line window (q:), which can't be left this way.
  if not pcall(vim.cmd.wincmd, key) then return end
  if vim.api.nvim_get_current_win() ~= window then return end

  -- focus_pane is defined in ~/.config/rex/init.lua.
  vim.system({ "rex", "do", "focus_pane", "direction=" .. direction, "-s", vim.env.REX_BLOCK })
end

return M
