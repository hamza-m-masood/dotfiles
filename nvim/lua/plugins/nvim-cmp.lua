return {
  "Saghen/blink.cmp",
  opts = {
    enabled = function()
      return (vim.bo.ft ~= "markdown")
    end,
  },
}
