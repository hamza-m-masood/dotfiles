return {
  "nvim-neotest/neotest",
  dependencies = {
    "thenbe/neotest-playwright",
    dependencies = "nvim-telescope/telescope.nvim",
  },
  config = function()
    local neotest = require("neotest")
    require("neotest").setup({
      adapters = {
        require("neotest-playwright").adapter({
          options = {
            persist_project_selection = true,
            enable_dynamic_test_discovery = true,
          },
        }),
      },
    })

    vim.keymap.set("n", "<leader>tr", require("neotest").run.run, { desc = "Run nearest test" })

    -- vim.keymap.set("n", "<leader>td", function()
    --   neotest.run.run({ strategy = "dap" })
    -- end, { desc = "Debug nearest test" })

    vim.keymap.set("n", "<leader>ts", neotest.run.stop, { desc = "Stop nearest test" })

    vim.keymap.set("n", "<leader>tf", function()
      neotest.run.run(vim.fn.expand("%"))
    end, { desc = "Run file tests" })
    vim.keymap.set("n", "<leader>tps", neotest.summary.open, { desc = "Display summary" })
    vim.keymap.set("n", "<leader>tpp", require("neotest").output.open, { desc = "Display output" })
    vim.keymap.set("n", "<leader>tpo", require("neotest").output_panel.open, { desc = "Display output panel" })
    -- vim.keymap.set("n", "<leader>topc", require("neotest").output_panel.clear, { desc = "Clear output" })
    vim.keymap.set("n", "<C-t>", require("neotest").summary.open, { desc = "Display summary" })
    vim.keymap.set("n", "<leader>tsr", require("neotest").summary.run_marked, { desc = "Run marked tests" })
    vim.keymap.set("n", "<leader>tsc", require("neotest").summary.clear_marked, { desc = "Clear marked tests" })
    vim.keymap.set("n", "<leader>tw", require("neotest").watch.watch, { desc = "Start watching tests" })
    vim.keymap.set("n", "<leader>td", require("neotest").watch.stop, { desc = "Stop watching tests" })
  end,
}
