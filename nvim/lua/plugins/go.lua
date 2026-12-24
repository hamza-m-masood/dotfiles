local go_keywords = {
  ["break"] = true,
  ["case"] = true,
  ["chan"] = true,
  ["const"] = true,
  ["continue"] = true,
  ["default"] = true,
  ["defer"] = true,
  ["else"] = true,
  ["fallthrough"] = true,
  ["for"] = true,
  ["func"] = true,
  ["go"] = true,
  ["goto"] = true,
  ["if"] = true,
  ["import"] = true,
  ["interface"] = true,
  ["map"] = true,
  ["package"] = true,
  ["range"] = true,
  ["return"] = true,
  ["select"] = true,
  ["struct"] = true,
  ["switch"] = true,
  ["type"] = true,
  ["var"] = true,
}

local function is_go_ident(text)
  if text == "" or go_keywords[text] or text:match("^%d") then
    return false
  end
  return not text:find("[%s!\"#$%%&'()*+,%-./:;<=>?@%[\\%]^`{|}~]")
end

local function get_single_line_text(bufnr, range, encoding)
  if range.start.line ~= range["end"].line then
    return nil
  end
  local line = vim.api.nvim_buf_get_lines(bufnr, range.start.line, range.start.line + 1, false)[1]
  if not line then
    return nil
  end
  local ok_s, start_col = pcall(vim.str_byteindex, line, encoding, range.start.character, false)
  local ok_e, end_col = pcall(vim.str_byteindex, line, encoding, range["end"].character, false)
  if not (ok_s and ok_e) then
    return nil
  end
  return line:sub(start_col + 1, end_col)
end

local function is_import_spec(bufnr, range, encoding)
  local line = vim.api.nvim_buf_get_lines(bufnr, range.start.line, range.start.line + 1, false)[1]
  if not line then
    return false
  end
  local ok_col, start_col = pcall(vim.str_byteindex, line, encoding, range.start.character, false)
  if not ok_col then
    return false
  end
  local ok_node, node = pcall(vim.treesitter.get_node, { bufnr = bufnr, pos = { range.start.line, start_col } })
  while ok_node and node do
    if node:type() == "import_spec" then
      return true
    end
    node = node:parent()
  end
  return false
end

-- gopls's highlightFuncControlFlow emits whole return expressions and return types
-- alongside identifier highlights. Keep identifier, import, printf-verb, and loop/switch
-- keyword highlights while dropping broad return/func control-flow spans.
local function filter_gopls_highlights(_, result, ctx)
  if not result or not ctx or not ctx.bufnr or not vim.api.nvim_buf_is_valid(ctx.bufnr) then
    return
  end
  local client = vim.lsp.get_client_by_id(ctx.client_id)
  if not client then
    return
  end
  local encoding = client.offset_encoding or "utf-16"
  local pos = ctx.params and ctx.params.position
  local write_kind = vim.lsp.protocol.DocumentHighlightKind.Write

  local target_item, target_text, target_len
  if pos then
    for _, item in ipairs(result) do
      local r = item.range
      if
        r.start.line == pos.line
        and r["end"].line == pos.line
        and r.start.character <= pos.character
        and pos.character <= r["end"].character
      then
        local len = r["end"].character - r.start.character
        if not target_len or len < target_len then
          local text = get_single_line_text(ctx.bufnr, r, encoding)
          if text then
            target_item, target_text, target_len = item, text, len
          end
        end
      end
    end
  end

  local filtered = {}
  if target_item and is_go_ident(target_text) then
    for _, item in ipairs(result) do
      local text = get_single_line_text(ctx.bufnr, item.range, encoding)
      if
        text
        and (
          text == target_text
          or (item.kind == write_kind and text:sub(1, 1) == "%")
          or is_import_spec(ctx.bufnr, item.range, encoding)
        )
      then
        filtered[#filtered + 1] = item
      end
    end
  elseif
    target_item
    and (
      is_import_spec(ctx.bufnr, target_item.range, encoding)
      or (target_item.kind == write_kind and target_text:sub(1, 1) == "%")
      or target_text == "for"
      or target_text == "switch"
      or target_text:match("^break%f[%W]")
      or target_text:match("^continue%f[%W]")
    )
  then
    for _, item in ipairs(result) do
      if item.range.start.line == item.range["end"].line then
        filtered[#filtered + 1] = item
      end
    end
  end

  vim.lsp.util.buf_highlight_references(ctx.bufnr, filtered, encoding)
end

return {
  {
    "neovim/nvim-lspconfig",
    opts = {
      servers = {
        gopls = {
          handlers = {
            ["textDocument/documentHighlight"] = filter_gopls_highlights,
          },
        },
      },
    },
  },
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
