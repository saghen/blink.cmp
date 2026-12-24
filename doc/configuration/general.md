# General

Blink cmp has *a lot* of configuration options, the following code block highlights some changes you're most likely to care about. For more information, check out the additional pages.

For more common configurations, see the [recipes](../recipes.md).

::: warning
**Do not copy this entire configuration! It contains only non-default options**
:::

```lua
{
  -- Enables keymaps, completions and signature help when true (doesn't apply to cmdline)
  --
  -- If the function returns 'force', the default conditions for disabling the plugin will be ignored
  -- Default conditions: (vim.bo.buftype ~= 'prompt' and vim.b.completion ~= false)
  -- Note that the default conditions are ignored when `vim.b.completion` is explicitly set to `true`
  --
  -- Exceptions: vim.bo.filetype == 'dap-repl' or vim.startswith(vim.bo.filetype, 'dapui_')
  enabled = function() return not vim.tbl_contains({ "lua", "markdown" }, vim.bo.filetype) end,

  -- Disable cmdline
  cmdline = { enabled = false },

  completion = {
    -- 'prefix' will fuzzy match on the text before the cursor
    -- 'full' will fuzzy match on the text before _and_ after the cursor
    -- example: 'foo_|_bar' will match 'foo_' for 'prefix' and 'foo__bar' for 'full'
    keyword = { range = 'full' },

    -- Disable auto brackets
    -- NOTE: some LSPs may add auto brackets themselves anyway
    accept = { auto_brackets = { enabled = false }, },

    -- Don't select by default, auto insert on selection
    list = { selection = { preselect = false, auto_insert = true } },
    -- or set via a function
    list = { selection = { preselect = function(ctx) return vim.bo.filetype ~= 'markdown' end } },

    menu = {
      -- Don't automatically show the completion menu
      auto_show = false,

      -- nvim-cmp style menu
      draw = {
        columns = {
          { "label", "label_description", gap = 1 },
          { "kind_icon", "kind" }
        },
      }
    },

    -- Show documentation when selecting a completion item
    documentation = { auto_show = true, auto_show_delay_ms = 500 },

    -- Display a preview of the selected item on the current line
    ghost_text = { enabled = true },
  },

  -- Configure client-side policy for attached LSP servers (including built-in `blink_*` servers)
  lsp = {
    -- Disable `blink_buffer` completely, or set `fallback_for = {}` to always show buffer completions alongside LSP
    blink_buffer = { enabled = false },
  },

  -- Use a preset for snippets ('auto' by default, detects loaded third-party engines)
  snippets = { preset = 'auto' | 'default' | 'luasnip' | 'mini_snippets' | 'vsnip' },

  -- Experimental signature help support
  signature = { enabled = true }
}
```
