-- yamlfix is a Python tool that regularly takes longer than the 500ms sync
-- budget (startup alone is ~0.2-0.6s), so yaml formats after the write
-- instead of blocking it and timing out.
local function format_async(bufnr)
  return vim.bo[bufnr].filetype:match('^yaml') ~= nil
end

return {
  'stevearc/conform.nvim',
  event = "BufWritePre",
  opts = function()
    return {
      formatters_by_ft = require('user.langs').formatters_by_ft(),
      formatters = {
        -- Formats with whatever ESLint config the project has (e.g. horus-client's
        -- @stylistic/indent with `parameters: 'first'`). Only layout rules are
        -- auto-fixed (indent, quotes, semis, ...), so semantic fixers like import
        -- ordering don't rewrite the file on save. When no ESLint config is found,
        -- the formatter is unavailable and conform falls back to the LSP (vtsls).
        eslint_d = {
          args = { '--fix-to-stdout', '--fix-type', 'layout', '--stdin', '--stdin-filename', '$FILENAME' },
          cwd = require('conform.util').root_file({
            'eslint.config.js', 'eslint.config.mjs', 'eslint.config.cjs',
            'eslint.config.ts', 'eslint.config.mts', 'eslint.config.cts',
            '.eslintrc', '.eslintrc.js', '.eslintrc.cjs',
            '.eslintrc.json', '.eslintrc.yml', '.eslintrc.yaml',
          }),
          require_cwd = true,
        },
        yamlfix = {
          env = {
            YAMLFIX_WHITELINES = "1",
            YAMLFIX_SEQUENCE_STYLE = "keep_style",
            YAMLFIX_PRESERVE_QUOTES = "true",
            YAMLFIX_LINE_LENGTH = "180"
          },
        },
      },
      format_on_save = function(bufnr)
        if format_async(bufnr) then return end
        return { timeout_ms = 500, lsp_format = 'fallback' }
      end,
      format_after_save = function(bufnr)
        if not format_async(bufnr) then return end
        return { lsp_format = 'fallback' }
      end,
    }
  end,
}
