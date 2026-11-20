-- Sort CIDR ranges by address, not by dictionary order.
--
-- :{range}SortCidr     sort the CIDRs in a line range (visual selection works)
-- :SortWhitelistCidrs  sort every values list under whitelist.cidr-ranges
--
-- Saving environment_config.yaml or environment-config.yaml inside a
-- horus-aws-config directory runs :SortWhitelistCidrs before the write.
--
-- An address sorts octet by octet (or IPv6 group by group). The same address
-- then sorts by prefix length, so 10.0.0.0/8 comes before 10.0.0.0/24.
-- IPv4 comes before IPv6. Lines that are not a CIDR stay where they are,
-- and equal CIDRs keep their original order.

local M = {}

local function cmp_key(a, b)
  if a.version ~= b.version then
    return a.version < b.version and -1 or 1
  end
  local n = math.max(#a.parts, #b.parts)
  for i = 1, n do
    local av = a.parts[i] or 0
    local bv = b.parts[i] or 0
    if av ~= bv then
      return av < bv and -1 or 1
    end
  end
  if a.prefix ~= b.prefix then
    return a.prefix < b.prefix and -1 or 1
  end
  return 0
end

local function parse_ipv4(addr)
  local a, b, c, d = addr:match('^(%d+)%.(%d+)%.(%d+)%.(%d+)$')
  if not a then
    return nil
  end
  local octets = { tonumber(a), tonumber(b), tonumber(c), tonumber(d) }
  for _, octet in ipairs(octets) do
    if octet > 255 then
      return nil
    end
  end
  return octets[1] * 16777216 + octets[2] * 65536 + octets[3] * 256 + octets[4]
end

local function split_colon(text)
  local parts = {}
  local start_at = 1
  for i = 1, #text do
    if text:sub(i, i) == ':' then
      parts[#parts + 1] = text:sub(start_at, i - 1)
      start_at = i + 1
    end
  end
  parts[#parts + 1] = text:sub(start_at)
  return parts
end

local function parse_groups(text)
  if text == '' then
    return {}
  end
  local raw = split_colon(text)
  local groups = {}
  for i, group in ipairs(raw) do
    if group == '' then
      return nil
    end
    if group:find('.', 1, true) then
      if i ~= #raw then
        return nil
      end
      local ip = parse_ipv4(group)
      if not ip then
        return nil
      end
      groups[#groups + 1] = math.floor(ip / 65536)
      groups[#groups + 1] = ip % 65536
    elseif not group:match('^%x%x?%x?%x?$') then
      return nil
    else
      groups[#groups + 1] = tonumber(group, 16)
    end
  end
  return groups
end

local function pack_groups(groups)
  if not groups or #groups ~= 8 then
    return nil
  end
  local parts = {}
  for i = 1, 8, 2 do
    parts[#parts + 1] = groups[i] * 65536 + groups[i + 1]
  end
  return parts
end

local function parse_ipv6(addr)
  local first = addr:find('::', 1, true)
  if not first then
    return pack_groups(parse_groups(addr))
  end
  if addr:find('::', first + 2, true) then
    return nil
  end
  local left = parse_groups(addr:sub(1, first - 1))
  local right = parse_groups(addr:sub(first + 2))
  if not left or not right or #left + #right > 7 then
    return nil
  end
  local groups = {}
  for _, group in ipairs(left) do
    groups[#groups + 1] = group
  end
  for _ = 1, 8 - #left - #right do
    groups[#groups + 1] = 0
  end
  for _, group in ipairs(right) do
    groups[#groups + 1] = group
  end
  return pack_groups(groups)
end

--- Parse one CIDR or IP token into a sort key.
--- @param token string
--- @return table|nil key version, numeric parts, and prefix; nil when token is not an IP
function M.parse_cidr(token)
  if type(token) ~= 'string' then
    return nil
  end
  token = token:match('^%s*(.-)%s*$')
  if token == '' then
    return nil
  end

  local addr, prefix_text = token:match('^(.*)/(%d+)$')
  if not addr then
    addr = token
  end
  if addr == '' then
    return nil
  end

  local version, parts, max_prefix
  if addr:find(':', 1, true) then
    parts = parse_ipv6(addr)
    version = 6
    max_prefix = 128
  else
    local ip = parse_ipv4(addr)
    if not ip then
      return nil
    end
    parts = { ip }
    version = 4
    max_prefix = 32
  end
  if not parts then
    return nil
  end

  local prefix = prefix_text and tonumber(prefix_text) or max_prefix
  if prefix > max_prefix then
    return nil
  end
  return { version = version, parts = parts, prefix = prefix }
end

local function strip_inline_comment(line)
  local in_single = false
  local in_double = false
  for i = 1, #line do
    local char = line:sub(i, i)
    if char == "'" and not in_double then
      in_single = not in_single
    elseif char == '"' and not in_single then
      in_double = not in_double
    elseif char == '#' and not in_single and not in_double then
      local prev = i > 1 and line:sub(i - 1, i - 1) or ''
      if prev == '' or prev:match('%s') then
        return line:sub(1, i - 1)
      end
    end
  end
  return line
end

--- Sort key for a buffer line, or nil when the line has no CIDR.
--- @param line string
--- @return table|nil
function M.line_sort_key(line)
  if line:match('^%s*$') or line:match('^%s*#') then
    return nil
  end
  local code = strip_inline_comment(line):gsub('\r$', '')
  local quoted = code:match('["\']([^"\']+)["\']')
  if quoted then
    local key = M.parse_cidr(quoted)
    if key then
      return key
    end
  end
  for token in code:gmatch('%S+') do
    token = token:gsub('^[%[\'"]+', ''):gsub('[%]\'",]+$', '')
    local key = M.parse_cidr(token)
    if key then
      return key
    end
  end
  return nil
end

--- Sort CIDR lines inside a list of lines.
--- Lines without a CIDR stay in place. CIDR lines are reordered among those slots.
--- @param lines string[]
--- @return string[]
function M.sort_lines(lines)
  local slots = {}
  local items = {}
  for i, line in ipairs(lines) do
    local key = M.line_sort_key(line)
    if key then
      slots[#slots + 1] = i
      items[#items + 1] = { line = line, key = key, idx = i }
    end
  end
  table.sort(items, function(a, b)
    local cmp = cmp_key(a.key, b.key)
    if cmp ~= 0 then
      return cmp < 0
    end
    return a.idx < b.idx
  end)
  local sorted = {}
  for i, line in ipairs(lines) do
    sorted[i] = line
  end
  for n, slot in ipairs(slots) do
    sorted[slot] = items[n].line
  end
  return sorted
end

local function match_key(line)
  local indent, key, rest = line:match('^(%s*)([%w_][%w_-]*):(.*)$')
  if not indent then
    return nil, nil
  end
  if rest:match('^%s*$') or rest:match('^%s+#') then
    return #indent, key
  end
  return nil, nil
end

local function is_blank_or_comment(line)
  return line:match('^%s*$') ~= nil or line:match('^%s*#') ~= nil
end

-- Last line that still belongs to the block opened by a key.
-- These files indent list items under the key, so a less-indented line ends the block.
local function block_end(lines, key_line, key_indent)
  local last = key_line
  for i = key_line + 1, #lines do
    if not is_blank_or_comment(lines[i]) then
      local indent = #lines[i]:match('^(%s*)')
      if indent <= key_indent then
        break
      end
      last = i
    end
  end
  return last
end

--- Line ranges (1-indexed, inclusive) of each values list under whitelist.cidr-ranges.
--- @param lines string[]
--- @return {start: integer, finish: integer}[]
function M.whitelist_value_ranges(lines)
  local ranges = {}
  local i = 1
  while i <= #lines do
    local indent, key = match_key(lines[i])
    if key ~= 'whitelist' then
      i = i + 1
    else
      local whitelist_end = block_end(lines, i, indent)
      local j = i + 1
      while j <= whitelist_end do
        local cidr_indent, cidr_key = match_key(lines[j])
        if cidr_key ~= 'cidr-ranges' or cidr_indent <= indent then
          j = j + 1
        else
          local cidr_end = block_end(lines, j, cidr_indent)
          local k = j + 1
          while k <= cidr_end do
            local values_indent, values_key = match_key(lines[k])
            if values_key == 'values' and values_indent > cidr_indent then
              local values_end = block_end(lines, k, values_indent)
              if values_end > k then
                ranges[#ranges + 1] = { start = k + 1, finish = values_end }
              end
              k = values_end + 1
            else
              k = k + 1
            end
          end
          j = cidr_end + 1
        end
      end
      i = whitelist_end + 1
    end
  end
  return ranges
end

--- Sort every values list under whitelist.cidr-ranges.
--- @param lines string[]
--- @return string[] sorted
--- @return {start: integer, finish: integer, lines: string[]}[] edits ranges whose order changed
function M.sort_whitelist_lines(lines)
  local sorted = {}
  for i, line in ipairs(lines) do
    sorted[i] = line
  end
  local edits = {}
  for _, range in ipairs(M.whitelist_value_ranges(lines)) do
    local slice = {}
    for line_nr = range.start, range.finish do
      slice[#slice + 1] = lines[line_nr]
    end
    local slice_sorted = M.sort_lines(slice)
    local changed = false
    for offset = 1, #slice do
      if slice[offset] ~= slice_sorted[offset] then
        changed = true
        break
      end
    end
    if changed then
      for offset = 1, #slice_sorted do
        sorted[range.start + offset - 1] = slice_sorted[offset]
      end
      edits[#edits + 1] = {
        start = range.start,
        finish = range.finish,
        lines = slice_sorted,
      }
    end
  end
  return sorted, edits
end

--- Whether a path is an environment config file in a horus-aws-config checkout.
--- @param path string
--- @return boolean
function M.is_env_config(path)
  local base = path:match('[^/\\]+$')
  if base ~= 'environment_config.yaml' and base ~= 'environment-config.yaml' then
    return false
  end
  return path:find('/horus-aws-config/', 1, true) ~= nil
    or path:find('\\horus-aws-config\\', 1, true) ~= nil
end

local function apply_edits(bufnr, edits)
  table.sort(edits, function(a, b)
    return a.start > b.start
  end)
  local can_undojoin = bufnr == vim.api.nvim_get_current_buf()
  local join_next = false
  for _, edit in ipairs(edits) do
    if join_next and can_undojoin then
      pcall(vim.cmd.undojoin)
    end
    vim.api.nvim_buf_set_lines(bufnr, edit.start - 1, edit.finish, false, edit.lines)
    join_next = true
  end
end

local function report(count, from_save)
  if count == 0 then
    if not from_save then
      vim.notify('Whitelist CIDRs already in order', vim.log.levels.INFO)
    end
    return
  end
  local noun = count == 1 and 'list' or 'lists'
  local when = from_save and ' before save' or ''
  vim.notify(('Sorted %d whitelist CIDR %s%s'):format(count, noun, when), vim.log.levels.INFO)
end

--- Sort CIDR lines in a buffer line range.
--- @param bufnr integer
--- @param line1 integer 1-indexed, inclusive
--- @param line2 integer 1-indexed, inclusive
function M.sort_range(bufnr, line1, line2)
  if not vim.bo[bufnr].modifiable then
    vim.notify('Buffer is not modifiable', vim.log.levels.WARN)
    return
  end
  local lines = vim.api.nvim_buf_get_lines(bufnr, line1 - 1, line2, false)
  local sorted = M.sort_lines(lines)
  local changed = false
  for i = 1, #lines do
    if lines[i] ~= sorted[i] then
      changed = true
      break
    end
  end
  if not changed then
    return
  end
  vim.api.nvim_buf_set_lines(bufnr, line1 - 1, line2, false, sorted)
end

--- Sort whitelist.cidr-ranges values lists in a buffer.
--- @param bufnr integer
--- @param from_save? boolean quiet when nothing changed
--- @return integer count of lists whose order changed
function M.sort_whitelist_buffer(bufnr, from_save)
  if not vim.bo[bufnr].modifiable then
    if not from_save then
      vim.notify('Buffer is not modifiable', vim.log.levels.WARN)
    end
    return 0
  end
  local lines = vim.api.nvim_buf_get_lines(bufnr, 0, -1, false)
  local _, edits = M.sort_whitelist_lines(lines)
  if #edits > 0 then
    apply_edits(bufnr, edits)
  end
  report(#edits, from_save)
  return #edits
end

vim.api.nvim_create_user_command('SortCidr', function(opts)
  M.sort_range(0, opts.line1, opts.line2)
end, {
  range = true,
  desc = 'Sort CIDRs in the line range by address, then prefix length',
})

vim.api.nvim_create_user_command('SortWhitelistCidrs', function()
  M.sort_whitelist_buffer(0, false)
end, {
  desc = 'Sort values lists under whitelist.cidr-ranges by address',
})

local group = vim.api.nvim_create_augroup('horus-aws-config-cidr-sort', { clear = true })
vim.api.nvim_create_autocmd('BufWritePre', {
  group = group,
  pattern = { 'environment_config.yaml', 'environment-config.yaml' },
  desc = 'Sort whitelist CIDRs in horus-aws-config environment config',
  callback = function(args)
    local name = vim.api.nvim_buf_get_name(args.buf)
    if not M.is_env_config(name) then
      return
    end
    M.sort_whitelist_buffer(args.buf, true)
  end,
})

return M
