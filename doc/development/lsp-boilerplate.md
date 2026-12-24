# In-process LSP server boilerplate

In blink.cmp v2, completion sources are standard Neovim LSP servers (either out-of-process or in-process Lua servers, optionally built with `blink.lib.lsp.server`).

If you're missing autocomplete while developing, ensure you have [lazydev.nvim](https://github.com/folke/lazydev.nvim) installed.

## `lsp/my_server.lua`

Neovim scans `:h runtimepath` for LSP definitions to load.

```lua
-- lsp/my_server.lua
--- @type vim.lsp.Config
return {
  cmd = require('my_server'),
  -- Optional: restrict to specific filetypes (omit to attach to all buffers)
  -- filetypes = { 'lua' },
}
```

The user then enables and configures it with Neovim's built-in `vim.lsp` API and optionally with `cmp.lsp`:

```lua
vim.lsp.config('my_server', {
  settings = { some_option = 'some value' },
})
vim.lsp.enable('my_server')

-- Optional: client-side settings (timeout, score_offset, fallback_for, convert, etc.)
-- Note that you may define defaults for these yourself
require('blink.cmp').lsp.config('my_server', {
  score_offset = -2,
})
```

## LSP implementation via `blink.lib.lsp`

The following example uses `blink.lib.lsp` since this library is available to all blink.cmp users. For non-blink.cmp users, it's recommend to include a `pkg.json` (check blink.cmp's) to define blink.lib as a dependency. You may also roll your own implementation from scratch, see `blink.lib.lsp` source code.

```lua
local lsp = require('blink.lib.lsp')
local config = require('blink.lib.config')

return lsp.server({
  name = 'my_server',
  capabilities = {
    completionProvider = {
      -- (Optional) Non-alphanumeric characters that trigger completion
      triggerCharacters = { '.' },
      -- (Optional) Set true if implementing `completionItem/resolve`
      resolveProvider = true,
    },
  },

  -- (Optional) Schema for `vim.lsp.config('my_server', { settings = { ... } })`
  settings = config.schema({
    some_option = { 'default', 'string' },
  }),

  handlers = {
    ['textDocument/completion'] = function(params, ctx)
      local bufnr = lsp.util.bufnr(params.textDocument)
      if bufnr == nil then return { isIncomplete = false, items = {} } end

      local row, col = lsp.util.position(params.position)
      local settings = ctx.srv.settings

      -- You should never filter items based on the keyword, since blink.cmp will
      -- fuzzy match and filter them for you.

      -- https://microsoft.github.io/language-server-protocol/specifications/lsp/3.17/specification/#completionItem
      --- @type blink.cmp.CompletionItem[]
      local items = {}
      for i = 1, 10 do
        --- @type blink.cmp.CompletionItem
        local item = {
          -- Label of the item in the UI
          label = 'foo',
          -- (Optional) Item kind, where `Function` and `Method` will receive
          -- auto brackets automatically
          kind = require('blink.cmp.types').CompletionItemKind.Text,

          -- (Optional) Text to fuzzy match against
          filterText = 'bar',
          -- (Optional) Text to use for sorting
          sortText = 'baz',

          -- Text to be inserted when accepting the item using ONE of:
          --
          -- (Recommended) Control the exact range of text that will be replaced
          textEdit = {
            newText = 'item ' .. i,
            range = {
              -- 0-indexed line and character, end-exclusive
              start = { line = row, character = col },
              ['end'] = { line = row, character = col },
            },
          },
          -- Or omit `textEdit` and use `insertText` / `label` for simple alphanumeric items
          insertTextFormat = vim.lsp.protocol.InsertTextFormat.PlainText,

          -- (Optional) Client-side blink.cmp extensions (stripped before completionItem/resolve)
          -- blink = {
          --   kind_icon = '󰉿',
          --   kind_name = 'Custom',
          --   kind_hl = 'BlinkCmpKindText',
          --   score_offset = 0,
          -- },
        }
        table.insert(items, item)
      end

      return {
        -- When true, blink.cmp will re-request items as the user continues typing
        isIncomplete = false,
        items = items,
      }
    end,

    -- (Optional) Lazily resolve expensive fields (e.g. documentation, additionalTextEdits)
    -- when an item is selected or accepted
    ['completionItem/resolve'] = function(item)
      item = vim.deepcopy(item)
      item.documentation = {
        kind = 'markdown',
        value = '# Foo\n\nBar',
      }
      return item
    end,
  },
})
```

For real-world examples, see the built-in servers in `lua/blink/cmp/servers/` (such as `path/init.lua`, `buffer/init.lua`, and `snippets/init.lua`).

