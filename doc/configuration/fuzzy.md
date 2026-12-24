# Fuzzy

Blink uses a SIMD fuzzy matcher called [frizbee](https://github.com/saghen/frizbee) which achieves ~6x the performance of fzf while ignoring typos. Check out the repo for more information!

## Rust vs Lua implementation

The native Rust fuzzy matcher is built or downloaded via your package manager's build hook (`require('blink.cmp').build():pwait()` or `require('blink.cmp').download():pwait()`, or `:BlinkCmp build` / `:BlinkCmp download`). If the native library is not available, blink.cmp can automatically fall back to a Lua implementation, emitting a warning. You may suppress this warning or enforce the Lua or Rust implementation.

- `prefer_rust_with_warning` (Default): If available, use the Rust implementation. Fallback to the Lua implementation when not available, emitting a warning message.
- `prefer_rust`: If available, use the Rust implementation. Fallback to the Lua implementation when not available.
- `rust`: Always use the Rust implementation. Error if not available.
- `lua`: Always use the Lua implementation

```lua
fuzzy = { implementation = "prefer_rust_with_warning" }
```

Prebuilt binaries are available for the following systems:
- Linux (glibc): x86_64 and aarch64
- Linux (musl): x86_64 and aarch64
- Linux (android / Termux): aarch64
- macOS: x86_64 and aarch64
- Windows: x86_64 and aarch64
- FreeBSD: x86_64 and aarch64
- OpenBSD: x86_64 and aarch64

### Advantages of Rust implementation

If possible, it's highly recommended to use the Rust implementation of the fuzzy matcher!

- Full unicode support
- Always finds the best match (resulting in better sorting)
- Performance on long lists (10k+ items)
- Typo resistance
- Proximity bonus
- Frecency

## Installation

### Build from source (recommended for `main`)

When tracking `main` or a development branch, build from source via `require('blink.cmp').build():pwait()` in your package manager's `build` hook (or run `:BlinkCmp build` / `:BlinkCmp build!`). See `:BlinkCmp build-log` to inspect build output.

### Prebuilt binaries

When on a release tag, you can download a prebuilt binary via `require('blink.cmp').download():pwait()` (or `:BlinkCmp download` / `:BlinkCmp download!`). To force a specific git tag pattern when not on a release tag, pass `match`:

```lua
require('blink.cmp').download({ force = true, match = 'v*' }):pwait()
```

Native libraries are managed by [blink.lib](https://github.com/saghen/blink.lib) and stored in `lib/` inside the plugin directory (rather than `target/release/` as in v1). See [the latest release](https://github.com/saghen/blink.cmp/releases/latest) for supported systems.

## Configuration

See the [fuzzy section of the reference configuration](./reference.md#fuzzy). For recipes, see [the recipes section](../recipes.md#fuzzy-sorting-filtering).

### Sorting

You can control how entries are sorted by choosing from several built-in sorting methods or by providing your own custom Lua function.

#### Built-in sorts

The following built-in sort strings are available:

- `exact`: Sorts by exact match, case-sensitive
- `score`: Sorts by the fuzzy matching score
- `sort_text`: Sorts by the `sortText` field
  - Generally, this field provides better sorting than `label` as the source/LSP may prioritize items relevant to the current context
  - If you're writing your own source, use this field to control sort order, instead of requiring users to add a sort function
- `label`: Sorts by the `label` field, deprioritizing entries with a leading `_`
- `kind`: Sorts by the numeric `kind` field
  - Check the order via `:lua vim.print(vim.lsp.protocol.CompletionItemKind)`

#### Sorting priority and tie-breaking

**The order in which you specify sorts in your configuration determines their priority.**

When sorting, each entry pair is compared using the first method in your list. If that comparison results in a tie, the next method is used, and so on. This allows you to build multi-level sorting logic.

```lua
fuzzy = {
  sorts = {
    'score',      -- Primary sort: by fuzzy matching score
    'sort_text',  -- Secondary sort: by sortText field if scores are equal
    'label',      -- Tertiary sort: by label if still tied
  }
}
```

In the example above:

- Entries are first sorted by score.
- If two entries have the same score, they are then sorted by sort_text.
- If still tied, they are sorted by label.

#### Custom sorting

You may also provide a custom Lua function to define your own sorting logic. The function should follow the Lua [table.sort](https://www.lua.org/manual/5.1/manual.html#pdf-table.sort) convention.

```lua
fuzzy = {
  sorts = {
    -- example custom sorting function, ensuring `_` entries are always last (untested, YMMV)
    function(a, b)
        local a_under = a.label:sub(1, 1) == "_"
        local b_under = b.label:sub(1, 1) == "_"
        if a_under ~= b_under then
            -- return true to sort `a` before `b`, and vice versa
            return not a_under
        end
        -- nothing returned, fallback to the next sort
    end,
    -- default sorts
    'score',
    'sort_text',
  }
}
```

In the example above:

- The custom function is the primary sort: it puts entries starting with _ last.
- If two entries are equal according to the custom function, they are then sorted by score.
- If still tied, they are sorted by sort_text.

::: warning
If you are using the Rust implementation but specify a custom Lua function for sorting, the sorting process will fall back to Lua instead of being handled by Rust. This can impact performance, particularly when working with large lists.
:::
