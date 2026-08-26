return {
  {
    "ray-x/go.nvim",
    dependencies = {
      "ray-x/guihua.lua",
      "neovim/nvim-lspconfig",
      "nvim-treesitter/nvim-treesitter",
    },
    opts = {
      -- LazyVim's lang.go extra already sets up gopls via lspconfig
      lsp_cfg = false,
      -- LazyVim uses conform.nvim for format-on-save; disable go.nvim's own formatter
      lsp_document_formatting = false,
      -- vim.lsp.codelens.enable() only exists in Neovim 0.10+; disable to avoid the error
      lsp_codelens = false,
      -- go.nvim calls vim.lsp.inlay_hint.enable(true) globally at setup, which
      -- overrides LazyVim's inlay_hints setting in lua/plugins/lsp.lua
      lsp_inlay_hints = { enable = false },
    },
    ft = { "go", "gomod" },
    build = ':lua require("go.install").update_all_sync()',
  },
  {
    "mfussenegger/nvim-lint",
    opts = {
      linters_by_ft = {
        go = {}, -- remove golangcilint; gopls already runs staticcheck + nilness + unusedparams
      },
    },
  },
  {
    "stevearc/conform.nvim",
    opts = {
      formatters_by_ft = {
        -- Remove goimports/gofumpt external processes; gopls handles both via lsp_fallback
        -- (gopls is configured with gofumpt=true and organizes imports natively)
        go = {},
      },
    },
  },
}
