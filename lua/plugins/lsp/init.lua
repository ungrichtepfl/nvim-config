local KEYMAP_PREFIX = "<leader>lH"

return {
  {
    event = "VeryLazy",
    "neovim/nvim-lspconfig", -- NOTE: Data only repo
  },
  {
    "Hoffs/omnisharp-extended-lsp.nvim",
    lazy = true,
    -- TODO: Setup keymaps if needed
  },
  {
    "b0o/schemastore.nvim",
    lazy = true,
  },
  {
    -- Adds vim namespace to lua, makes writing configs much nicer:
    "folke/lazydev.nvim",
    ft = "lua", -- only load on lua files
    opts = {
      library = {
        -- See the configuration section for more details
        -- Load luvit types when the `vim.uv` word is found
        { path = "${3rd}/luv/library", words = { "vim%.uv" } },
      },
    },
  },
  {
    "mrcjkb/rustaceanvim",
    version = "*",
    lazy = false, -- This plugin is already lazy
    config = function()
      local group = vim.api.nvim_create_augroup("RustaceanvimAfterLsp", { clear = true })
      vim.api.nvim_create_autocmd("User", {
        group = group,
        pattern = "AfterLspAttach",
        callback = function(args)
          local bufnr = args.data.buf
          if vim.bo.filetype == "rust" then
            vim.keymap.set(
              "n",
              "K", -- Override Neovim's built-in hover keymap with rustaceanvim's hover actions
              function() vim.cmd.RustLsp { "hover", "actions" } end,
              { desc = "Rust hover action", buffer = bufnr }
            )
          end
        end,
      })
    end,
  },
  {
    "mrcjkb/haskell-tools.nvim",
    specs = { { "folke/which-key.nvim", opts = { spec = { { KEYMAP_PREFIX, group = "haskell" } } } } },
    version = "*",
    lazy = false, -- This plugin is already lazy
    keys = {
      {
        KEYMAP_PREFIX .. "s",
        function() require("haskell-tools").hoogle.hoogle_signature() end,
        ft = { "haskell", "cabal" },
        desc = "Hoogle: Search type signature under cursor",
      },
      {
        KEYMAP_PREFIX .. "e",
        function() require("haskell-tools").lsp.buf_eval_all() end,
        ft = { "haskell", "cabal" },
        desc = "Haskell: Evaluate all code snippets",
      },
      {
        KEYMAP_PREFIX .. "r",
        function() require("haskell-tools").repl.toggle() end,
        ft = { "haskell", "cabal" },
        desc = "REPL: Toggle GHCi for package",
      },
      {
        KEYMAP_PREFIX .. "rb",
        function() require("haskell-tools").repl.toggle(vim.api.nvim_buf_get_name(0)) end,
        ft = { "haskell", "cabal" },
        desc = "REPL: Toggle GHCi for current buffer",
      },
      {
        KEYMAP_PREFIX .. "rq",
        function() require("haskell-tools").repl.quit() end,
        ft = { "haskell", "cabal" },
        desc = "REPL: Quit GHCi session",
      },
    },
  },
  {
    "Civitasv/cmake-tools.nvim",
    event = "VeryLazy",
    opts = {
      cmake_executor = {
        name = "quickfix",
      },
      cmake_runner = {
        name = "toggleterm",
        opts = {
          direction = "horizontal", -- 'vertical' | 'horizontal' | 'tab' | 'float'
          close_on_exit = false, -- whether close the terminal when exit
        },
      },
      cmake_compile_commands_options = {
        action = "soft_link",
        -- HACK: works around a cmake-tools.nvim bug: utils.softlink fails with EEXIST when a link to another
        -- build directory is already there (e.g. after switching the preset). The plugin calls this right
        -- before it links, so remove the old link here. Remove this function once the plugin is fixed.
        target = function()
          local cwd = vim.uv.cwd()
          local link = cwd .. "/compile_commands.json"
          local stat = vim.uv.fs_lstat(link)
          if stat and stat.type == "link" then
            local ok, err = vim.uv.fs_unlink(link)
            if not ok then
              vim.notify("Cannot remove old " .. link .. ": " .. tostring(err), vim.log.levels.ERROR)
            end
          end
          return cwd
        end,
      },
    },
  },
}
