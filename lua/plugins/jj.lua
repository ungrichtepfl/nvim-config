local KEYMAP_PREFIX = "<leader>v"

local is_jj_repo = require("config.utils").is_jj_root()

--- Find the change id of the log entry under the cursor, also when the cursor is on its description line.
local function revision_under_cursor()
  local parser = require "jj.core.parser"
  local lines = vim.api.nvim_buf_get_lines(0, 0, vim.api.nvim_win_get_cursor(0)[1], false)
  for i = #lines, 1, -1 do
    local revision = parser.get_revset(lines[i])
    if revision then return revision end
  end
end

--- Forget a bookmark of the log revision under the cursor. Its remote bookmark becomes untracked and
--- with that immutable, so the default log revset no longer shows its commits.
local function forget_bookmark_of_log_revision(log)
  local utils = require "jj.utils"
  local revision = revision_under_cursor()
  if not revision then
    utils.notify("No revision under cursor", vim.log.levels.ERROR)
    return
  end
  local bookmarks = utils.get_bookmarks_for_rev(revision)
  if not bookmarks or #bookmarks == 0 then
    utils.notify("No bookmark found for revision", vim.log.levels.ERROR)
    return
  end
  vim.ui.select(bookmarks, {
    prompt = "Which bookmark do you want to forget?",
    format_item = function(bookmark) return bookmark.name end,
  }, function(choice)
    if not choice then return end
    require("jj.core.runner").execute_async({ "jj", "bookmark", "forget", "exact:" .. choice.name }, function()
      utils.notify(string.format("Forgot bookmark `%s`", choice.name))
      log.log {}
    end, string.format("Could not forget bookmark `%s`", choice.name))
  end)
end

--- Let the user pick the change id or the commit id of the log revision under the cursor and copy it to the
--- system clipboard.
local function copy_id_of_log_revision()
  local utils = require "jj.utils"
  local revision = revision_under_cursor()
  if not revision then
    utils.notify("No revision under cursor", vim.log.levels.ERROR)
    return
  end
  local output, success = require("jj.core.runner").execute(
    { "jj", "log", "--no-graph", "-r", revision, "-T", 'change_id ++ "\\n" ++ commit_id' },
    string.format("Could not read ids of `%s`", revision)
  )
  if not success or not output then return end
  local change_id, commit_id = unpack(vim.split(vim.trim(output), "\n"))
  vim.ui.select({
    { label = "change id: " .. change_id, value = change_id },
    { label = "commit id: " .. commit_id, value = commit_id },
  }, {
    prompt = "Copy which id?",
    format_item = function(item) return item.label end,
  }, function(choice)
    if not choice then return end
    vim.fn.setreg("+", choice.value)
    utils.notify("Copied " .. choice.value)
  end)
end

--- Let the user pick a local bookmark and delete it. jj.nvim's own bookmark_delete asks for the name as text.
local function delete_bookmark()
  local utils = require "jj.utils"
  local bookmarks = utils.get_all_bookmarks()
  if #bookmarks == 0 then
    utils.notify("No bookmarks to delete", vim.log.levels.ERROR)
    return
  end
  local log_open = require("jj.ui.terminal").is_log_buffer_open()
  vim.ui.select(bookmarks, { prompt = "Which bookmark do you want to delete?" }, function(choice)
    if not choice then return end
    require("jj.core.runner").execute_async({ "jj", "bookmark", "delete", "exact:" .. choice }, function()
      utils.notify(string.format("Deleted bookmark `%s`", choice))
      if log_open then require("jj.cmd").log {} end
    end, string.format("Could not delete bookmark `%s`", choice))
  end)
end

return {
  { "NeogitOrg/neogit", enabled = not is_jj_repo },
  { "refractalize/oil-git-status.nvim", enabled = not is_jj_repo },

  {
    "NicolasGB/jj.nvim",
    specs = { { "folke/which-key.nvim", opts = { spec = { { KEYMAP_PREFIX, group = "jj" } } } } },
    enabled = is_jj_repo,
    dependencies = {
      "sindrets/diffview.nvim", -- used as diff backend
      "folke/snacks.nvim", -- for pickers
    },
    opts = {
      diff = {
        backend = "diffview",
      },
      editor = {
        auto_insert = true,
      },
      cmd = {
        describe = {
          editor = {
            keymaps = {
              close = { "q" },
            },
          },
        },
      },
    },
    keys = {
      { KEYMAP_PREFIX .. "s", function() require("jj.cmd").status() end, desc = "JJ status" },
      { KEYMAP_PREFIX .. "l", function() require("jj.cmd").log { limit = 200 } end, desc = "JJ log" },
      { KEYMAP_PREFIX .. "d", function() require("jj.cmd").describe() end, desc = "JJ describe" },
      { KEYMAP_PREFIX .. "c", function() require("jj.cmd").commit() end, desc = "JJ commit (describe + new)" },
      { KEYMAP_PREFIX .. "p", function() require("jj.cmd").push() end, desc = "JJ push" },
      { KEYMAP_PREFIX .. "f", function() require("jj.cmd").fetch() end, desc = "JJ fetch" },
      { KEYMAP_PREFIX .. "b", function() require("jj.cmd").bookmark_move() end, desc = "JJ move bookmark" },
      { KEYMAP_PREFIX .. "t", function() require("jj.cmd").bookmark_track() end, desc = "JJ track remote bookmark" },
      { KEYMAP_PREFIX .. "F", function() require("jj.cmd").bookmark_forget() end, desc = "JJ forget bookmark" },
      { KEYMAP_PREFIX .. "D", delete_bookmark, desc = "JJ delete bookmark" },
      { KEYMAP_PREFIX .. "q", "<cmd>J split<cr>", desc = "JJ split" },
    },
    config = function(_, opts)
      require("jj").setup(opts)

      -- jj.nvim wipes its buffers on close (q) and before re-running a command (e.g. log refresh
      -- after `n`) and relies on that closing the window. When the only other window holds an
      -- unlisted buffer (e.g. snacks dashboard), the window survives as an empty buffer instead,
      -- so close it up front
      local function close_wins(buf)
        if not buf or not vim.api.nvim_buf_is_valid(buf) then return end
        for _, win in ipairs(vim.fn.win_findbuf(buf)) do
          if #vim.api.nvim_tabpage_list_wins(0) > 1 then vim.api.nvim_win_close(win, true) end
        end
      end

      local terminal = require "jj.ui.terminal"
      local run = terminal.run
      terminal.run = function(...)
        close_wins(terminal.state.buf)
        return run(...)
      end

      local buffer = require "jj.core.buffer"
      local close = buffer.close
      buffer.close = function(buf, ...)
        close_wins(buf)
        return close(buf, ...)
      end

      -- jj.nvim has no option for extra log keymaps, so append them to its list
      local log = require "jj.cmd.log"
      local log_keymaps = log.log_keymaps
      log.log_keymaps = function(...)
        local keymaps = log_keymaps(...)
        table.insert(keymaps, {
          modes = { "n" },
          lhs = "F",
          rhs = function() forget_bookmark_of_log_revision(log) end,
          opts = { desc = "Forget bookmark of revision under cursor", nowait = true },
        })
        table.insert(keymaps, {
          modes = { "n" },
          lhs = "Y",
          rhs = copy_id_of_log_revision,
          opts = { desc = "Copy change or commit id of revision under cursor", nowait = true },
        })
        return keymaps
      end
    end,
    init = function()
      vim.api.nvim_create_autocmd("FileType", {
        pattern = "jjdescription",
        callback = function(args)
          vim.keymap.set({ "i" }, "<C-C><C-C>", "<cmd>wq<cr><esc>", { buffer = args.buf, desc = "Write and close" })
        end,
      })
    end,
  },

  -- Interactive hunk/line picker for jj split/squash --interactive
  -- Started through `DiffEditor`, which jj's `ui.diff-editor` setting calls
  {
    "julienvincent/hunk.nvim",
    enabled = is_jj_repo,
    cmd = { "DiffEditor" },
    dependencies = { "MunifTanjim/nui.nvim", "echasnovski/mini.icons" },
    opts = {
      keys = {
        global = {
          focus_tree = { "<leader>b" },
          accept = { "<C-C><C-C>", "<leader><Cr>" },
        },
        diff = {
          prev_hunk = { "[c" },
          next_hunk = { "]c" },
        },
      },
    },
  },
}
