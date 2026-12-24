# Reference

::: warning
Do not copy the default configuration! Only include options you want to change in your configuration
:::

```lua
-- Enables keymaps, completions and signature help when true (doesn't apply to cmdline)
--
-- If the function returns 'force', the default conditions for disabling the plugin will be ignored
-- Default conditions: (vim.bo.buftype ~= 'prompt' and vim.b.completion ~= false)
-- Note that the default conditions are ignored when `vim.b.completion` is explicitly set to `true`
--
-- Exceptions: vim.bo.filetype == 'dap-repl' or vim.startswith(vim.bo.filetype, 'dapui_')
enabled = true,

-- See the "keymap" page for more information
keymap = { preset = 'default' },
```

## Snippets

```lua
snippets = {
  -- Engine used to expand LSP snippets. 'auto' prefers any loaded third-party engine over vim.snippet ('default')
  preset = 'auto', -- 'auto' | 'default' | 'luasnip' | 'mini_snippets' | 'vsnip'
  -- Offset to the score of all snippet items
  score_offset = -3,
  -- Functions used to detect whether each third-party snippet engine is loaded
  is_loaded = {
    luasnip = function() return package.loaded.luasnip ~= nil end,
    mini_snippets = function() return _G.MiniSnippets ~= nil end,
    vsnip = function() return vim.g.loaded_vsnip == 1 end,
  },
  -- Function to use when expanding LSP provided snippets
  expand = function(snippet) vim.snippet.expand(snippet) end,
  -- Function to use when checking if a snippet is active
  active = function(filter) return vim.snippet.active(filter) end,
  -- Function to use when jumping between tab stops in a snippet, where direction can be negative or positive
  jump = function(direction) vim.snippet.jump(direction) end,
}
```

## Completion

### Completion Keyword

```lua
completion.keyword = {
  -- 'prefix' will fuzzy match on the text before the cursor
  -- 'full' will fuzzy match on the text before _and_ after the cursor
  -- example: 'foo_|_bar' will match 'foo_' for 'prefix' and 'foo__bar' for 'full'
  range = 'prefix',
}
```

### Completion Trigger

```lua
completion.trigger = {
  -- When true, will prefetch the completion items when entering insert mode
  -- WARN: buggy, not recommended unless you'd like to help develop prefetching
  prefetch_on_insert = false,

  -- When false, will not show the completion window automatically when in a snippet
  show_in_snippet = true,

  -- When true, will show completion window after backspacing
  show_on_backspace = false,

  -- When true, will show completion window after backspacing into a keyword
  show_on_backspace_in_keyword = false,

  -- When true, will show the completion window after accepting a completion and then backspacing into a keyword
  show_on_backspace_after_accept = true,

  -- When true, will show the completion window after entering insert mode and backspacing into keyword
  show_on_backspace_after_insert_enter = true,

  -- When true, will show the completion window after typing any of alphanumerics, `-` or `_`
  show_on_keyword = true,

  -- When true, will show the completion window after typing a trigger character
  show_on_trigger_character = true,

  -- When true, will show the completion window after entering insert mode
  show_on_insert = false,

  -- LSPs can indicate when to show the completion window via trigger characters
  -- however, some LSPs (e.g. tsserver) return characters that would essentially
  -- always show the window. We block these by default.
  show_on_blocked_trigger_characters = { ' ', '\n', '\t' },

  -- When both this and show_on_trigger_character are true, will show the completion window
  -- when the cursor comes after a trigger character after accepting an item
  show_on_accept_on_trigger_character = true,

  -- When both this and show_on_trigger_character are true, will show the completion window
  -- when the cursor comes after a trigger character when entering insert mode
  show_on_insert_on_trigger_character = true,

  -- List of trigger characters (on top of `show_on_blocked_trigger_characters`) that won't trigger
  -- the completion window when the cursor comes after a trigger character when
  -- entering insert mode/accepting an item
  show_on_x_blocked_trigger_characters = { "'", '"', '(', '{', '[' },
}
```

### Completion List

```lua
completion.list = {
  -- Maximum number of items to display
  max_items = 200,

  selection = {
    -- When `true`, will automatically select the first item in the completion list
    preselect = true,
    -- preselect = function(ctx) return vim.bo.filetype ~= 'markdown' end,

    -- When `true`, inserts the completion item automatically when selecting it
    -- You may want to bind a key to the `cancel` command (default <C-e>) when using this option,
    -- which will both undo the selection and hide the completion menu
    auto_insert = true,
    -- auto_insert = function(ctx) return vim.bo.filetype ~= 'markdown' end
  },

  cycle = {
    -- When `true`, calling `select_next` at the _bottom_ of the completion list
    -- will select the _first_ completion item.
    from_bottom = true,
    -- When `true`, calling `select_prev` at the _top_ of the completion list
    -- will select the _last_ completion item.
    from_top = true,
  },
},
```

### Completion Accept

```lua
completion.accept = {
  -- Write completions to the `.` register
  dot_repeat = true,
  -- Create an undo point when accepting a completion item
  create_undo_point = true,
  -- How long to wait for the LSP to resolve the item with additional information before continuing as-is
  resolve_timeout_ms = 100,
  -- Experimental auto-brackets support
  auto_brackets = {
    -- Whether to auto-insert brackets for functions
    enabled = true,
    -- Default brackets to use for unknown languages
    default_brackets = { '(', ')' },
    -- Override brackets per filetype
    override_brackets_for_filetypes = {},
    -- Overrides the default blocked filetypes
    force_allow_filetypes = {},
    blocked_filetypes = {},
    -- Synchronously use the kind of the item to determine if brackets should be added
    kind_resolution = {
      enabled = true,
      blocked_filetypes = {},
    },
    -- Asynchronously use semantic token to determine if brackets should be added
    semantic_token_resolution = {
      enabled = true,
      blocked_filetypes = {},
      -- How long to wait for semantic tokens to return before assuming no brackets should be added
      timeout_ms = 1000,
    },
  },
},
```

### Completion Menu

```lua
completion.menu = {
  enabled = true,
  min_width = 15,
  max_height = 10,
  border = nil, -- Defaults to `vim.o.winborder` on nvim 0.11+
  winblend = 0,
  winhighlight = 'Normal:BlinkCmpMenu,FloatBorder:BlinkCmpMenuBorder,CursorLine:BlinkCmpMenuSelection,Search:None,CurSearch:None',
  -- Keep the cursor X lines away from the top/bottom of the window
  scrolloff = 2,
  -- Note that the gutter will be disabled when border ~= 'none'
  scrollbar = true,
  -- Which directions to show the window,
  -- falling back to the next direction when there's not enough space
  direction_priority = { 's', 'n' },
  -- Can accept a function if you need more control
  -- direction_priority = function()
  --   if condition then return { 'n', 's' } end
  --   return { 's', 'n' }
  -- end,

  -- Whether to automatically show the window when new completion items are available
  auto_show = true,
  -- Delay before showing the completion menu
  auto_show_delay_ms = 0,

  -- Screen coordinates of the command line
  cmdline_position = function()
    if vim.g.ui_cmdline_pos ~= nil then
      local pos = vim.g.ui_cmdline_pos -- (1, 0)-indexed
      return { pos[1] - 1, pos[2] }
    end
    local height = (vim.o.cmdheight == 0) and 1 or vim.o.cmdheight
    return { vim.o.lines - height, 0 }
  end,
}
```

### Completion Menu Draw

```lua
-- Controls how the completion items are rendered on the popup window
completion.menu.draw = {
  -- Aligns the keyword you've typed to a component in the menu
  align_to = 'label', -- or 'none' to disable, or 'cursor' to align to the cursor
  -- Left and right padding, optionally { left, right } for different padding on each side
  padding = 1,
  -- Gap between columns
  gap = 1,
  -- Priority of the cursorline highlight, setting this to 0 will render it below other highlights
  cursorline_priority = 10000,
  -- Appends an indicator to snippets label
  snippet_indicator = '~',
  -- Use treesitter to highlight the label text of completions from these clients (names, or `'*'` for all)
  treesitter = {},
  -- treesitter = { '*' }

  -- Components to render, grouped by column (each column may also set `gap` and `overlap_components`)
  columns = { { 'kind_icon' }, { 'label', 'label_description', gap = 1 } },

  -- Definitions for possible components to render. Each defines:
  --   ellipsis: whether to add an ellipsis when truncating the text
  --   width: control the min, max and fill behavior of the component
  --   text function: will be called for each item
  --   highlight function: will be called only when the line appears on screen
  components = {
    kind_icon = {
      ellipsis = false,
      text = function(ctx) return ctx.kind_icon .. ctx.icon_gap end,
      -- Set the highlight priority to 20000 to beat the cursorline's default priority of 10000
      highlight = function(ctx) return { { group = ctx.kind_hl, priority = 20000 } } end,
    },

    kind = {
      ellipsis = false,
      width = { fill = true },
      text = function(ctx) return ctx.kind end,
      highlight = function(ctx) return ctx.kind_hl end,
    },

    label = {
      width = { fill = true, max = 60 },
      text = function(ctx) return ctx.label .. ctx.label_detail end,
      highlight = function(ctx)
        -- label and label details
        local highlights = {
          { 0, #ctx.label, group = ctx.deprecated and 'BlinkCmpLabelDeprecated' or 'BlinkCmpLabel' },
        }
        if ctx.label_detail then
          table.insert(highlights, { #ctx.label, #ctx.label + #ctx.label_detail, group = 'BlinkCmpLabelDetail' })
        end

        -- characters matched on the label by the fuzzy matcher
        for _, idx in ipairs(ctx.label_matched_indices) do
          table.insert(highlights, { idx, idx + 1, group = 'BlinkCmpLabelMatch' })
        end

        return highlights
      end,
    },

    label_description = {
      width = { max = 30 },
      text = function(ctx) return ctx.label_description end,
      highlight = 'BlinkCmpLabelDescription',
    },

    client_name = {
      width = { max = 30 },
      text = function(ctx) return ctx.client_name or '' end,
      highlight = 'BlinkCmpClientName',
    },
  },
},
```

### Completion Documentation

```lua
completion.documentation = {
  enabled = true,
  -- Controls whether the documentation window will automatically show when selecting a completion item
  auto_show = false,
  -- Delay before showing the documentation window
  auto_show_delay_ms = 500,
  -- Delay before updating the documentation window when selecting a new item,
  -- while an existing item is still visible
  update_delay_ms = 50,
  -- Whether to use treesitter highlighting, disable if you run into performance issues
  treesitter_highlighting = true,
  -- Draws the item in the documentation window, by default using an internal treesitter based implementation
  draw = function(opts) opts.default_implementation() end,
  window = {
    min_width = 10,
    max_width = 80,
    max_height = 20,
    desired_min_width = 50,
    desired_min_height = 10,
    border = nil, -- Defaults to `vim.o.winborder`
    winblend = 0,
    winhighlight = 'Normal:BlinkCmpDoc,FloatBorder:BlinkCmpDocBorder,EndOfBuffer:BlinkCmpDoc',
    -- Note that the gutter will be disabled when border ~= 'none'
    scrollbar = true,
    -- Which directions to show the documentation window,
    -- for each of the possible menu window directions,
    -- falling back to the next direction when there's not enough space
    direction_priority = {
      menu_north = { 'e', 'w', 'n', 's' },
      menu_south = { 'e', 'w', 's', 'n' },
    },
  },
}
```

### Completion Ghost Text

```lua
-- Displays a preview of the selected item on the current line
completion.ghost_text = {
  enabled = false,
  -- Show the ghost text when an item has been selected
  show_with_selection = true,
  -- Show the ghost text when no item has been selected, defaulting to the first item
  show_without_selection = false,
  -- Show the ghost text when the menu is open
  show_with_menu = true,
  -- Show the ghost text when the menu is closed
  show_without_menu = true,
  -- Only show the first line of ghost text for multi-line suggestions
  show_first_line_only = false,
},
```

## Signature

```lua
-- Experimental signature help support
signature = {
  enabled = false,
  trigger = {
    -- Show the signature help automatically
    enabled = true,
    -- Show the signature help window after typing any of alphanumerics, `-` or `_`
    show_on_keyword = false,
    blocked_trigger_characters = {},
    blocked_retrigger_characters = {},
    -- Show the signature help window after typing a trigger character
    show_on_trigger_character = true,
    -- Show the signature help window when entering insert mode
    show_on_insert = false,
    -- Show the signature help window when the cursor comes after a trigger character when entering insert mode
    show_on_insert_on_trigger_character = true,
    -- Show the signature help window after accepting a completion item
    show_on_accept = false,
    -- Show the signature help window when the cursor comes after a trigger character after accepting a completion item
    show_on_accept_on_trigger_character = true,
  },
  window = {
    min_width = 1,
    max_width = 100,
    max_height = 10,
    border = nil, -- Defaults to `vim.o.winborder`
    winblend = 0,
    winhighlight = 'Normal:BlinkCmpSignatureHelp,FloatBorder:BlinkCmpSignatureHelpBorder',
    scrollbar = true, -- Note that the gutter will be disabled when border ~= 'none'
    -- Which directions to show the window,
    -- falling back to the next direction when there's not enough space,
    -- or another window is in the way
    direction_priority = { 'n', 's' },
    -- Can accept a function if you need more control
    -- direction_priority = function()
    --   if condition then return { 'n', 's' } end
    --   return { 's', 'n' }
    -- end,

    -- Disable if you run into performance issues
    treesitter_highlighting = true,
    show_documentation = false,
  },
}
```

## Fuzzy

```lua
fuzzy = {
  -- Controls which implementation to use for the fuzzy matcher.
  --
  -- 'prefer_rust_with_warning' (Recommended) If available, use the Rust implementation. Fallback to the Lua implementation when not available, emitting a warning message.
  -- 'prefer_rust' If available, use the Rust implementation. Fallback to the Lua implementation when not available.
  -- 'rust' Always use the Rust implementation. Error if not available.
  -- 'lua' Always use the Lua implementation
  implementation = 'prefer_rust_with_warning',

  -- Allows for a number of typos relative to the length of the query
  -- Set this to 0 to match the behavior of fzf
  -- Note, this does not apply when using the Lua implementation.
  max_typos = function(keyword) return math.floor(#keyword / 4) end,

  -- Frecency tracks the most recently/frequently used items and boosts the score of the item
  -- Note, this does not apply when using the Lua implementation.
  frecency = {
    -- Whether to enable the frecency feature
    enabled = true,
    -- Location of the frecency database
    path = vim.fn.stdpath('state') .. '/blink/cmp/frecency.dat',
  },

  -- Proximity bonus boosts the score of items matching nearby words
  -- Note, this does not apply when using the Lua implementation.
  use_proximity = true,

  -- Controls which sorts to use and in which order, falling back to the next sort if the first one returns nil
  -- You may pass a function instead of a string to customize the sorting
  sorts = {
    -- (optionally) always prioritize exact matches
    -- 'exact',

    -- pass a function for custom behavior
    -- function(item_a, item_b)
    --   return item_a.score > item_b.score
    -- end,

    'score',
    'sort_text',
  },
}
```

## LSP

Client-side policy per LSP server (or `'*'`), forwarded to `require('blink.cmp').lsp.config` and `require('blink.cmp').lsp.enable`.

```lua
lsp = {
  ['*'] = {
    -- Whether blink queries the server (boolean | fun(ctx: blink.cmp.Context): boolean)
    enabled = true,
    -- When false, this server's triggerCharacters never open the menu
    autotrigger = true,
    -- How long to wait for this server before showing the menu (`0` = never wait / async)
    timeout_ms = 2000,
    -- Minimum keyword length before querying, ignored on trigger characters and manual triggers
    -- May also be `fun(ctx: blink.cmp.Context): integer`
    min_keyword_length = 0,
    -- Maximum number of items shown from this server after fuzzy matching
    -- May also be `fun(ctx: blink.cmp.Context): integer`
    max_items = nil,
    -- Added to the fuzzy score of every item
    -- May also be `fun(ctx: blink.cmp.Context): integer`
    score_offset = 0,
    -- Server names (`'*'`, `'!name'`) this server falls back for
    fallback_for = nil,
    -- 'response': show when fallback_for servers returned 0 items
    -- 'match': show when fallback_for servers have 0 items left after fuzzy matching
    fallback_mode = 'response',
    -- Per-item transform function. Return nil to drop the item. `'*'` runs first, then the named server.
    convert = nil,
  },

  -- Built-in policy defaults (applied at lowest precedence):
  blink_buffer = {
    score_offset = -3,
    fallback_for = {
      '*',
      '!blink_snippets',
      '!blink_luasnip',
      '!blink_mini_snippets',
      '!blink_vsnip',
    },
  },
  blink_path = { score_offset = 3 },
  blink_snippets = { score_offset = -1 }, -- on top of `snippets.score_offset`
  blink_luasnip = { score_offset = -1 },
  blink_mini_snippets = { score_offset = -1 },
  blink_vsnip = { score_offset = -1 },
  emmet_ls = { score_offset = -6 },
  ['emmet-language-server'] = { score_offset = -6 },
}
```

### Built-in In-Process Server Settings

Configure server-side settings via Neovim's `vim.lsp.config(name, { settings = { ... } })`:

```lua
vim.lsp.config('blink_path', {
  settings = {
    trailing_slash = true,
    label_trailing_slash = true,
    get_cwd = function(bufnr)
      if vim.b[bufnr].blink_cmp_mirror ~= nil then return vim.fn.getcwd() end
      return vim.fn.expand(('#%d:p:h'):format(bufnr))
    end,
    show_hidden_files_by_default = false,
    -- Treat `/path` as starting from the current working directory (cwd) instead of the root of your filesystem
    ignore_root_slash = false,
    -- Maximum number of files/directories to return
    max_entries = 10000,
  },
})

vim.lsp.config('blink_snippets', {
  settings = {
    friendly_snippets = true,
    search_paths = { vim.fn.stdpath('config') .. '/snippets' },
    global_snippets = { 'all' },
    extended_filetypes = {},
    filter_snippets = nil, -- fun(filetype: string, file: string): boolean
    get_filetype = function(bufnr) return vim.bo[bufnr].filetype end,
    -- Set to '+' to use the system clipboard, or '"' to use the unnamed register
    clipboard_register = nil,
    -- Whether to put the snippet description in `labelDetails.description`
    use_label_description = false,
  },
})

vim.lsp.config('blink_luasnip', {
  settings = {
    -- Whether to use show_condition for filtering snippets
    use_show_condition = true,
    -- Whether to show autosnippets in the completion list
    show_autosnippets = true,
    -- Whether to put the snippet description in the label description
    use_label_description = false,
  },
})

vim.lsp.config('blink_mini_snippets', {
  settings = {
    -- Whether to use a cache for completion items
    use_items_cache = true,
    -- Whether to put the snippet description in the label description
    use_label_description = false,
  },
})

vim.lsp.config('blink_buffer', {
  settings = {
    -- Default to all visible non-`nofile` buffers, or the current buffer during cmdline searches
    get_bufnrs = function(bufnr)
      if vim.b[bufnr].blink_cmp_mirror ~= nil then return { vim.api.nvim_get_current_buf() } end
      return vim
        .iter(vim.api.nvim_list_wins())
        :map(function(win) return vim.api.nvim_win_get_buf(win) end)
        :filter(function(buf) return vim.bo[buf].buftype ~= 'nofile' end)
        :totable()
    end,
    -- Maximum total number of characters (in an individual buffer) for which buffer completion runs synchronously. Above this, asynchronous processing is used.
    max_sync_buffer_size = 20000,
    -- Maximum total number of characters (in an individual buffer) for which buffer completion runs asynchronously. Above this, the buffer will be skipped.
    max_async_buffer_size = 200000,
    -- Maximum text size across all buffers (default: 500KB)
    max_total_buffer_size = 500000,
    -- Order in which buffers are retained for completion, up to the max total size limit
    retention_order = { 'focused', 'visible', 'recency', 'largest' },
    -- Cache words for each buffer (invalidated and refreshed when the buffer is modified)
    use_cache = true,
  },
})

-- `blink_vsnip`, `blink_cmdline`, and `blink_omnifunc` have no settings.
-- `blink_omnifunc` is opt-in: `vim.lsp.enable('blink_omnifunc')`
```

## Appearance

```lua
appearance = {
  highlight_ns = vim.api.nvim_create_namespace('blink_cmp'),
  -- Sets the fallback highlight groups to nvim-cmp's highlight groups
  -- Useful for when your theme doesn't support blink.cmp
  -- Will be removed in a future release
  use_nvim_cmp_as_default = false,
  -- Set to 'mono' for 'Nerd Font Mono' or 'normal' for 'Nerd Font'
  -- Adjusts spacing to ensure icons are aligned
  nerd_font_variant = 'mono',
  kind_icons = {
    Text = '󰉿',
    Method = '󰊕',
    Function = '󰊕',
    Constructor = '󰒓',

    Field = '󰜢',
    Variable = '󰆦',
    Property = '󰖷',

    Class = '󱡠',
    Interface = '󱡠',
    Struct = '󱡠',
    Module = '󰅩',

    Unit = '󰪚',
    Value = '󰦨',
    Enum = '󰦨',
    EnumMember = '󰦨',

    Keyword = '󰻾',
    Constant = '󰏿',

    Snippet = '󱄽',
    Color = '󰏘',
    File = '󰈔',
    Reference = '󰬲',
    Folder = '󰉋',
    Event = '󱐋',
    Operator = '󰪚',
    TypeParameter = '󰬛',
  },
}
```

## Mode specific

You may set configurations under `cmdline` which override the default configuration specifically for command-line mode (applied with `{ mode = 'cmdline' }` and `{ filetype = 'blink-cmdline' }` for `lsp`).

### Cmdline

```lua
cmdline = {
  enabled = true,
  -- use 'inherit' to inherit mappings from top level `keymap` config
  keymap = { preset = 'cmdline' },

  -- Client-side LSP policy scoped to the cmdline mirror buffer (`filetype = 'blink-cmdline'`)
  -- By default, all servers are disabled on `blink-cmdline` except:
  -- - `blink_buffer` when `getcmdtype()` is `/` or `?`
  -- - `blink_cmdline` when `getcmdtype()` is `:` or `@`
  lsp = {},

  completion = {
    trigger = {
      show_on_blocked_trigger_characters = {},
      show_on_x_blocked_trigger_characters = {},
    },
    list = {
      selection = {
        -- When `true`, will automatically select the first item in the completion list
        preselect = true,
        -- When `true`, inserts the completion item automatically when selecting it
        auto_insert = true,
      },
    },
    -- Whether to automatically show the window when new completion items are available
    menu = { auto_show = false },
    -- Displays a preview of the selected item on the current line
    ghost_text = { enabled = true },
  },
}
```
