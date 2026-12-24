---
title: LSP
---
# LSP<!-- panvimdoc-ignore-start --> <Badge type="info"><a href="./reference#lsp">Go to default configuration</a></Badge><!-- panvimdoc-ignore-end -->
::: info
Check out the [recipes](../recipes.md#lsp) for some common configurations
:::

Unlike in V1 where blink.cmp provided a sources interface, blink.cmp v2 interacts only with LSPs for getting completion items, trigger characters, documentation and signature help. The `blink_buffer`, `blink_path`, `blink_{snippets,luasnip,mini_snippets,vsnip}`, `blink_cmdline`, and `blink_omnifunc` in-process servers are built-in. Check out the [in-process LSP boilerplate](../development/lsp-boilerplate.md) to learn how to write your own!

## Built-in in-process LSP servers

Every attached LSP server with `completionProvider` is queried by default. blink.cmp ships with the following in-process servers (defined in `lsp/blink_*.lua`):

- **Enabled automatically in `setup()`**: `blink_buffer`, `blink_path`, `blink_cmdline`
- **Snippet servers (auto-enabled based on `snippets.preset`)**: `blink_snippets`, `blink_luasnip`, `blink_mini_snippets`, `blink_vsnip`
- **Opt-in**: `blink_omnifunc` (enable with `vim.lsp.enable('blink_omnifunc')`)

Because they are standard Neovim LSPs, you start/stop them with `vim.lsp.enable(name, enable)` and configure their server settings with `vim.lsp.config(name, { settings = { ... } })`.

## Client-side policy (`lsp`)

To control how blink.cmp queries and processes items from any LSP server (built-in or external), use `opts.lsp` in `setup()`, or call `require('blink.cmp').lsp.config(name, opts, filter)` and `require('blink.cmp').lsp.enable(name, enable, filter)` directly. Use `'*'` to target all servers, or pass a list of server names.

See the [reference](./reference.md#lsp) for the default configuration options and per-server settings.

```lua
-- Inside require('blink.cmp').setup({ ... })
lsp = {
  -- Applies to all servers
  ['*'] = {
    min_keyword_length = 0,
  },
  blink_buffer = {
    -- Always show buffer completions alongside LSP (overrides default fallback_for)
    fallback_for = {},
  },
  emmet_ls = {
    score_offset = -10,
  },
}
```

Or dynamically / scoped by buffer or filetype via the Lua API:

```lua
local cmp = require('blink.cmp')

-- Disable blink_buffer globally
cmp.lsp.enable('blink_buffer', false)

-- Disable blink_buffer in markdown files
cmp.lsp.enable('blink_buffer', false, { filetype = 'markdown' })

-- Enable blink_path in the cmdline mirror buffer
cmp.lsp.enable('blink_path', true, { filetype = 'blink-cmdline' })

-- Set options for a specific buffer
cmp.lsp.config('lua_ls', { max_items = 20 }, { bufnr = 0 })
```

### Policy options

All of the fields below apply to any server (or `'*'`):

```lua
lsp = {
  lua_ls = {
    enabled = true, -- boolean | fun(ctx: blink.cmp.Context): boolean. Whether blink queries this server
    autotrigger = true, -- When false, this server's triggerCharacters never open the menu
    timeout_ms = 2000, -- How long to wait for this server before showing the menu (`0` = never wait / async)
    min_keyword_length = 0, -- integer | fun(ctx: blink.cmp.Context): integer. Ignored on trigger characters and manual triggers
    max_items = nil, -- integer | fun(ctx: blink.cmp.Context): integer. Max items shown after fuzzy matching
    score_offset = 0, -- integer | fun(ctx: blink.cmp.Context): integer. Added to fuzzy score of every item
    fallback_for = nil, -- string[]. Server names (`'*'`, `'!name'`) this server falls back for
    fallback_mode = 'response', -- 'response' (0 items returned) | 'match' (0 items after fuzzy matching)
    -- Per-item transform function. Return nil to drop the item. `'*'` runs first, then the named server.
    convert = function(item, ctx) return item end,
  },
}
```

### Show Buffer completions with LSP

By default, `blink_buffer` is configured with `fallback_for = { '*', '!blink_snippets', '!blink_luasnip', '!blink_mini_snippets', '!blink_vsnip' }`, so it only shows when no other non-snippet server returns items. You may always show buffer completions alongside LSP via:

```lua
lsp = {
  blink_buffer = {
    fallback_for = {},
  },
}
```

## Cmdline servers

Cmdline completions run through a hidden mirror buffer (`blink://cmdline`, filetype `blink-cmdline`) where servers are opt-in (`blink_cmdline` and `blink_buffer` are enabled by default). See the [cmdline documentation](../modes/cmdline.md) for details.

## Using `nvim-cmp` and `blink.cmp` v1 sources

A compatibility layer for `nvim-cmp` and `blink.cmp` v1 sources is being developed in [blink.compat](https://github.com/Saghen/blink.compat). Please open any issues with `blink.compat` in that repo

## Checking status of servers

The command `:BlinkCmp status` (or `:checkhealth blink.cmp`) can be used to view which built-in in-process servers are enabled/running and which completion clients are attached to the current buffer. You can also use Neovim's `:checkhealth vim.lsp` and `:lsp restart <name>`.

## Community sources

::: warning
Most community plugins listed below were written for **blink.cmp v1**'s `sources` API and will need to be migrated to in-process LSP servers or used via [blink.compat](https://github.com/saghen/blink.compat).
:::

Here is a non-exhaustive list of third-party plugins providing additional completion sources. Please open a PR to add yours.

- [blink-cmp-agda-symbols](https://github.com/4e554c4c/blink-cmp-agda-symbols) by `4e554c4c`: [Agda](https://wiki.portal.chalmers.se/agda/pmwiki.php) symbols
- [blink-cmp-avante](https://github.com/Kaiser-Yang/blink-cmp-avante) by `Kaiser-Yang`: [Avante](https://github.com/yetone/avante.nvim)
- [blink-cmp-conventional-commits](https://github.com/disrupted/blink-cmp-conventional-commits) by `disrupted`: Git [conventional commits](https://www.conventionalcommits.org)
- [blink-cmp-copilot-chat](https://github.com/pxwg/blink-cmp-copilot-chat) by `pxwg`: [CopilotChat.nvim](https://github.com/CopilotC-Nvim/CopilotChat.nvim)
- [blink-cmp-copilot](https://github.com/giuxtaposition/blink-cmp-copilot) by `giuxtaposition`: Github Copilot
- [blink-cmp-ctags](https://github.com/netmute/blink-cmp-ctags) by `netmute`: Ctags
- [blink-cmp-dap](https://github.com/mayromr/blink-cmp-dap) by `mayromr`: DAP repl
- [blink-cmp-dat-word](https://github.com/xieyonn/blink-cmp-dat-word) by `xieyonn`: Word
- [blink-cmp-deps](https://github.com/Mestane/blink-cmp-deps) by `Mestane`: Maven dependency coordinates and versions
- [blink-cmp-dictionary](https://github.com/Kaiser-Yang/blink-cmp-dictionary) by `Kaiser-Yang`: Word
- [blink-cmp-env](https://github.com/bydlw98/blink-cmp-env) by `bydlw98`: Environment variables
- [blink-cmp-emoji](https://github.com/timrydefalk/blink-cmp-emoji) by `timrydefalk`: Unicode Emoji v17.0 glyphs sans Zero Width Joiner
- [blink-cmp-ghostty](https://github.com/barrettruth/blink-cmp-ghostty) by `barrettruth`: [Ghostty](https://ghostty.org/) terminal
- [blink-cmp-git](https://github.com/Kaiser-Yang/blink-cmp-git) by `Kaiser-Yang`: Git commits
- [blink-cmp-im](https://github.com/yehuohan/blink-cmp-im) by `yehuohan`: Input Method
- [blink-cmp-kitty](https://github.com/garyhurtz/blink_cmp_kitty) by `garyhurtz`: [Kitty](https://sw.kovidgoyal.net/kitty) terminal
- [blink-cmp-latex](https://github.com/erooke/blink-cmp-latex) by `erooke`: Unicode symbols via latex macros
- [blink-cmp-luasnip-choice](https://github.com/becknik/blink-cmp-luasnip-choice) by `becknik`: [LuaSnip](https://github.com/L3MON4D3/LuaSnip) choice node
- [blink-cmp-nerdfont](https://github.com/timrydefalk/blink-cmp-nerdfont) by `timrydefalk`: Nerdfont glyphs
- [blink-cmp-npm](https://github.com/alexandre-abrioux/blink-cmp-npm.nvim) by `alexandre-abrioux`: NPM package names and versions
- [blink-cmp-register](https://github.com/phanen/blink-cmp-register) by `phanen`: Registers
- [blink-cmp-rg](https://github.com/niuiic/blink-cmp-rg.nvim) by `niuiic`: Ripgrep
- [blink-cmp-spell](https://github.com/ribru17/blink-cmp-spell.git) by `ribru17`: Spell (based on Neovim's spellsuggest)
- [blink-cmp-sshconfig](https://github.com/bydlw98/blink-cmp-sshconfig) by `bydlw98`: SSH config files
- [blink-cmp-supermaven](https://github.com/Huijiro/blink-cmp-supermaven) by `Huijiro`: [supermaven-nvim](https://github.com/supermaven-inc/supermaven-nvim)
- [blink-cmp-tmux](https://github.com/barrettruth/blink-cmp-tmux) by `barrettruth`: [Tmux](https://github.com/tmux/tmux)
- [blink-cmp-tmux](https://github.com/mgalliou/blink-cmp-tmux) by `mgalliou`: [Tmux](https://github.com/tmux/tmux)
- [blink-cmp-zellij](https://github.com/dynamotn/blink-cmp-zellij) by `dynamotn`: [Zellij](https://github.com/zellij-org/zellij)
- [blink-cmp-vsnip](https://codeberg.org/FelipeLema/blink-cmp-vsnip) by `FelipeLema`: [vim-vsnip](https://github.com/hrsh7th/vim-vsnip)
- [blink-cmp-wezterm](https://github.com/junkblocker/blink-cmp-wezterm) by `junkblocker`: [WezTerm](https://wezterm.org) terminal
- [blink-cmp-words](https://github.com/archie-judd/blink-cmp-words) by `archie-judd`: Words and synonyms
- [blink-cmp-yanky](https://github.com/marcoSven/blink-cmp-yanky) by `marcoSven`: [yanky.nvim](https://github.com/gbprod/yanky.nvim)
- [blink-copilot](https://github.com/fang2hou/blink-copilot) by `fang2hou`: Github Copilot
- [blink-emoji.nvim](https://github.com/moyiz/blink-emoji.nvim) by `moyiz`: Emojis
- [blink-nerdfont.nvim](https://github.com/MahanRahmati/blink-nerdfont.nvim) by `MahanRahmati`: [Nerd Fonts](https://www.nerdfonts.com)
- [blink-ripgrep](https://github.com/mikavilpas/blink-ripgrep.nvim) by `mikavilpas`: Ripgrep
- [chezmoi-template.nvim](https://github.com/dpezto/chezmoi-template.nvim) by `dpezto`: [chezmoi](https://chezmoi.io) template data, functions and block snippets
- [cmp-pandoc-references](https://github.com/jmbuhr/cmp-pandoc-references) by `jmbuhr`: Bibliography, reference and cross-ref items
- [cmp-wezterm](https://github.com/delphinus/cmp-wezterm) by `delphinus`: [WezTerm](https://wezterm.org) terminal (also works with `nvim-cmp`)
- [css-vars.nvim](https://github.com/jdrupal-dev/css-vars.nvim) by `jdrupal-dev`: CSS variables
- [ecolog.nvim](https://github.com/ph1losof/ecolog.nvim) by `ph1losof`: Environment variables
- [gitmoji.nvim](https://github.com/Dynge/gitmoji.nvim) by `Dynge`: [gitmojis](https://gitmoji.dev)
- [lazydev](https://github.com/folke/lazydev.nvim) by `folke`: [LuaLS](https://luals.github.io)
- [minuet-ai.nvim](https://github.com/milanglacier/minuet-ai.nvim) by `milanglacier`: AI
- [vim-dadbod-completion](https://github.com/kristijanhusak/vim-dadbod-completion) by `kristijanhusak`: [vim-dadbod](https://github.com/tpope/vim-dadbod)
- [hex-cmp](https://github.com/dbernheisel/hex-cmp) by `dbernheisel`: [Hex.pm](https://hex.pm) package completion for Elixir `mix.exs` files.
