-- for c, c++

return {
  lsp = "clangd",
  disabled_methods = {
    ["textDocument/formatting"] = true,
    ["textDocument/rangeFormatting"] = true,
  },
  opts = {
    settings = {
      clangd = {
        arguments = {
          "--all-scopes-completion",
          "--background-index",
          "--clang-tidy",
          "--completion-style=detailed",
          "--fallback-style=google",
          "--function-arg-placeholders",
        },
      },
    },
    filetypes = { "c", "cpp", "objc", "objcpp", "cuda" },
  },
}
