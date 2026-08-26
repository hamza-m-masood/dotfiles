return {
  "ibhagwan/fzf-lua",
  opts = function(_, opts)
    local fzf = require("fzf-lua")
    local actions = fzf.actions

    -- Modify keymaps for hidden toggle
    opts.files = opts.files or {}
    opts.files.actions = opts.files.actions or {}
    opts.files.actions["ctrl-h"] = actions.toggle_hidden -- Set ctrl-h for toggle hidden

    opts.grep = opts.grep or {}
    opts.grep.actions = opts.grep.actions or {}
    opts.grep.actions["ctrl-h"] = actions.toggle_hidden -- Set ctrl-h for toggle hidden

    -- Remove the old alt-h binding if it exists
    opts.files.actions["alt-h"] = nil
    opts.grep.actions["alt-h"] = nil

    return opts
  end,
}
