local M = {}

---Shell command for new terminals: the default terminal profile of the project's VS Code settings (e.g. one that
---loads an SDK first), else 'shell'. Only the terminal gets that environment, not Neovim itself, so plugin builds
---do not pick up a cross compiler from CC/CXX.
---@return string
function M.terminal_shell()
  local vscode_settings = require "config.vscode_settings"
  local settings = vscode_settings.read(vim.fn.getcwd())
  local command = settings and vscode_settings.default_terminal_command(settings)
  if not command then return vim.o.shell end
  return table.concat(vim.tbl_map(vim.fn.shellescape, command), " ")
end

-- Toggle Terminal --
local term_state = {
  win = -1,
  buf = -1,
}

local function create_split_terminal(buf)
  -- Open split and switch to it
  vim.cmd "belowright split"

  local win = vim.api.nvim_get_current_win()

  if buf and vim.api.nvim_buf_is_valid(buf) then
    vim.api.nvim_win_set_buf(win, buf)
  else
    buf = vim.api.nvim_create_buf(false, true) -- [listed, scratch]
    vim.api.nvim_win_set_buf(win, buf)
    vim.fn.jobstart(M.terminal_shell(), { term = true })
    vim.bo[buf].buflisted = false
  end

  vim.cmd "startinsert"

  return { buf = buf, win = win }
end

function M.toggle_terminal()
  if not vim.api.nvim_win_is_valid(term_state.win) then
    local id = create_split_terminal(term_state.buf)
    term_state.win = id.win
    term_state.buf = id.buf
  else
    vim.api.nvim_win_hide(term_state.win)
    term_state.win = -1
  end
end

function M.mark_filename(mark)
  for _, m in ipairs(vim.fn.getmarklist()) do
    if m.mark:sub(2, 2) == mark then return m.file end
  end
  return nil
end

function M.goto_last_edited()
  local mark = vim.api.nvim_buf_get_mark(0, ".")
  local lcount = vim.api.nvim_buf_line_count(0)
  if mark[1] > 0 and mark[1] <= lcount then pcall(vim.api.nvim_win_set_cursor, 0, mark) end
end

function M.goto_last_cursor_position()
  local mark = vim.api.nvim_buf_get_mark(0, '"')
  local lcount = vim.api.nvim_buf_line_count(0)
  if mark[1] > 0 and mark[1] <= lcount then pcall(vim.api.nvim_win_set_cursor, 0, mark) end
end

local function is_jj_root()
  vim.fn.system "jj root 2>/dev/null"
  return vim.v.shell_error == 0
end

local jj_root_cache = nil
function M.is_jj_root(recompute)
  if jj_root_cache == nil or recompute == true then jj_root_cache = is_jj_root() end
  return jj_root_cache
end

function M.escape_path(path)
  return path:gsub("([^%w%.%-])", function(c) return string.format("%%%02X", string.byte(c)) end)
end

function M.unescape_path(escaped)
  return escaped:gsub("%%(%x%x)", function(hex) return string.char(tonumber(hex, 16)) end)
end

local function get_keyboard_layout()
  local handle = io.popen "setxkbmap -query"
  if handle then
    local result = handle:read "*a"
    handle:close()
    return result
  end
end

function M.is_swiss_keyboard()
  local layout_info = get_keyboard_layout()
  return layout_info and layout_info:match "layout:%s+ch"
end

--- Open a GitHub page using Octo if it is installed otherwise falls back to the browser.
--- @param url string a github.com html url
--- @param opts? { browser?: boolean } skip octo and go straight to the browser
--- @return boolean handled_by_octo
function M.open_github(url, opts)
  local ok, octo = pcall(require, "octo.utils")
  if not (opts and opts.browser) and ok and octo.parse_url(url) then
    vim.cmd { cmd = "Octo", args = { url } }
    return true
  end
  vim.ui.open(url)
  return false
end

function M.codespell_config_path() return vim.fn.expand "~/.config/codespell/codespellrc" end

function M.codespell_wordlist_path() return vim.fn.expand "~/.config/codespell/words.add" end

return M
