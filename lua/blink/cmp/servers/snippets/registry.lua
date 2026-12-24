--- Credit to https://github.com/garymjr/nvim-snippets for the original implementation (MIT)

--- @class blink.cmp.Snippet
--- @field prefix string
--- @field body string
--- @field description? string

local lsp = require('blink.lib.lsp')
local logger = require('blink.cmp.logger')
local kind_snippet = require('blink.cmp.types').CompletionItemKind.Snippet
local snippet_utils = require('blink.cmp.snippet.utils')
local builtin_vars = require('blink.cmp.servers.snippets.builtin')

local user_config = vim.fs.normalize(vim.fn.stdpath('config'))

--- @param path string
--- @return string?
local function read_file(path)
  local file = io.open(path, 'r')
  if not file then return nil end
  local content = file:read('*a')
  file:close()
  return content
end

--- @param path string
--- @param json string
--- @return table
local function parse_json(path, json)
  local ok, parsed = pcall(vim.json.decode, json)
  if not ok then
    logger:notify(
      vim.log.levels.ERROR,
      ('Failed to parse json file "%s" for blink.cmp snippets. Error: %s'):format(path, parsed)
    )
    return {}
  end
  return parsed
end

--- Attempt snippet transformations for malformed bodies (primarily from friendly-snippets)
--- @param body string
--- @param filetype string
--- @return string
local function repair_body(body, filetype)
  body = body
    :gsub(':\\${', ':${')
    :gsub(':${(%w)\\}', ':${%1}')
    :gsub('\\}}', '}}')
    :gsub('\\([%(%))])', '%1')
    :gsub(' \\([%(%))])\\', ' %1\\')
    :gsub('([%s{%(%[])%$%${', '%1\\$${')
    :gsub('$: ', '\\$: ')
    :gsub('(".*%w)%$(")', '%1\\$%2')
    :gsub('$\\{', '\\${')
    :gsub('(\\?)%$%W*(%$[%w{]+)%W*%$', function(e, a) return (e == '\\' and e or '\\') .. '$' .. a end)
    :gsub('(%${%d+|)([^}]+)(|})', function(s, o, e) return s .. o:gsub('\\', '\\\\') .. e end)

  if filetype == 'terraform' then
    body = body
      :gsub('= "\\${', '= "${')
      :gsub('= %["\\${', '= ["${')
      :gsub('(%${[^}]+})', function(e) return e:gsub('[%.%[%]-]', '_') end)
  end

  return body
end

--- @param body string|string[]
--- @param prefix string|string[]
--- @param filetype string
--- @param is_user_snippet boolean
--- @return string?
local function validate_body(body, prefix, filetype, is_user_snippet)
  if type(body) == 'table' then
    body = table.concat(body, '\n')
  elseif type(body) ~= 'string' then
    return nil
  end

  if snippet_utils.safe_parse(body) then return body end

  body = repair_body(body, filetype)
  if snippet_utils.safe_parse(body) then return body end

  if is_user_snippet then
    local str_prefix = type(prefix) == 'table' and table.concat(prefix, ',') or prefix
    logger:notify(vim.log.levels.WARN, ('Discard snippet `%s` (%s), parsing failed!'):format(str_prefix, filetype))
  end
  return nil
end

--- @param path string
--- @param add fun(ft: string, file: string)
local function scan_path(path, add)
  -- Try VS Code / friendly-snippets package.json first
  local pkg_file = vim.fs.joinpath(path, 'package.json')
  local pkg_data = read_file(pkg_file)
  local contributes = pkg_data and vim.tbl_get(parse_json(pkg_file, pkg_data), 'contributes', 'snippets')
  if contributes then
    for _, s in ipairs(contributes) do
      local langs = type(s.language) == 'string' and { s.language } or (s.language or {})
      local file = vim.fs.normalize(vim.fs.joinpath(path, s.path))
      for _, lang in ipairs(langs) do
        add(lang, file)
      end
    end
    return
  end

  local stat = vim.uv.fs_stat(path)
  if not stat then return end
  if stat.type == 'file' then
    if path:match('%.json$') then add(vim.fn.fnamemodify(path, ':t:r'), path) end
    return
  end

  for name, ftype in vim.fs.dir(path, { depth = math.huge, follow = true }) do
    if (ftype == 'file' or ftype == 'link') and name:match('%.json$') then
      local ft = name:match('^([^/]+)/') or name:sub(1, -6)
      add(ft, vim.fs.joinpath(path, name))
    end
  end
end

--- @class blink.cmp.SnippetsRegistry
--- @field config blink.cmp.SnippetsSettings
--- @field files table<string, string[]>
--- @field cache table<string, blink.cmp.Snippet[]>
local Registry = {}
Registry.__index = Registry

--- @param config blink.cmp.SnippetsSettings
--- @return blink.cmp.SnippetsRegistry
function Registry.new(config)
  local self = setmetatable({ config = config, files = {}, cache = {} }, Registry)

  local search_paths = vim.tbl_map(vim.fs.normalize, config.search_paths)
  if config.friendly_snippets then
    for _, path in ipairs(vim.api.nvim_list_runtime_paths()) do
      if path:match('friendly.snippets') then table.insert(search_paths, path) end
    end
  end

  local filter = config.filter_snippets
  local function add(ft, file)
    if filter and not filter(ft, file) then return end
    self.files[ft] = self.files[ft] or {}
    table.insert(self.files[ft], file)
  end

  for _, path in ipairs(search_paths) do
    scan_path(path, add)
  end

  return self
end

--- @param filetype string
--- @return blink.cmp.Snippet[]
function Registry:get_snippets_for_ft(filetype)
  local loaded = {}
  for _, file in ipairs(self.files[filetype] or {}) do
    local contents = read_file(file)
    if contents then
      local is_user = vim.startswith(file, user_config)
      for key, raw in pairs(parse_json(file, contents)) do
        local prefix = raw.prefix or key
        local body = validate_body(raw.body, prefix, filetype, is_user)
        if body then
          local desc = raw.description or key
          if type(desc) == 'table' then desc = table.concat(desc) end
          local prefixes = type(prefix) == 'table' and prefix or { prefix }
          for _, p in ipairs(prefixes) do
            table.insert(loaded, { prefix = p, body = body, description = desc })
          end
        end
      end
    end
  end
  return loaded
end

--- @param filetype string
--- @param visited? table<string, boolean>
--- @return blink.cmp.Snippet[]
function Registry:get_extended_snippets(filetype, visited)
  local loaded = {}
  visited = visited or { [filetype] = true }
  for _, ft in ipairs(self.config.extended_filetypes[filetype] or {}) do
    if not visited[ft] then
      visited[ft] = true
      vim.list_extend(loaded, self:get_snippets_for_ft(ft))
      vim.list_extend(loaded, self:get_extended_snippets(ft, visited))
    end
  end
  return loaded
end

--- @param filetype string
--- @return blink.cmp.Snippet[]
function Registry:get_snippets(filetype)
  if self.cache[filetype] then return self.cache[filetype] end

  local snips = {}
  for _, ft in ipairs(self.config.global_snippets) do
    vim.list_extend(snips, self:get_snippets_for_ft(ft))
    vim.list_extend(snips, self:get_extended_snippets(ft))
  end
  vim.list_extend(snips, self:get_extended_snippets(filetype))
  vim.list_extend(snips, self:get_snippets_for_ft(filetype))

  self.cache[filetype] = snips
  return snips
end

--- @param snippet string
--- @param cache_key integer
--- @return string
function Registry:expand_vars(snippet, cache_key)
  local parsed = snippet_utils.safe_parse(snippet)
  if not parsed then return snippet end

  local lazy_vars = builtin_vars.lazy
  local eager_vars = builtin_vars.eager or {}
  local resolved = snippet

  for _, child in ipairs(parsed.data.children) do
    local node_type, data = child.type, child.data

    -- Tabstop with placeholder such as `${1:${TM_FILENAME_BASE}}`
    if node_type == vim.lsp._snippet_grammar.NodeType.Placeholder then
      node_type, data = data.value.type, data.value.data
    end

    if node_type == vim.lsp._snippet_grammar.NodeType.Variable then
      local replacement = eager_vars[data.name]
      if not replacement and lazy_vars[data.name] ~= nil then
        replacement = lazy_vars[data.name](cache_key, { clipboard_register = self.config.clipboard_register })
      end

      if replacement then
        -- Escape special chars per snippet grammar EBNF, then escape `%` for `gsub`
        local escaped = replacement:gsub('\\', '\\\\'):gsub('%$', '\\$'):gsub('}', '\\}'):gsub('%%', '%%%%')
        resolved = resolved
          :gsub('%${' .. data.name .. '}', escaped)
          :gsub('%$' .. data.name .. '([^%w_])', escaped .. '%1')
          :gsub('%$' .. data.name .. '$', escaped)
      end
    end
  end

  return resolved
end

--- @param snippet blink.cmp.Snippet
--- @param bufnr integer
--- @param row integer 0-indexed line number
--- @param col integer 0-indexed byte column
--- @param line_before_cursor string
--- @param cache_key integer
--- @return lsp.CompletionItem
function Registry:to_completion_item(snippet, bufnr, row, col, line_before_cursor, cache_key)
  local new_text = self:expand_vars(snippet.body, cache_key)

  -- Find the longest partial prefix just before the cursor (supports non-keyword prefixes like `->`, `!`)
  local start_col --- @type integer?
  for i = #snippet.prefix, 1, -1 do
    local c = col - i + 1
    if c >= 1 and line_before_cursor:sub(c, col) == snippet.prefix:sub(1, i) then
      start_col = c
      break
    end
  end

  --- @type lsp.CompletionItem
  local item = {
    kind = kind_snippet,
    label = snippet.prefix,
    insertTextFormat = vim.lsp.protocol.InsertTextFormat.Snippet,
    insertText = new_text,
    labelDetails = snippet.description and self.config.use_label_description and { description = snippet.description }
      or nil,
    data = { description = snippet.description },
  }

  if start_col ~= nil then
    item.textEdit = lsp.util.text_edit(lsp.util.range(bufnr, row, start_col - 1, row, col), new_text)
  end

  return item
end

return Registry
