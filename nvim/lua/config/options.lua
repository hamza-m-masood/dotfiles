-- Options are automatically loaded before lazy.nvim startup
-- Default options that are always set: https://github.com/LazyVim/LazyVim/blob/main/lua/lazyvim/config/options.lua
-- Add any additional options here

-- Include go.mod so LazyVim.root() (and <leader>e) detects Go module cache and stdlib roots
vim.g.root_spec = { "lsp", { ".git", "lua", "go.mod" }, "cwd" }

-- Treat .mdx files as markdown so formatting, linting, LSPs, and autocmds
-- keyed on the "markdown" filetype apply to them too.
vim.filetype.add({
  extension = {
    mdx = "markdown",
  },
})
