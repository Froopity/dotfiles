return {
  'nvim-java/nvim-java',
  ft = 'java',
  config = function()
    require('java').setup()
  end,
  enabled = function()
    return require('user.langs').is_enabled('java')
  end,
  init = function()
    local settings = {
      java = {
        imports = {
          gradle = {
            wrapper = {
              checksums = {
                -- gradle-wrapper.jar for Gradle 9.8.1
                { sha256 = '3b8a25775a69158b5ad2b1d17a80a88dc7b40a352a73eb27d06c612a7ce68e98', allowed = true },
              },
            },
          },
        },
      },
    }

    vim.lsp.config('jdtls', {
      settings = settings,
      -- jdtls validates the gradle wrapper as soon as `initialized` fires,
      -- before nvim's post-init workspace/didChangeConfiguration (`settings`)
      -- arrives, so the checksum has to be sent with `initialize` as well.
      init_options = { settings = settings },
    })
  end,
}
