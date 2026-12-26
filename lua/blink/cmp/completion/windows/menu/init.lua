--- @class blink.cmp.CompletionMenu
--- @field win blink.cmp.Window
--- @field items blink.cmp.CompletionItem[]
--- @field renderer blink.cmp.Renderer
--- @field selected_item_idx? integer
--- @field context blink.cmp.Context?
--- @field auto_show blink.cmp.CompletionMenuAutoShow
--- @field open_emitter blink.cmp.EventEmitter<nil>
--- @field close_emitter blink.cmp.EventEmitter<nil>
--- @field position_update_emitter blink.cmp.EventEmitter<nil>
---
--- @field open_with_items fun(context: blink.cmp.Context, items: blink.cmp.CompletionItem[])
--- @field open_loading fun(context: blink.cmp.Context)
--- @field open fun()
--- @field close fun()
--- @field set_selected_item_idx fun(idx?: integer)
--- @field get_cursor_line fun(): integer
--- @field is_reversed fun(): boolean Whether the menu is open with the first item at the bottom
---
--- @field queue_auto_show fun(context: blink.cmp.Context, items: blink.cmp.CompletionItem[])
--- @field force_auto_show fun()
--- @field reset_auto_show fun()
---
--- @field update_position fun()
--- @field redraw_if_needed fun()

--- @class blink.cmp.CompletionMenuAutoShow
--- @field enabled boolean | fun(context: blink.cmp.Context, items: blink.cmp.CompletionItem[]): boolean
--- @field delay_ms integer | fun(context: blink.cmp.Context, items: blink.cmp.CompletionItem[]): integer
--- @field timer uv.uv_timer_t
--- @field timer_key string

local lib = require('blink.lib')
local nvim = require('blink.lib.nvim')
local function config() return require('blink.cmp.config').completion.menu end
local event_emitter = require('blink.cmp.lib.event_emitter')
local auto_wrap = require('blink.cmp.completion.windows.menu.auto_wrap')

local function default_auto_show_enabled(context, items)
  local auto_show = config().auto_show
  if type(auto_show) == 'function' then return auto_show(context, items) end
  return auto_show
end

local function default_auto_show_delay_ms(context, items)
  local delay_ms = config().auto_show_delay_ms
  if type(delay_ms) == 'function' then return delay_ms(context, items) end
  return delay_ms
end

--- @type blink.cmp.CompletionMenu
--- @diagnostic disable-next-line: missing-fields
local menu = {
  win = require('blink.cmp.lib.window').new('menu', {
    min_width = config().min_width,
    max_height = config().max_height,
    default_border = 'none',
    border = config().border,
    winblend = config().winblend,
    winhighlight = config().winhighlight,
    cursorline = false,
    cursorline_priority = config().draw.cursorline_priority,
    scrolloff = config().scrolloff,
    scrollbar = config().scrollbar,
    filetype = 'blink-cmp-menu',
  }),

  context = nil,
  items = {},

  auto_show = {
    enabled = default_auto_show_enabled,
    delay_ms = default_auto_show_delay_ms,
    timer = lib.timer.new(),
    timer_key = '',
  },

  open_emitter = event_emitter.new('completion_menu_open', 'BlinkCmpMenuOpen') --[[@as blink.cmp.EventEmitter<nil>]],
  close_emitter = event_emitter.new('completion_menu_close', 'BlinkCmpMenuClose') --[[@as blink.cmp.EventEmitter<nil>]],
  position_update_emitter = event_emitter.new('completion_menu_position_update', 'BlinkCmpMenuPositionUpdate') --[[@as blink.cmp.EventEmitter<nil>]],
}

nvim.create_autocmd({ 'CursorMovedI', 'WinScrolled', 'WinResized' }, {
  callback = function() menu.update_position() end,
})

---------------
--- Windowing
---------------

function menu.open_with_items(context, items)
  menu.context = context
  menu.items = items

  if not menu.renderer then menu.renderer = require('blink.cmp.completion.windows.render').new(config().draw) end
  menu.renderer:draw(context, menu.win:get_buf(), items, config().draw)

  menu.set_selected_item_idx(menu.selected_item_idx ~= nil and math.min(menu.selected_item_idx, #items) or nil)

  menu.queue_auto_show(context, items)
end

function menu.open_loading(context)
  menu.context = context
  menu.items = {}

  if not menu.renderer then menu.renderer = require('blink.cmp.completion.windows.render').new(config().draw) end
  menu.renderer:draw(context, menu.win:get_buf(), {
    {
      label = 'Loading...',
      detail = '',
      documentation = '',

      kind = require('blink.cmp.types').CompletionItemKind.Function,
      kind_name = '',
      kind_icon = '󰒡',
      kind_hl = '',

      source_id = '',
      source_name = '',
      pos = nil,
      score = 0,
      score_offset = 0,
      client_id = 0,
      client_name = '',
    },
  }, config().draw)

  menu.set_selected_item_idx(nil)

  menu.queue_auto_show(context, {})
end

function menu.open()
  if menu.win:is_open() then return end

  -- Disable auto text wrapping (formatoptions 't' and 'c') to prevent issues
  -- with preview undo when text wrapping occurs during completion.
  -- These options will be restored when the menu closes.
  auto_wrap.disable()

  menu.win:open()
  menu.win:set_option_value('cursorline', menu.selected_item_idx ~= nil)

  local menu_winnr = assert(menu.win:get_win())
  nvim.win_set_cursor(menu_winnr, { menu.get_cursor_line(), 0 })

  menu.open_emitter:emit()
end

function menu.close()
  menu.reset_auto_show()
  if not menu.win:is_open() then return end
  menu.win:close()
  auto_wrap.restore()
  menu.close_emitter:emit()
end

function menu.set_selected_item_idx(idx)
  menu.win:set_option_value('cursorline', idx ~= nil)
  menu.selected_item_idx = idx
  if menu.win:is_open() then menu.win:set_cursor({ menu.get_cursor_line(), 0 }) end

  -- user may want to reposition on the menu based on the selected item
  -- https://github.com/Saghen/blink.cmp/issues/2000
  -- https://github.com/Saghen/blink.cmp/issues/1801
  if type(config().direction_priority) == 'function' then menu.update_position() end
end

function menu.get_cursor_line() return menu.renderer:flip_idx(menu.selected_item_idx or 1) end

function menu.is_reversed() return menu.win:is_open() and menu.renderer.reversed end

---------------
--- Auto show
---------------

function menu.queue_auto_show(context, items)
  assert(type(menu.auto_show.enabled) == 'function')
  local is_auto_show_enabled = menu.auto_show.enabled(context, items)
  if not is_auto_show_enabled then return end

  -- getting completions can take a while, so we factor in how long it's been since the context was created
  assert(type(menu.auto_show.delay_ms) == 'function')
  local auto_show_delay_ms = menu.auto_show.delay_ms(context, items)
  local delay_ms = math.max(0, auto_show_delay_ms - (vim.uv.now() - context.timestamp))

  -- no delay, show immediately
  -- only start a new timer if the cursor has moved or the id has changed.
  if delay_ms == 0 then
    menu.auto_show.timer:stop()
    menu.open()
    menu.update_position()
    return
  end

  -- only start a new timer if the cursor has moved or the id has changed.
  -- note we should use timer, even for 0ms, to prevent synchronous geometry races
  local timer_key = string.format('%d|%d|%d', context.id, context.pos.row, context.pos.col)
  if menu.auto_show.timer:is_active() and menu.auto_show.timer_key == timer_key then return end

  menu.auto_show.timer_key = timer_key
  menu.auto_show.timer:start(delay_ms, 0, function()
    menu.open()
    menu.update_position()
  end)
end

--- Forces auto show to be enabled, will be reset when the menu is closed
--- HACK: used by the `show()` command because we don't pass down the "source"
--- of the show event from the trigger
function menu.force_auto_show()
  menu.auto_show.enabled = function() return true end
  menu.auto_show.delay_ms = function() return 0 end
end

function menu.reset_auto_show()
  menu.auto_show.enabled = default_auto_show_enabled
  menu.auto_show.delay_ms = default_auto_show_delay_ms
  menu.auto_show.timer:stop()
  menu.auto_show.timer_key = ''
end

---------------
--- Positioning
---------------

--- TODO: Don't switch directions if the context is the same
function menu.update_position()
  local context = menu.context
  if context == nil then return end

  local win = menu.win
  if not win:is_open() then return end

  win:update_size()

  local border_size = win:get_border_size()
  local pos = win:get_vertical_direction_and_height(config().direction_priority, config().max_height)

  -- couldn't find anywhere to place the window
  if not pos then
    win:close()
    return
  end

  -- the direction is only known after drawing, so the order may have to change
  local view_changed = menu.renderer:set_reversed(config().order[pos.direction] == 'bottom_up')

  local alignment_start_col = menu.renderer:get_alignment_start_col()

  -- place the window at the start col of the current text we're fuzzy matching against
  -- so the window doesnt move around as we type
  local row = pos.direction == 's' and 1 or -pos.height - border_size.vertical

  -- in cmdline mode, we get the position from a function to support UI plugins like noice
  if nvim.get_mode().mode == 'c' then
    local cmdline_position = config().cmdline_position()
    win:set_win_config({
      relative = 'editor',
      row = cmdline_position[1] + row,
      col = math.max(cmdline_position[2] + context.bounds.start_col - alignment_start_col, 0),
    })
  -- otherwise, we use the cursor position
  else
    -- curswant reflects the cursor's true virtual column, including virtual
    -- space from 'virtualedit=all', unlike virtcol() on the byte cursor column.
    -- We compute the prefix width from raw buffer text (strpart + strdisplaywidth)
    -- rather than a screen/render-based API, so extmarks such as ghost text
    -- are correctly ignored and don't affect menu alignment.
    -- strpart (byte-based) + strdisplaywidth also keeps this correct for
    -- tabs/multibyte chars before start_col.
    local curpos = vim.fn.getcurpos()
    local off = curpos[4]
    local curswant = curpos[5] - 1

    local prefix = vim.fn.strpart(context.line, 0, context.bounds.start_col - 1)
    local offset_from_cursor = vim.fn.strdisplaywidth(prefix) - curswant
    local col = offset_from_cursor - alignment_start_col - border_size.left
    if config().draw.align_to == 'cursor' then col = 0 end
    if off ~= 0 then col = col + off end

    win:set_win_config({ relative = 'cursor', row = row, col = col })
  end

  win:set_height(pos.height)

  if menu.renderer.reversed then
    -- the view starts at the last lines, so it may be too low after the window grew
    local last_topline = math.max(menu.renderer.line_count - pos.height + 1, 1)
    nvim.win_call(assert(win:get_win()), function()
      if vim.fn.line('w0') > last_topline then
        vim.fn.winrestview({ topline = last_topline })
        view_changed = true
      end
    end)
  end
  if view_changed then win:set_cursor({ menu.get_cursor_line(), 0 }) end

  menu.position_update_emitter:emit()
end

return menu
