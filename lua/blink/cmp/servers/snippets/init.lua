--- Built-in VS Code / friendly-snippets JSON snippets as completion items.
--- Bodies are LSP snippet text, expanded by the detected snippet engine (`vim.snippet` by default).
---
--- Configure via `vim.lsp.config('blink_snippets', { settings = { ... } })`.

local lsp = require('blink.lib.lsp')
local snippet_utils = require('blink.cmp.snippet.utils')
local Registry = require('blink.cmp.servers.snippets.registry')

local request_id = 0

--- @class blink.cmp.SnippetsSettings
--- @field friendly_snippets boolean Whether to search for friendly-snippets in the runtimepath
--- @field search_paths string[] Paths to search for snippet JSON files
--- @field global_snippets string[] Filetypes whose snippets are available in all buffers
--- @field extended_filetypes table<string, string[]> Additional filetypes to include for a given filetype
--- @field get_filetype fun(bufnr: integer): string Function to determine the filetype for a buffer
--- @field filter_snippets? fun(filetype: string, file: string): boolean Optional filter for snippet files
--- @field clipboard_register? string Register to use for the `$CLIPBOARD` snippet variable
--- @field use_label_description boolean Whether to put the snippet description in `labelDetails.description`

return lsp.server({
  name = 'blink_snippets',
  capabilities = { completionProvider = { resolveProvider = true } },

  settings = require('blink.lib.config').schema({
    friendly_snippets = { true, 'boolean' },
    search_paths = { { vim.fn.stdpath('config') .. '/snippets' }, 'table' },
    global_snippets = { { 'all' }, 'table' },
    extended_filetypes = { {}, 'table' },
    get_filetype = { function(bufnr) return vim.bo[bufnr].filetype end, 'function' },
    filter_snippets = { nil, { 'function', 'nil' } },
    clipboard_register = { nil, { 'string', 'nil' } },
    use_label_description = { false, 'boolean' },
  }),

  on_settings = function(srv) srv.state.registry = nil end,

  handlers = {
    ['textDocument/completion'] = function(params, ctx)
      local bufnr = lsp.util.bufnr(params.textDocument)
      if bufnr == nil then return { isIncomplete = false, items = {} } end

      local srv = ctx.srv
      srv.state.registry = srv.state.registry or Registry.new(srv.settings)
      local registry = srv.state.registry --[[@as blink.cmp.SnippetsRegistry]]

      local filetype = srv.settings.get_filetype(bufnr)
      local row, col = lsp.util.position(params.position)
      local line_before_cursor = (vim.api.nvim_buf_get_lines(bufnr, row, row + 1, false)[1] or ''):sub(1, col)

      request_id = request_id + 1
      local cache_key = request_id

      local items = vim.tbl_map(
        function(snippet) return registry:to_completion_item(snippet, bufnr, row, col, line_before_cursor, cache_key) end,
        registry:get_snippets(filetype)
      )
      return { isIncomplete = false, items = items }
    end,

    ['completionItem/resolve'] = function(item)
      if type(item.insertText) == 'string' then
        local parsed = snippet_utils.safe_parse(item.insertText)
        item.detail = parsed and tostring(parsed) or item.insertText
      end

      local description = item.data and item.data.description
      if description and not item.documentation then item.documentation = lsp.util.markup(description) end
      return item
    end,
  },
})
