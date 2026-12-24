# UPGRADE

This document highlights breaking changes between major versions of `blink.cmp` and provides guidance to help you migrate your configuration safely.

For complete details and up-to-date usage, refer to the full documentation: https://cmp.saghen.dev/

## UPGRADING FROM 1.10.2 to 2.0.0

### Dependencies

- Require Neovim 0.13+
- Required dependency: `saghen/blink.lib`

### Build

- Build via your package manager: `'cargo build --release'` -> `require('blink.cmp').build():pwait()`
- Rust library path changed: `target/release/` -> `lib/`
- If you need to manage the rust binary manually, use `download()` (or `:BlinkCmp download` / `:BlinkCmp build`):

```lua
require('blink.cmp').download({ force = true, match = '*' }):pwait()
```

### Options

#### Sources -> in-process LSP servers

In v2, blink.cmp queries attached LSP clients directly, and built-in sources are now in-process LSP servers configured with Neovim's `vim.lsp` API and `blink.cmp`'s client-side `lsp` settings:

- Built-in servers: `blink_buffer`, `blink_path`, `blink_cmdline`, `blink_snippets`, `blink_luasnip`, `blink_mini_snippets`, `blink_vsnip`, and `blink_omnifunc` (opt-in via `vim.lsp.enable('blink_omnifunc')`)
- Server settings (`sources.providers.<name>.opts`) -> `vim.lsp.config('<name>', { settings = { ... } })`
- Client settings (`enabled`, `timeout_ms`, `min_keyword_length`, `max_items`, `score_offset`, `fallback_for`, `fallback_mode`, `autotrigger`, `convert`) -> `opts.lsp.<name>` or `require('blink.cmp').lsp.config('<name>', { ... })` / `require('blink.cmp').lsp.enable('<name>', ...)`
- `sources.providers.*.transform_items` -> `lsp.<name>.convert` (per-item function, return `nil` to drop)
- `sources.providers.*.fallbacks` -> `lsp.<name>.fallback_for` (inverted direction: set on the fallback server, e.g. `blink_buffer` defaults to `fallback_for = { '*', '!blink_snippets', '!blink_luasnip', '!blink_mini_snippets', '!blink_vsnip' }`)
- A compatibility layer for v1 `blink.cmp` and `nvim-cmp` sources is coming in `blink.compat`

#### Terminal (`term`)

- Removed `term` (terminal completion is not available yet in v2)

#### Fuzzy

- Removed `prebuilt_binaries`, `frecency.unsafe_no_lock`, `use_frecency`, and `use_unsafe_no_lock`
- `fuzzy.sorts` must be a static list (functions returning a list of sorts are no longer accepted)

#### Snippets

- `snippets.preset` now defaults to `'auto'`, automatically detecting loaded third-party engines (`luasnip`, `mini_snippets`, `vsnip`) and enabling the matching `blink_*` server (falling back to `blink_snippets` + `vim.snippet`)
- `blink_luasnip`: Now supports the `main` branch of LuaSnip (remove any version pinning in your package manager) and removed `prefer_doc_trig` (now enabled by default)
- `blink_vsnip`: Now built-in (no external plugin required)

#### Completion & menu draw

- `completion.menu.draw.components`: `source_name` and `source_id` replaced by `client_name` (and `ctx.client_id` / `ctx.client_name`)
- `BlinkCmpSource` highlight group renamed to `BlinkCmpClientName`
- `completion.menu.draw.treesitter`: Takes LSP client names or `'*'` instead of source IDs
- `completion.trigger.prefetch_on_insert` now defaults to `false`
- `completion.trigger.show_on_blocked_trigger_characters` and `show_on_x_blocked_trigger_characters` only accept `string[]` (not functions)
- Item extension fields (`item.kind_icon`, `item.kind_name`, `item.kind_hl`, `item.score_offset`) moved under `item.blink.*`

#### Keymap

- Keymaps are now buffer-local for all modes
- `default`, `super-tab`, and `enter` presets now bind `<C-e>` to `cancel` instead of `hide`
- `select_prev` / `select_next` `jump_by` dropped `source_id`, `source_name`, and `score_offset`

### API

- `cmp.show({ providers = ... })` -> `cmp.show({ lsp = { 'blink_snippets' } })`
- `ctx.mode` / `blink.cmp.Mode` removed (cmdline uses a mirror buffer `blink://cmdline` with filetype `blink-cmdline`)
- `cmp.*` are now synchronous

```lua
function(cmp)
  if cmp.scroll_documentation_up() then
    -- The documentation has scrolled up
  end
end
```
