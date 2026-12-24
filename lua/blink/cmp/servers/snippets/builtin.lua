-- Credit to https://github.com/L3MON4D3 (LuaSnip) and https://github.com/garymjr (nvim-snippets)

local nvim = require('blink.lib.nvim')
local utils = require('blink.cmp.lib.utils')

local builtin = { lazy = {} }

--- Higher-order function to cache a value for the duration of a single completion request
local function cached(fn)
  local cache_key = -1
  local cached_value = nil
  return function(key, ...)
    assert(key ~= -1, 'key cannot be -1')
    if cache_key == key then return cached_value end

    cached_value = fn(...)
    cache_key = key
    return cached_value
  end
end

builtin.lazy.TM_FILENAME = cached(function() return vim.fn.expand('%:t') end)
builtin.lazy.TM_FILENAME_BASE = cached(function() return vim.fn.expand('%:t:s?\\.[^\\.]\\+$??') end)
builtin.lazy.TM_DIRECTORY = cached(function() return vim.fn.expand('%:p:h') end)
builtin.lazy.TM_FILEPATH = cached(function() return vim.fn.expand('%:p') end)
builtin.lazy.TM_SELECTED_TEXT = cached(function()
  return vim.fn.trim(vim.fn.getreg(vim.v.register) --[[@as string]], '\n', 2)
end)
builtin.lazy.CLIPBOARD = cached(function(opts)
  return vim.fn.getreg(opts.clipboard_register or vim.v.register) --[[@as string]]
end)

local function buf_to_ws_part()
  local key = 'LSP_WORKSPACE_PARTS'
  local ok, ws_parts = pcall(nvim.buf_get_var, 0, key)
  if not ok then
    local file_path = vim.fn.expand('%:p') --[[@as string]]
    for _, ws in pairs(vim.lsp.buf.list_workspace_folders()) do
      if vim.startswith(file_path, ws) then
        ws_parts = { ws, file_path:sub(#ws + 2) }
        break
      end
    end
    ws_parts = ws_parts or { vim.fn.expand('%:p:h'), vim.fn.expand('%:p:t') }
    nvim.buf_set_var(0, key, ws_parts)
  end
  return ws_parts
end

builtin.lazy.RELATIVE_FILEPATH = cached(function() return buf_to_ws_part()[2] end)
builtin.lazy.WORKSPACE_FOLDER = cached(function() return buf_to_ws_part()[1] end)
builtin.lazy.WORKSPACE_NAME = cached(function() return vim.fs.basename(buf_to_ws_part()[1] or '') end)

for name, fmt in pairs({
  CURRENT_YEAR = '%Y',
  CURRENT_YEAR_SHORT = '%y',
  CURRENT_MONTH = '%m',
  CURRENT_MONTH_NAME = '%B',
  CURRENT_MONTH_NAME_SHORT = '%b',
  CURRENT_DATE = '%d',
  CURRENT_DAY_NAME = '%A',
  CURRENT_DAY_NAME_SHORT = '%a',
  CURRENT_HOUR = '%H',
  CURRENT_MINUTE = '%M',
  CURRENT_SECOND = '%S',
}) do
  builtin.lazy[name] = function() return os.date(fmt) end
end

function builtin.lazy.CURRENT_SECONDS_UNIX() return tostring(os.time()) end

function builtin.lazy.CURRENT_TIMEZONE_OFFSET()
  local ts = os.time()
  local utcdate = os.date('!*t', ts)
  local localdate = os.date('*t', ts)
  localdate.isdst = false
  local h, m = math.modf(os.difftime(os.time(localdate), os.time(utcdate)) / 3600)
  return string.format('%+.4d', 100 * h + 60 * m):gsub('([+-])(%d%d)(%d%d)$', '%1%2:%3')
end

math.randomseed(os.time())

function builtin.lazy.RANDOM() return string.format('%06d', math.random(999999)) end
function builtin.lazy.RANDOM_HEX() return string.format('%06x', math.random(16777216)) end
function builtin.lazy.UUID()
  return ('xxxxxxxx-xxxx-4xxx-yxxx-xxxxxxxxxxxx'):gsub(
    '[xy]',
    function(c) return string.format('%x', c == 'x' and math.random(0, 15) or math.random(8, 11)) end
  )
end

local comments_cache = {}
local function buffer_comment_chars()
  local cs = vim.bo.commentstring
  if comments_cache[cs] then return comments_cache[cs] end

  local comments = { '//', '/*', '*/' }
  local idx = cs:find('%s', 1, true)
  if idx then
    if idx + 1 == #cs then
      comments[1] = vim.trim(cs:sub(1, idx - 1))
    else
      comments[2] = vim.trim(cs:sub(1, idx - 1))
      comments[3] = vim.trim(cs:sub(idx + 2))
    end
  end
  comments_cache[cs] = comments
  return comments
end

builtin.lazy.LINE_COMMENT = cached(function() return buffer_comment_chars()[1] end)
builtin.lazy.BLOCK_COMMENT_START = cached(function() return buffer_comment_chars()[2] end)
builtin.lazy.BLOCK_COMMENT_END = cached(function() return buffer_comment_chars()[3] end)

--- @param col integer 0-indexed cursor column
--- @param line string
--- @return string
local function word_under_cursor(col, line)
  local ind_start, ind_end = 1, #line
  while true do
    local tmp = line:find('%W%w', ind_start)
    if not tmp or tmp > col + 1 then break end
    ind_start = tmp + 1
  end
  local tmp = line:find('%w%W', col + 1)
  if tmp then ind_end = tmp end
  return line:sub(ind_start, ind_end)
end

local augroup = nvim.create_augroup('BlinkCmpSnippetsEager', { clear = true })
nvim.create_autocmd('InsertEnter', {
  group = augroup,
  callback = function()
    local pos = utils.get_vim_pos_cursor(0)
    local line = vim.api.nvim_get_current_line()
    builtin.eager = {
      TM_CURRENT_LINE = line,
      TM_CURRENT_WORD = word_under_cursor(pos.col, line),
      TM_LINE_INDEX = tostring(pos.row),
      TM_LINE_NUMBER = tostring(pos.row + 1),
    }
  end,
})
nvim.create_autocmd('InsertLeave', {
  group = augroup,
  callback = function() builtin.eager = nil end,
})

return builtin
