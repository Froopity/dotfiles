-- Use `jk` to exit insert mode
vim.keymap.set('i', 'jk', '<Esc>')

-- Terminal shortcut and exit with esc
-- vim.keymap.set('n', '<leader>t', ':terminal<CR>') -- Conflicts with gitsigns, not really used.
vim.keymap.set('t', '<Esc>', '<C-\\><C-n>')

-- Unbind cmd-line window to stop accidental invocation. Use :<C-f> to open.
vim.keymap.set('n', 'q:', '<nop>')

-- Set cwd to current file
vim.keymap.set('n', '<leader>gd', ':cd %:h<CR>', { desc = 'Set cwd to current file' })

-- Use alt-j/k to navigate QuickFix menu
vim.keymap.set('n', '<A-j>', ':cnext<CR>')
vim.keymap.set('n', '<A-k>', ':cprevious<CR>')

-- Tab/Shift-Tab to select the next/previous completion match, same as C-n/C-p
vim.keymap.set('i', '<Tab>', function()
  return vim.fn.pumvisible() == 1 and '<C-n>' or '<Tab>'
end, { expr = true })
vim.keymap.set('i', '<S-Tab>', function()
  return vim.fn.pumvisible() == 1 and '<C-p>' or '<S-Tab>'
end, { expr = true })

-- Keep Up/Down as command-line history recall even while the wildmenu pum is open
vim.keymap.set('c', '<Up>', function()
  return vim.fn.wildmenumode() == 1 and '<C-e><Up>' or '<Up>'
end, { expr = true })
vim.keymap.set('c', '<Down>', function()
  return vim.fn.wildmenumode() == 1 and '<C-e><Down>' or '<Down>'
end, { expr = true })

-- Select the last pasted text
vim.keymap.set('n', 'gp', "'[v`]", { desc = "Select last pasted text" })

-- Quick replace with automatic escaping
vim.keymap.set('x', '<leader>rr', [["fy:s/\V<C-r>=escape(@f, '/\')<CR>/]])
vim.keymap.set('x', '<leader>ra', [["fy:%s/\V<C-r>=escape(@f, '/\')<CR>/]])

-- Paste unnamed register in insert mode
vim.keymap.set({ 'c', 'i' }, '<C-g>', '<C-r>"', { desc = 'Paste latest yank' })

-- Enter empty lines without switching to insert mode
vim.keymap.set('n', '<CR>', 'o<Esc>')
vim.keymap.set('n', '<S-CR>', 'm`O<Esc>``')
vim.api.nvim_create_autocmd("FileType", { -- Unmap enter when in QuickFix
  pattern = "qf,minifiles",
  callback = function()
    vim.keymap.set("n", "<CR>", "<CR>", { buffer = true })
  end,
})

-- Switch between buffers easily
-- Overrides top/bottom line jump
vim.keymap.set('n', 'H', "<CMD>bprevious<CR>", { desc = "Previous buffer" })
vim.keymap.set('n', 'L', "<CMD>bnext<CR>", { desc = "Next buffer" })

-- Actions on entire buffer
vim.keymap.set('n', '<leader>ya', "mqgg\"+yG'q", { desc = "Yank entire buffer to system clipboard" })
vim.keymap.set('n', '<leader>da', 'gg"_dG', { desc = "Delete entire buffer without yanking" })
vim.keymap.set('n', '<leader>gqa', "mqgggqG'q", { desc = "Format entire buffer" })

-- System clipboard (explicit; y/d/c/p stay on the local unnamed register)
vim.keymap.set({ 'n', 'x' }, '<leader>y', '"+y', { desc = 'Yank to system clipboard' })
vim.keymap.set('n', '<leader>Y', '"+y$', { desc = 'Yank to end of line to system clipboard' })
vim.keymap.set({ 'n', 'x' }, '<leader>d', '"+d', { desc = 'Delete to system clipboard' })
vim.keymap.set({ 'n', 'x' }, '<leader>p', '"+p', { desc = 'Paste from system clipboard' })
vim.keymap.set('n', '<leader>P', '"+P', { desc = 'Paste before from system clipboard' })

-- LSP keymaps
vim.keymap.set('n', '<leader>e', vim.diagnostic.open_float, { desc = 'Show diagnostic error under cursor' })
vim.keymap.set('i', '<C-Space>', function() vim.lsp.completion.get() end, { desc = 'Trigger LSP completion' })
vim.keymap.set('n', 'grd', vim.lsp.buf.definition, { desc = 'Go to definition' })

--- Show signature help for the call at the cursor. If the server has none (e.g. a private
--- constructor), fall back to hover on the callee (the identifier before the enclosing `(`).
local function signature_or_hover()
  local params = vim.lsp.util.make_position_params(0, 'utf-16')
  local lnum, col = unpack(vim.fn.searchpairpos('(', '', ')', 'bnW'))

  vim.lsp.buf_request_all(0, 'textDocument/signatureHelp', params, function(results)
    for _, r in pairs(results) do
      if r.result and r.result.signatures and #r.result.signatures > 0 then
        vim.lsp.buf.signature_help()
        return
      end
    end

    if lnum == 0 then
      vim.notify('No signature help: cursor is not inside a call', vim.log.levels.INFO)
      return
    end

    local hover_params = {
      textDocument = params.textDocument,
      position = { line = lnum - 1, character = math.max(col - 2, 0) },
    }
    vim.lsp.buf_request_all(0, 'textDocument/hover', hover_params, function(hover_results)
      local lines = {}
      for _, r in pairs(hover_results) do
        if r.result and r.result.contents then
          vim.list_extend(lines, vim.lsp.util.convert_input_to_markdown_lines(r.result.contents))
        end
      end
      lines = vim.split(table.concat(lines, '\n'), '\n', { trimempty = true })
      if #lines == 0 then
        vim.notify('No signature help or hover available for callee', vim.log.levels.INFO)
        return
      end
      table.insert(lines, 1, '*(no signature help from server; showing callee hover)*')
      vim.lsp.util.open_floating_preview(lines, 'markdown', { focusable = false, border = 'rounded' })
    end)
  end)
end

vim.keymap.set({ 'i', 'n' }, '<C-k>', signature_or_hover, { desc = 'Signature help (falls back to callee hover)' })

-- Misc
vim.keymap.set('n', '<leader><ESC>', ':nohlsearch<CR>', { silent = true, desc = 'Remove search highlights' })
vim.keymap.set('n', '<leader>M', ':set filetype=markdown<CR>', { silent = true, desc = 'Set filetype to markdown' })
vim.keymap.set('n', '<leader>wm', [[:%s/\r//g<CR>]], { silent = true, desc = 'Strip ^M from buffer' })

-- Mouse: disable click/drag actions, keep scroll wheel, right click pastes without moving the cursor
for _, key in ipairs({
  '<LeftMouse>', '<LeftDrag>', '<LeftRelease>', '<2-LeftMouse>', '<3-LeftMouse>', '<4-LeftMouse>',
  '<MiddleMouse>', '<MiddleDrag>', '<MiddleRelease>',
  '<RightDrag>', '<RightRelease>', '<2-RightMouse>', '<3-RightMouse>', '<4-RightMouse>',
}) do
  vim.keymap.set({ 'n', 'v', 'i' }, key, '<Nop>')
end

vim.keymap.set({ 'n', 'v' }, '<RightMouse>', '"+p', { desc = 'Right click to paste' })
vim.keymap.set('i', '<RightMouse>', '<C-r>+', { desc = 'Right click to paste' })

-- Remove items from quickfix list.
-- `d` to delete Visual selection
local function delete_qf_items()
  local mode = vim.api.nvim_get_mode()['mode']

  local start_idx
  local count

  if mode == 'n' then
    -- Normal mode
    start_idx = vim.fn.line('.')
    count = vim.v.count > 0 and vim.v.count or 1
  else
    -- Visual mode
    local v_start_idx = vim.fn.line('v')
    local v_end_idx = vim.fn.line('.')

    start_idx = math.min(v_start_idx, v_end_idx)
    count = math.abs(v_end_idx - v_start_idx) + 1

    -- Go back to normal
    vim.api.nvim_feedkeys(
      vim.api.nvim_replace_termcodes(
        '<esc>', -- what to escape
        true,    -- Vim leftovers
        false,   -- Also replace `<lt>`?
        true     -- Replace keycodes (like `<esc>`)?
      ),
      'x',       -- Mode flag
      false      -- Should be false, since we already `nvim_replace_termcodes()`
    )
  end

  local qflist = vim.fn.getqflist()

  for _ = 1, count, 1 do
    table.remove(qflist, start_idx)
  end

  vim.fn.setqflist(qflist, 'r')
  vim.fn.cursor(start_idx, 1)
end

vim.api.nvim_create_autocmd('FileType', {
  group = custom_group,
  pattern = 'qf',
  callback = function()
    -- Do not show quickfix in buffer lists.
    vim.api.nvim_buf_set_option(0, 'buflisted', false)

    -- Escape closes quickfix window.
    vim.keymap.set(
      'n',
      '<ESC>',
      '<CMD>cclose<CR>',
      { buffer = true, remap = false, silent = true }
    )

    -- `dd` deletes an item from the list.
    vim.keymap.set('n', 'dd', delete_qf_items, { buffer = true })
    vim.keymap.set('x', 'd', delete_qf_items, { buffer = true })
  end,
  desc = 'Quickfix tweaks',
})
