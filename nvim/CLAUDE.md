# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Overview

This is a [LazyVim](https://www.lazyvim.org/)-based Neovim configuration. LazyVim provides the base framework with sensible defaults; this repo extends and overrides it.

## Architecture

**Entry point:** `init.lua` → `lua/config/lazy.lua` (bootstraps lazy.nvim and loads LazyVim + custom specs)

**Directory layout:**
- `lua/config/` — core config: `lazy.lua`, `options.lua`, `keymaps.lua`, `autocmds.lua`
- `lua/plugins/` — one file per plugin override or custom plugin; lazy.nvim auto-discovers all `.lua` files here
- `lazyvim.json` — tracks which LazyVim extras are enabled
- `lazy-lock.json` — pinned plugin versions (commit this when adding/updating plugins)
- `stylua.toml` — Lua formatter config (2-space indent, 120-char line width)

## Adding / Modifying Plugins

Each plugin gets its own file in `lua/plugins/`. The file returns a plugin spec table:

```lua
return {
  "author/plugin-name",
  opts = { ... },   -- merged with LazyVim defaults via lazy.nvim
  keys = { ... },
}
```

To disable a LazyVim-bundled plugin, add it to `lua/plugins/disable.lua` with `enabled = false`.

## Lua Formatting

Format Lua files with StyLua (config in `stylua.toml`):

```bash
stylua lua/
```

## LazyVim Extras Active

Managed via `lazyvim.json` / `:LazyExtras`. Currently enabled:
- **Languages:** Go, Helm, Markdown, Astro, Terraform, JSON, Tailwind
- **Editor:** aerial, harpoon2, mini-diff
- **Coding:** mini-surround
- **Formatting:** prettier
- **Debugging:** DAP
- **Utilities:** Octo (GitHub)

To add an extra, use `:LazyExtras` inside Neovim — it writes `lazyvim.json` automatically.

## Custom Keymaps

Only non-LazyVim keymaps live in this repo:

| Key | Mode | Action |
|-----|------|--------|
| `<leader>r` | n | Save + `:GoRun` |
| `<leader>ot` | n | opencode: toggle panel |
| `<leader>oa` | n/v | opencode: ask about code/selection |
| `<leader>o+` | n/v | opencode: add buffer/selection to prompt |
| `<leader>oe` | n | opencode: explain code |
| `<leader>on` | n | opencode: new session |
| `<leader>os` | n | opencode: select prompt |
| `<leader>tr` | n | neotest: run nearest test |
| `<leader>tf` | n | neotest: run file |
| `<leader>ts` | n | neotest: stop |
| `<leader>tw` | n | neotest: watch |
| `<C-h>` | — | fzf-lua: toggle hidden files |

## Custom Autocmds

- **Markdown / GitCommit / Pandoc:** `textwidth=75`, `colorcolumn=75`, `wrap`, spell off
- **Helm templates:** files matching `*/templates/*.tpl` get `filetype=helm`

## LSP Notes

- **harper-ls** — grammar/spell LSP; uses `~/.config/nvim/en.utf-8.add` as custom dictionary
- **helm-ls** — via `qvalentin/helm-ls.nvim`
- **blink.cmp** — completion engine (disabled for Markdown buffers)
- **neoconf** + `.neoconf.json` — provides Neovim/plugin API types to lua_ls

## Testing (Playwright)

neotest + neotest-playwright is configured in `lua/plugins/test.lua` and `lua/plugins/playwright.lua`. Run tests from inside Neovim with the `<leader>t*` keymaps above.
