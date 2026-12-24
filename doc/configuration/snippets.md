---
title: Snippets
---
# Snippets<!-- panvimdoc-ignore-start --> <Badge type="info"><a href="./reference#snippets">Go to default configuration</a></Badge><!-- panvimdoc-ignore-end -->

By default (`snippets.preset = 'auto'`), blink.cmp automatically detects any loaded third-party snippet engine (`LuaSnip`, `mini.snippets`, or `vim-vsnip`) and enables its matching built-in LSP server (`blink_luasnip`, `blink_mini_snippets`, or `blink_vsnip`). When no third-party engine is loaded, blink.cmp uses Neovim's `vim.snippet` API and enables the built-in `blink_snippets` server, which loads [friendly-snippets](https://github.com/rafamadriz/friendly-snippets) (if available) and any VS Code snippets found at `~/.config/nvim/snippets/`.

## Friendly Snippets

When using `blink_snippets`, [friendly-snippets](https://github.com/rafamadriz/friendly-snippets) will be automatically loaded, if available (disable with `friendly_snippets = false`). To [add snippets from a framework to a filetype](https://github.com/rafamadriz/friendly-snippets?tab=readme-ov-file#add-snippets-from-a-framework-to-a-filetype) use `extended_filetypes`:

```lua
vim.lsp.config('blink_snippets', {
  settings = {
    friendly_snippets = true, -- default

    -- see the list of frameworks in: https://github.com/rafamadriz/friendly-snippets/tree/main/snippets/frameworks
    -- and search for possible languages in: https://github.com/rafamadriz/friendly-snippets/blob/main/package.json
    -- the following is just an example, you should only enable the frameworks that you use
    extended_filetypes = {
      markdown = { 'jekyll' },
      sh = { 'shelldoc' },
      php = { 'phpdoc' },
      cpp = { 'unreal' },
    },
  },
})
```

To filter which snippets are shown, use `filter_snippets` which provides the filetype
and name of the snippets file. This function returns `true` if the snippet
should be included in completion results, and `false` if it should be filtered out.

```lua
vim.lsp.config('blink_snippets', {
  settings = {
    -- disable friendly-snippets frameworks
    filter_snippets = function(ft, file)
      return not (string.match(file, 'friendly.snippets') and string.match(file, 'framework'))
    end,
  },
})
```

## Custom snippets

By default, the `blink_snippets` server checks `~/.config/nvim/snippets` for your custom snippets, and you can add additional folders via `vim.lsp.config('blink_snippets', { settings = { search_paths = { ... } } })`. Currently, only VSCode style snippets are supported, but you may look into [Luasnip](https://github.com/L3MON4D3/LuaSnip) if you'd like more advanced functionality. If you're coming from snipmate snippets, [nadiamoe](https://github.com/nadiamoe) wrote [a small tool for converting them to JSON](https://github.com/nadiamoe/snipmate-to-json) (here be dragons! [original discussion](https://github.com/Saghen/blink.cmp/discussions/654#discussioncomment-12083447))

There's a great introduction to writing custom snippets [in the nvim-scissors repo](https://github.com/chrisgrieser/nvim-scissors?tab=readme-ov-file#cookbook--faq). Here's an example, using the linux/mac path for the neovim configuration:

```jsonc
// ~/.config/nvim/snippets/package.json
{
  "name": "personal-snippets",
  "contributes": {
    "snippets": [
      { "language": "lua", "path": "./lua.json" },
      { "language": ["typescriptreact", "javascriptreact"], "path": "./react.json" },
      { "language": "all", "path": "./all.json" }
    ]
  }
}
```

```jsonc
// ~/.config/nvim/snippets/lua.json
{
  "foo": {
    "prefix": "foo",
    "body": [
      "local ${1:foo} = ${2:bar}",
      "return ${3:baz}"
    ]
  }
}
```

## Luasnip

When `L3MON4D3/LuaSnip` is loaded, blink.cmp automatically detects it (`snippets.preset = 'auto'`) and enables `blink_luasnip`. You nay also set `snippets.preset = 'luasnip'` explicitly (e.g. if multiple snippet engines are loaded):

```lua
{
  'saghen/blink.cmp',
  dependencies = { 'saghen/blink.lib', 'L3MON4D3/LuaSnip' },
  opts = {
    -- optional, detected automatically by default
    snippets = { preset = 'luasnip' },
  },
}
```

Configure `blink_luasnip` settings via `vim.lsp.config('blink_luasnip', { settings = { ... } })`.

## `mini.snippets`

When `echasnovski/mini.snippets` is loaded, blink.cmp automatically detects it (`snippets.preset = 'auto'`) and enables `blink_mini_snippets`. You nay also set `snippets.preset = 'mini_snippets'` explicitly (e.g. if multiple snippet engines are loaded):

```lua
{
  'saghen/blink.cmp',
  dependencies = { 'saghen/blink.lib', 'echasnovski/mini.snippets' },
  opts = {
    -- optional, detected automatically by default
    snippets = { preset = 'mini_snippets' },
  },
}
```

Configure `blink_mini_snippets` settings via `vim.lsp.config('blink_mini_snippets', { settings = { ... } })`.

## `vim-vsnip`

 When `hrsh7th/vim-vsnip` is loaded, blink.cmp automatically detects it (`snippets.preset = 'auto'`) and enables `blink_vsnip`. You nay also set `snippets.preset = 'vsnip'` explicitly (e.g. if multiple snippet engines are loaded):

```lua
{
  'saghen/blink.cmp',
  dependencies = { 'saghen/blink.lib', 'hrsh7th/vim-vsnip' },
  opts = {
    -- optional, detected automatically by default
    snippets = { preset = 'vsnip' },
  },
}
```

## Disable all snippets

Drop snippet items from all servers using `lsp['*'].convert`:

```lua
lsp = {
  ['*'] = {
    convert = function(item)
      if item.kind == require('blink.cmp.types').CompletionItemKind.Snippet then return nil end
      return item
    end,
  },
}
```

To also advertise `snippetSupport = false` to LSP servers, override capabilities via `vim.lsp.config`:

```lua
vim.lsp.config('*', {
  capabilities = require('blink.cmp').get_lsp_capabilities({
    textDocument = { completion = { completionItem = { snippetSupport = false } } },
  }),
})
```

Some LSPs may ignore the `snippetSupport` field, in which case you need to set LSP-specific options via `vim.lsp.config`. Some examples:

```lua
-- For `rust_analyzer`
vim.lsp.config('rust_analyzer', {
  settings = {
    ['rust-analyzer'] = {
      completion = {
        callable = {
          -- https://rust-analyzer.github.io/book/configuration.html#completion.callable.snippets
          snippets = 'add_parentheses', -- or 'none'
        },
      },
    },
  },
})

-- For `lua_ls`
vim.lsp.config('lua_ls', {
  settings = {
    Lua = {
      completion = {
        callSnippet = 'Disable',
        keywordSnippet = 'Disable',
      },
    },
  },
})
```

Please open a PR if you know of any other LSPs that require special configuration!
