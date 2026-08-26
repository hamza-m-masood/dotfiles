return {
  "neovim/nvim-lspconfig",
  opts = {
    -- Turn off LSP inlay hints (the ghost type annotations gopls shows next to
    -- variables assigned from function calls). Toggle per-buffer with <leader>uh.
    inlay_hints = { enabled = false },
  },
}
