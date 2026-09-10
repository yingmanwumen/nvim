return {
  "nvim-treesitter/nvim-treesitter",
  lazy = false,
  build = ":TSUpdate",
  config = function()
    vim.api.nvim_create_autocmd("FileType", {
      callback = function()
        -- Start only when Neovim has a parser for the current filetype.
        pcall(vim.treesitter.start)
      end,
    })
  end,
}
