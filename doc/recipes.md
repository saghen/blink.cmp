# Recipes

Feel free to open a PR with any of your own recipes!

[[toc]]

## General

### Disable per filetype/buffer

You may change the `enabled` function to return `false` for any case you'd like to disable completion.

```lua
enabled = function() return not vim.tbl_contains({ "lua", "markdown" }, vim.bo.filetype) end,
```

or set `vim.b.completion = false` on the buffer

```lua
-- via an autocmd
vim.api.nvim_create_autocmd('BufEnter', {
  pattern = '*.lua',
  callback = function()
    vim.b.completion = false
  end,
})

-- or via ftplugin/some-filetype.lua
vim.b.completion = false
```

### Disable completion in *only* shell command mode

When inside of git bash or WSL on windows, you may experience a hang with shell commands. The following disables cmdline completions only when running shell commands (e.g. `[':!' , ':%!']`), but still allows completion in other command modes (e.g. `[':' , ':help', '/' , '?']`).

```lua
cmdline = {
  lsp = {
    blink_cmdline = {
      -- ignores cmdline completions when executing shell commands
      enabled = function()
        return vim.fn.getcmdtype() ~= ':' or not vim.fn.getcmdline():match("^[%%0-9,'<>%-]*!")
      end,
    },
  },
}
```

### Disable or delay auto-showing completion menu

You may disable the auto-show behavior of the menu, or delay it by a given number of milliseconds, via the `completion.menu.auto_show` and `completion.menu.auto_show_delay_ms` options.

```lua
completion = {
  menu = {
    -- Disable automatically showing the menu while typing, instead press `<C-space>` (by default) to show it manually
    auto_show = false,
    -- or per filetype
    auto_show = function(ctx, items) return vim.bo.filetype == 'markdown' end,

    -- Delay before showing the completion menu while typing
    auto_show_delay_ms = 500,
  }
}
```

### Emacs behavior

Full discussion: https://github.com/Saghen/blink.cmp/issues/1367

```lua
local has_words_before = function()
  local col = vim.api.nvim_win_get_cursor(0)[2]
  if col == 0 then
    return false
  end
  local line = vim.api.nvim_get_current_line()
  return line:sub(col, col):match("%s") == nil
end

-- in your blink configuration
keymap = {
  preset = 'none',

  -- If completion hasn't been triggered yet, insert the first suggestion, otherwise cycle to the next suggestion.
  ['<Tab>'] = {
    function(cmp)
      if has_words_before() then
        return cmp.insert_next()
      end
    end,
    'fallback',
  },
  -- Navigate to the previous suggestion or cancel completion if currently on the first one.
  ['<S-Tab>'] = { 'insert_prev' },
},
completion = {
  menu = { enabled = false },
  list = { selection = { preselect = false }, cycle = { from_top = false } },
}
```

### Border

You may use Neovim's `vim.o.winborder` option to set the default border for all floating windows, or override it per window as shown below.

```lua
completion = {
  menu = { border = 'single' },
  documentation = { window = { border = 'single' } },
},
signature = { window = { border = 'single' } },
```

### Select Nth item from the list

Based on [#382](https://github.com/Saghen/blink.cmp/issues/382)

```lua
keymap = {
  preset = 'default',
  ['<A-1>'] = { function(cmp) cmp.accept({ index = 1 }) end },
  ['<A-2>'] = { function(cmp) cmp.accept({ index = 2 }) end },
  ['<A-3>'] = { function(cmp) cmp.accept({ index = 3 }) end },
  ['<A-4>'] = { function(cmp) cmp.accept({ index = 4 }) end },
  ['<A-5>'] = { function(cmp) cmp.accept({ index = 5 }) end },
  ['<A-6>'] = { function(cmp) cmp.accept({ index = 6 }) end },
  ['<A-7>'] = { function(cmp) cmp.accept({ index = 7 }) end },
  ['<A-8>'] = { function(cmp) cmp.accept({ index = 8 }) end },
  ['<A-9>'] = { function(cmp) cmp.accept({ index = 9 }) end },
  ['<A-0>'] = { function(cmp) cmp.accept({ index = 10 }) end },
},
completion = {
  menu = {
    draw = {
      columns = { { 'item_idx' }, { 'kind_icon' }, { 'label', 'label_description', gap = 1 } },
      components = {
        item_idx = {
          text = function(ctx) return ctx.idx == 10 and '0' or ctx.idx >= 10 and ' ' or tostring(ctx.idx) end,
          highlight = 'BlinkCmpItemIdx' -- optional, only if you want to change its color
        }
      }
    }
  }
}
```

### Accept a completion without visual feedback

Full discussion: https://github.com/saghen/blink.cmp/discussions/2304

You can accept a completion item without visual feedback (when the menu or ghost
text is not visible) by using the `force` option.

**Option 1: Select the first item if nothing is selected, then accept it**

```lua
['<C-y>'] = {
  function(cmp)
    return cmp.select_and_accept({ force = true })
  end,
  'fallback',
}
```

**Option 2: Accept the first item in the list**

```lua
['<C-y>'] = {
  function(cmp)
    return cmp.accept({ index = 1, force = true })
  end,
  'fallback',
}
```

**Option 3: If there is only one completion candidate, select and accept it without showing the completion menu. Otherwise, open the completion menu and select the first candidate**

```lua
['<C-y>'] = {
  function(cmp)
    return cmp.show_and_insert_or_accept_single({ force = true })
  end,
  'fallback',
}
```

Note that if you already pre-select the first item in the list (see
[`completion.list`](./configuration/completion.md#list)), the `index` option is not needed.

### Hide Copilot on suggestion

```lua
vim.api.nvim_create_autocmd('User', {
  pattern = 'BlinkCmpMenuOpen',
  callback = function()
    require("copilot.suggestion").dismiss()
    vim.b.copilot_suggestion_hidden = true
  end,
})

vim.api.nvim_create_autocmd('User', {
  pattern = 'BlinkCmpMenuClose',
  callback = function()
    vim.b.copilot_suggestion_hidden = false
  end,
})
```

### Avoid menu overlap with multi-line ghost text

See [nvim-cmp#1955](https://github.com/hrsh7th/nvim-cmp/pull/1955#issue-2341857764) for an example of what this looks like.

When ghost text is enabled (`completion.ghost_text.enabled = true`), you may want the menu to change direction when it would overlap multi-line ghost text. You can provide a custom `completion.menu.direction_priority` function to achieve this:

```lua
completion = {
  menu = {
    direction_priority = function()
      local ctx = require('blink.cmp').get_context()
      local item = require('blink.cmp').get_selected_item()
      if ctx == nil or item == nil then return { 's', 'n' } end

      local item_text = item.textEdit ~= nil and item.textEdit.newText or item.insertText or item.label
      local is_multi_line = item_text:find('\n') ~= nil

      -- after showing the menu upwards, we want to maintain that direction
      -- until we re-open the menu, so store the context id in a global variable
      if is_multi_line or vim.g.blink_cmp_upwards_ctx_id == ctx.id then
        vim.g.blink_cmp_upwards_ctx_id = ctx.id
        return { 'n', 's' }
      end
      return { 's', 'n' }
    end,
  },
},
```

If you prefer not to display multi-line ghost text at all, you can set `completion.ghost_text.show_first_line_only = true` to show only the first line.

### Show on newline, tab and space

::: warning
Not working as expected, see [#836](https://github.com/Saghen/blink.cmp/issues/836)
:::

By default, blink.cmp blocks newline, tab, and space trigger characters even when an LSP server advertises them. To allow them:

```lua
completion = {
  trigger = {
    show_on_blocked_trigger_characters = {},
  },
}
```

## Fuzzy (sorting/filtering)

[See the full docs](./configuration/fuzzy.md)

### Always prioritize exact matches

By default, the fuzzy matcher will give a bonus score of 4 to exact matches. If you want to ensure that exact matches are always prioritized, you may set:

```lua
fuzzy = {
  sorts = {
    'exact',
    -- defaults
    'score',
    'sort_text',
  },
}
```

### Deprioritize specific LSP

You may use a custom sort function to deprioritize LSPs such as Emmet Language Server (`emmet_ls`)

```lua
fuzzy = {
  sorts = {
    function(a, b)
      if (a.client_name == nil or b.client_name == nil) or (a.client_name == b.client_name) then
        return
      end
      return b.client_name == 'emmet_ls'
    end,
    -- default sorts
    'score',
    'sort_text',
}
```

### Exclude keywords/constants from autocomplete

Removes language keywords/constants (if, else, while, etc.) provided by language servers from completion results. Useful if you prefer to use builtin or custom snippets for such constructs.

```lua
lsp = {
  ['*'] = {
    convert = function(item)
      if item.kind == require('blink.cmp.types').CompletionItemKind.Keyword then return nil end
      return item
    end,
  },
}
```

## LSP

[See the full docs](./configuration/lsp.md)

### Buffer completion from all open buffers

The default behavior is to only show completions from **visible** "normal" buffers (e.g. it wouldn't include neo-tree). This will instead show completions from all buffers, even if they're not visible on screen. Note that the performance impact of this has not been tested.

```lua
vim.lsp.config('blink_buffer', {
  settings = {
    -- get all buffers, even ones like neo-tree
    get_bufnrs = vim.api.nvim_list_bufs,
    -- or (recommended) filter to only "normal" buffers
    get_bufnrs = function()
      return vim.tbl_filter(function(bufnr)
        return vim.bo[bufnr].buftype == ''
      end, vim.api.nvim_list_bufs())
    end,
  },
})
```

### Dynamically enabling servers by treesitter node/filetype

```lua
-- Disable all non-buffer servers inside comments
lsp = {
  ['*'] = {
    enabled = function()
      local success, node = pcall(vim.treesitter.get_node)
      if success and node and vim.tbl_contains({ 'comment', 'line_comment', 'block_comment' }, node:type()) then
        return false
      end
      return true
    end,
  },
  blink_buffer = { enabled = true },
}

-- Or disable a server for a specific filetype
require('blink.cmp').lsp.enable('blink_snippets', false, { filetype = 'lua' })
```

### Hide snippets after trigger character

Trigger characters are defined by attached LSP servers. For example, for Lua, the trigger characters are `.`, `"`, `'`.

```lua
lsp = {
  blink_snippets = {
    enabled = function(ctx)
      return ctx.trigger.initial_kind ~= 'trigger_character'
    end,
  },
}
```

### Set server kind icon and name

```lua
lsp = {
  copilot = {
    convert = function(item)
      item.blink = item.blink or {}
      item.blink.kind_icon = ''
      item.blink.kind_name = 'Copilot'
      return item
    end,
  },
}
```

### Disable all snippets

See the [relevant section in the snippets documentation](./configuration/snippets.md#disable-all-snippets)

### Set minimum keyword length by filetype

```lua
require('blink.cmp').lsp.config('*', { min_keyword_length = 2 }, { filetype = 'markdown' })
```

### Path completion from `cwd` instead of current buffer's directory

It's common to run code from the root of your repository, in which case relative paths will start from that directory. In that case, you may want path completions to be relative to your current working directory rather than the default, which is the current buffer's parent directory.

```lua
vim.lsp.config('blink_path', {
  settings = {
    get_cwd = function(_)
      return vim.fn.getcwd()
    end,
  },
})
```

This also makes it easy to `:cwd` to the desired base directory for path completion.

## Completion menu drawing

[See the full docs](./configuration/completion.md#menu-draw)

### Disable nerd fonts

Uses text labels for the `kind` of the completion item, at the end of the line, instead of icons which require a nerd font.

```lua
completion = {
  menu = {
    draw = {
      columns = { { 'label', 'label_description', gap = 1 }, { 'kind' } }
    }
  }
}
```

### Kind icon background

You'll need to configure your highlights (`BlinkCmpKind` or `BlinkCmpKind<kind>`) to your desired background and foreground colors.

```lua
completion = {
  menu = {
    draw = {
      padding = { 0, 1 }, -- padding only on right side
      components = {
        kind_icon = {
          text = function(ctx) return ' ' .. ctx.kind_icon .. ctx.icon_gap .. ' ' end
        }
      }
    }
  }
}
```

### Icons

<details><summary><code>mini.icons</code></summary>

[Original discussion](https://github.com/Saghen/blink.cmp/discussions/458)

```lua
completion = {
  menu = {
    draw = {
      components = {
        kind_icon = {
          text = function(ctx)
            local kind_icon, _, _ = require('mini.icons').get('lsp', ctx.kind)
            return kind_icon
          end,
          -- (optional) use highlights from mini.icons
          highlight = function(ctx)
            local _, hl, _ = require('mini.icons').get('lsp', ctx.kind)
            return hl
          end,
        },
        kind = {
          -- (optional) use highlights from mini.icons
          highlight = function(ctx)
            local _, hl, _ = require('mini.icons').get('lsp', ctx.kind)
            return hl
          end,
        }
      }
    }
  }
}
```

</details>

<details><summary><code>mini.icons</code> with file types</summary>

[Original discussion](https://github.com/saghen/blink.cmp/issues/2366)

```lua
local function get_mini_icon(ctx)
  if ctx.client_name == "blink_path" then
    local is_unknown_type = vim.tbl_contains(
        { "link", "socket", "fifo", "char", "block", "unknown" },
        ctx.item.data.type
    )
    local mini_icon, mini_hl, _ = require("mini.icons").get(
        is_unknown_type and "os" or ctx.item.data.type,
        is_unknown_type and "" or ctx.label
    )
    if mini_icon then
        return mini_icon, mini_hl
    end
  end
  local mini_icon, mini_hl, _ = require("mini.icons").get("lsp", ctx.kind)
  return mini_icon, mini_hl
end

completion = {
  menu = {
    draw = {
      components = {
        kind_icon = {
          text = function(ctx)
            local kind_icon, kind_hl = get_mini_icon(ctx)
            return kind_icon
          end,
          -- (optional) use highlights from mini.icons
          highlight = function(ctx)
            local _, hl = get_mini_icon(ctx)
            return hl
          end,
        },
        kind = {
          -- (optional) use highlights from mini.icons
          highlight = function(ctx)
            local _, hl = get_mini_icon(ctx)
            return hl
          end,
        }
      }
    }
  }
}
```

</details>

<details><summary><code>nvim-web-devicons</code> + <code>lspkind</code></summary>

[Original discussion](https://github.com/Saghen/blink.cmp/discussions/1146)

```lua
completion = {
  menu = {
    draw = {
      components = {
        kind_icon = {
          text = function(ctx)
            local icon = ctx.kind_icon
            if ctx.client_name == "blink_path" then
                local dev_icon, _ = require("nvim-web-devicons").get_icon(ctx.label)
                if dev_icon then
                    icon = dev_icon
                end
            else
                icon = require("lspkind").symbol_map[ctx.kind] or ""
            end

            return icon .. ctx.icon_gap
          end,

          -- Optionally, use the highlight groups from nvim-web-devicons
          -- You can also add the same function for `kind.highlight` if you want to
          -- keep the highlight groups in sync with the icons.
          highlight = function(ctx)
            local hl = ctx.kind_hl
            if ctx.client_name == "blink_path" then
              local dev_icon, dev_hl = require("nvim-web-devicons").get_icon(ctx.label)
              if dev_icon then
                hl = dev_hl
              end
            end
            return hl
          end,
        }
      }
    }
  }
}
```

</details>

<details><summary><code>mini.icons</code> + <code>lspkind</code></summary>

Uses [mini.icons](https://github.com/echasnovski/mini.icons) to display icons for filetypes and [lspkind](https://github.com/onsails/lspkind-nvim) for LSP kinds.

```lua
completion = {
  menu = {
    draw = {
      components = {
        kind_icon = {
          text = function(ctx)
            if ctx.client_name ~= "blink_path" then
              return require("lspkind").symbol_map[ctx.kind] or "" .. ctx.icon_gap
            end

            local is_unknown_type = vim.tbl_contains({ "link", "socket", "fifo", "char", "block", "unknown" }, ctx.item.data.type)
            local mini_icon, _ = require("mini.icons").get(
              is_unknown_type and "os" or ctx.item.data.type,
              is_unknown_type and "" or ctx.label
            )

            return (mini_icon or ctx.kind_icon) .. ctx.icon_gap
          end,

          highlight = function(ctx)
            if ctx.client_name ~= "blink_path" then return ctx.kind_hl end

            local is_unknown_type = vim.tbl_contains({ "link", "socket", "fifo", "char", "block", "unknown" }, ctx.item.data.type)
            local mini_icon, mini_hl = require("mini.icons").get(
              is_unknown_type and "os" or ctx.item.data.type,
              is_unknown_type and "" or ctx.label
            )
            return mini_icon ~= nil and mini_hl or ctx.kind_hl
          end,
        }
      }
    }
  }
}
```

</details>

## For writers

When writing prose, you may want significantly different behavior than typical LSP completions. If you find any interesting configurations, please open a PR adding it here!

### Keep first letter capitalization on buffer server

```lua
lsp = {
  blink_buffer = {
    -- keep case of first char
    convert = function(item, ctx)
      local keyword = ctx.get_keyword()
      local correct, case
      if keyword:match('^%l') then
        correct = '^%u%l+$'
        case = string.lower
      elseif keyword:match('^%u') then
        correct = '^%l+$'
        case = string.upper
      else
        return item
      end

      local raw = item.insertText or item.label
      if raw:match(correct) then
        local text = case(raw:sub(1, 1)) .. raw:sub(2)
        item.insertText = text
        item.label = text
      end
      return item
    end,
  },
}
```
