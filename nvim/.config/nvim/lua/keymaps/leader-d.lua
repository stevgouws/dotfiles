if vim.g.vscode then
  -- From my Review Order extension, in ~/.config/vscode/review-order.
  vim.keymap.set("n", "<leader>dn", function()
    require("vscode").action("reviewOrder.next")
  end, { desc = "Diff: open next diff to review" })

  vim.keymap.set("n", "<leader>dp", function()
    require("vscode").action("reviewOrder.previous")
  end, { desc = "Diff: open previous diff to review" })
end
