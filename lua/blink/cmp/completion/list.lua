--- Manages most of the state for the completion list such that downstream consumers can be mostly stateless
--- @class (exact) blink.cmp.CompletionList
--- @field show_emitter blink.cmp.EventEmitter<blink.cmp.CompletionListShowEvent>
--- @field hide_emitter blink.cmp.EventEmitter<blink.cmp.CompletionListHideEvent>
--- @field select_emitter blink.cmp.EventEmitter<blink.cmp.CompletionListSelectEvent>
--- @field accept_emitter blink.cmp.EventEmitter<blink.cmp.CompletionListAcceptEvent>
---
--- @field context? blink.cmp.Context
--- @field items blink.cmp.CompletionItem[]
--- @field selected_item_idx? integer
--- @field is_explicitly_selected boolean
--- @field preview_undo? { text_edit: lsp.TextEdit, pos_before?: vim.Pos, pos_after: vim.Pos }
---
--- @field show fun(context: blink.cmp.Context, items_by_client: table<integer, blink.cmp.CompletionItem[]>, clients: vim.lsp.Client[])
--- @field fuzzy fun(context: blink.cmp.Context, items_by_client: table<integer, blink.cmp.CompletionItem[]>, clients: vim.lsp.Client[]): blink.cmp.CompletionItem[]
--- @field hide fun()
---
--- @field get_selected_item fun(): blink.cmp.CompletionItem?
--- @field get_selection_mode fun(context: blink.cmp.Context): { preselect: boolean, auto_insert: boolean }
--- @field get_item_idx_in_list fun(item?: blink.cmp.CompletionItem): integer?
--- @field select fun(idx?: integer, opts?: { auto_insert?: boolean, is_explicit_selection?: boolean }): boolean
--- @field select_next fun(opts?: blink.cmp.CompletionListSelectOpts): boolean
--- @field select_prev fun(opts?: blink.cmp.CompletionListSelectOpts): boolean
--- @field can_select fun(opts?: blink.cmp.CompletionListSelectOpts): boolean
--- @field jump_by fun(dir: integer, opts?: blink.cmp.CompletionListSelectOpts): boolean
---
--- @field undo_preview fun()
--- @field apply_preview fun(item: blink.cmp.CompletionItem)
--- @field accept fun(opts?: blink.cmp.CompletionListAcceptOpts): boolean Applies the currently selected item, returning true if it succeeded

--- @class blink.cmp.CompletionListSelectOpts
--- @field count? integer The number of items to jump by, defaults to 1
--- @field jump_by? blink.cmp.CompletionListJumpBy Jump to the item whose specified property differs from the current one.
--- @field auto_insert? boolean Insert the completion item automatically when selecting it
--- @field on_ghost_text? boolean Run when ghost text is visible, instead of only when the menu is visible

--- @alias blink.cmp.CompletionListJumpBy
--- | 'client_id'
--- | 'client_name'
--- | 'deprecated'
--- | 'exact'
--- | 'kind'
--- | 'score'

--- @class blink.cmp.CompletionListSelectAndAcceptOpts
--- @field callback? fun() Called after the item is accepted
--- @field force? boolean Force accept without visual feedback (no menu, no ghost text visible)

--- @class blink.cmp.CompletionListAcceptOpts : blink.cmp.CompletionListSelectAndAcceptOpts
--- @field index? integer The index of the item to accept, if not provided, the currently selected item will be accepted

--- @class blink.cmp.CompletionListShowEvent
--- @field items blink.cmp.CompletionItem[]
--- @field context blink.cmp.Context

--- @class blink.cmp.CompletionListHideEvent
--- @field context blink.cmp.Context

--- @class blink.cmp.CompletionListSelectEvent
--- @field idx? integer
--- @field item? blink.cmp.CompletionItem
--- @field items blink.cmp.CompletionItem[]
--- @field context blink.cmp.Context

--- @class blink.cmp.CompletionListAcceptEvent
--- @field item blink.cmp.CompletionItem
--- @field context blink.cmp.Context

local lib = require('blink.lib')
local context = require('blink.cmp.completion.trigger.context')
local event_emitter = require('blink.cmp.lib.event_emitter')

--- @return blink.cmp.CompletionListConfig
local function config() return require('blink.cmp.config').completion.list end

--- @type blink.cmp.CompletionList
--- @diagnostic disable-next-line: missing-fields
local list = {
  context = nil,
  items = {},
  is_explicitly_selected = false,
  preview_undo = nil,
  select_emitter = event_emitter.new('select', 'BlinkCmpListSelect') --[[@as blink.cmp.EventEmitter<blink.cmp.CompletionListSelectEvent>]],
  accept_emitter = event_emitter.new('accept', 'BlinkCmpAccept') --[[@as blink.cmp.EventEmitter<blink.cmp.CompletionListAcceptEvent>]],
  show_emitter = event_emitter.new('show', 'BlinkCmpShow') --[[@as blink.cmp.EventEmitter<blink.cmp.CompletionListShowEvent>]],
  hide_emitter = event_emitter.new('hide', 'BlinkCmpHide') --[[@as blink.cmp.EventEmitter<blink.cmp.CompletionListHideEvent>]],
}

---------- State ----------

--- @param ctx blink.cmp.Context
--- @param items_by_client table<integer, blink.cmp.CompletionItem[]> Responses so far, by client id
--- @param clients vim.lsp.Client[] Every requested client, including the ones still pending
function list.show(ctx, items_by_client, clients)
  -- reset state for new context
  local is_new_context = not list.context or list.context.id ~= ctx.id
  if is_new_context then
    list.preview_undo = nil
    list.is_explicitly_selected = false
  end

  -- if the keyword changed, the list is no longer explicitly selected
  local bounds_equal = list.context ~= nil
    and list.context.bounds.start_col == ctx.bounds.start_col
    and list.context.bounds.length == ctx.bounds.length
  if not bounds_equal then list.is_explicitly_selected = false end

  local previous_selected_item = list.get_selected_item()

  -- always undo preview before fuzzy matching, so that we filter on the correct keyword
  -- the later selection will re-apply the preview
  list.undo_preview()

  -- update the context/list and emit
  list.context = ctx
  list.items = list.fuzzy(ctx, items_by_client, clients)

  if #list.items == 0 then
    list.hide_emitter:emit({ context = ctx })
  else
    list.show_emitter:emit({ items = list.items, context = ctx })
  end

  -- context may have changed during emitters (like hide), so skip selection logic for gone context
  if not list.context then return end

  -- maintain the selection if the user selected an item
  local previous_item_idx = list.get_item_idx_in_list(previous_selected_item)
  if list.is_explicitly_selected and previous_item_idx ~= nil and previous_item_idx <= 10 then
    list.select(previous_item_idx)
  -- respect the context's initial selected item idx
  elseif ctx.initial_selected_item_idx ~= nil then
    list.select(ctx.initial_selected_item_idx, { is_explicit_selection = true })
  -- otherwise, use the default selection
  else
    list.select(
      list.get_selection_mode(ctx).preselect and 1 or nil,
      { auto_insert = false, is_explicit_selection = false }
    )
  end
end

--- Resolves `fallback_for` patterns (`'*'`, `'!name'`, `'name'`) to the ids of the requested clients
--- @param patterns string[]
--- @param self_id integer
--- @param clients vim.lsp.Client[]
--- @return integer[]
local function resolve_fallback_parents(patterns, self_id, clients)
  local included = {} --- @type table<integer, true>
  for _, pattern in ipairs(patterns) do
    for _, client in ipairs(clients) do
      if pattern == '*' or pattern == client.name then
        included[client.id] = true
      elseif pattern == '!' .. client.name then
        included[client.id] = nil
      end
    end
  end
  included[self_id] = nil
  return vim.tbl_keys(included)
end

function list.fuzzy(ctx, items_by_client, clients)
  local cmp_lsp = require('blink.cmp.lsp')
  local fuzzy = require('blink.cmp.fuzzy')
  local line = ctx.get_line()
  local col = ctx.get_pos().col

  -- Command ranges (`:'<,'>s`, `:%s`, `:5,10d`) are not part of the keyword used for filtering
  -- TODO: remove when matching on the item's edit range (#657)
  if vim.b[ctx.bufnr].blink_cmp_mirror == 'cmdline' and vim.fn.getcmdcompltype() == 'command' then
    local range_prefix = require('blink.cmp.servers.cmdline.utils').get_range_prefix(line)
    if range_prefix and #line > #range_prefix then
      -- Preserve byte offsets while keeping the range out of the fuzzy matching keyword
      line = string.rep(' ', #range_prefix) .. line:sub(#range_prefix + 1)
    end
  end

  -- per client policy
  local max_items_by_client = {} --- @type table<integer, integer>
  local fallbacks = {} --- @type table<integer, { parents: integer[], mode: 'response' | 'match' }>
  local filter = { bufnr = ctx.bufnr } ---@type blink.cmp.LspFilter
  for _, client in ipairs(clients) do
    local cfg = cmp_lsp.get(client.name, filter)
    local max_items = cfg.max_items
    if type(max_items) == 'function' then max_items = max_items(ctx) end
    max_items_by_client[client.id] = max_items

    if cfg.fallback_for ~= nil then
      local parents = resolve_fallback_parents(cfg.fallback_for, client.id, clients)
      if #parents > 0 then fallbacks[client.id] = { parents = parents, mode = cfg.fallback_mode } end
    end
  end

  -- fallback clients wait for the clients they fall back for
  -- TODO: rework this to be on the rust side?

  -- 'response' mode: hidden until the other client responds with no items
  local haystacks = {} --- @type table<integer, blink.cmp.CompletionItem[]>
  for client_id, items in pairs(items_by_client) do
    local fallback = fallbacks[client_id]
    local show = true
    if fallback ~= nil then
      for _, parent_id in ipairs(fallback.parents) do
        local parent_items = items_by_client[parent_id]
        if parent_items == nil or (fallback.mode == 'response' and #parent_items > 0) then
          show = false
          break
        end
      end
    end
    if show then haystacks[client_id] = items end
  end

  local filtered_items = fuzzy.fuzzy(line, col, haystacks, require('blink.cmp.config').completion.keyword.range)

  -- 'match' mode: hidden until the other client's items are filtered out entirely
  local counts = {} --- @type table<integer, integer>
  for _, item in ipairs(filtered_items) do
    counts[item.client_id] = (counts[item.client_id] or 0) + 1
  end
  local hidden = {} --- @type table<integer, true>
  for client_id, fallback in pairs(fallbacks) do
    if fallback.mode == 'match' and haystacks[client_id] ~= nil then
      for _, parent_id in ipairs(fallback.parents) do
        if (counts[parent_id] or 0) > 0 then
          hidden[client_id] = true
          break
        end
      end
    end
  end

  -- apply the per client max_items
  local totals = {} --- @type table<integer, integer>
  local items = {} --- @type blink.cmp.CompletionItem[]
  for _, item in ipairs(filtered_items) do
    local client_id = item.client_id
    if not hidden[client_id] then
      totals[client_id] = (totals[client_id] or 0) + 1
      local max_items = max_items_by_client[client_id]
      if max_items == nil or totals[client_id] <= max_items then items[#items + 1] = item end
    end
  end

  -- apply the global max_items
  return lib.list.slice(items, 1, config().max_items)
end

function list.hide()
  local ctx = list.context
  list.context = nil
  list.items = {}
  list.selected_item_idx = nil
  list.hide_emitter:emit({ context = ctx } --[[@as blink.cmp.CompletionListHideEvent?]])
end

---------- Selection ----------

function list.get_selected_item() return list.selected_item_idx and list.items[list.selected_item_idx] end

function list.get_selection_mode(ctx)
  assert(ctx ~= nil, 'Context must be set before getting selection mode')

  local preselect = config().selection.preselect
  if type(preselect) == 'function' then preselect = preselect(ctx) end
  --- @cast preselect boolean

  local auto_insert = config().selection.auto_insert
  if type(auto_insert) == 'function' then auto_insert = auto_insert(ctx) end
  --- @cast auto_insert boolean

  return { preselect = preselect, auto_insert = auto_insert }
end

function list.get_item_idx_in_list(item)
  if item == nil then return end

  return lib.list.find_idx(list.items, function(i) return i.label == item.label and item.client_id == i.client_id end)
end

function list.select(idx, opts)
  if idx ~= nil and idx < 0 then idx = math.max(#list.items + idx + 1, 1) end
  opts = opts or {}

  local item = list.items[idx]

  local auto_insert = opts.auto_insert
  if auto_insert == nil then auto_insert = list.get_selection_mode(list.context).auto_insert end

  require('blink.cmp.completion.trigger').suppress_events_for_callback(function()
    list.undo_preview()
    if auto_insert and item ~= nil then list.apply_preview(item) end
  end)

  list.is_explicitly_selected = opts.is_explicit_selection == nil and true or opts.is_explicit_selection
  list.selected_item_idx = idx
  list.select_emitter:emit({ idx = idx, item = item, items = list.items, context = list.context } --[[@as blink.cmp.CompletionListSelectEvent]])
  return true
end

function list.select_next(opts)
  if #list.items == 0 or list.context == nil then return false end
  if not list.can_select(opts) then return false end

  -- haven't selected anything yet, select the first item, if cycling enabled
  if list.selected_item_idx == nil then return list.select(1, opts) end

  -- end of the list
  if list.selected_item_idx == #list.items then
    -- preselect is not enabled, we go back to no selection
    local select_mode = list.get_selection_mode(list.context)
    if not select_mode.preselect or select_mode.auto_insert then return list.select(nil, opts) end

    -- cycling around has been disabled, ignore
    if not config().cycle.from_bottom then return false end

    -- otherwise, we cycle around
    return list.select(1, opts)
  end

  if opts and opts.jump_by and list.jump_by(1, opts) then return true end

  -- fallback, select the next item
  local count = opts and opts.count or 1
  return list.select(math.min(list.selected_item_idx + count, #list.items), opts)
end

function list.select_prev(opts)
  if #list.items == 0 or list.context == nil then return false end
  if not list.can_select(opts) then return false end

  -- haven't selected anything yet, select the last item, if cycling enabled
  if list.selected_item_idx == nil then
    if not config().cycle.from_top then return false end

    return list.select(#list.items, opts)
  end

  -- start of the list
  if list.selected_item_idx == 1 then
    -- auto_insert is enabled, we go back to no selection
    local select_mode = list.get_selection_mode(list.context)
    if not select_mode.preselect or select_mode.auto_insert then return list.select(nil, opts) end

    -- cycling around has been disabled, ignore
    if not config().cycle.from_top then return false end

    -- otherwise, we cycle around
    return list.select(#list.items, opts)
  end

  if opts and opts.jump_by and list.jump_by(-1, opts) then return true end

  -- fallback, select the previous item
  local count = opts and opts.count or 1
  return list.select(math.max(list.selected_item_idx - count, 1), opts)
end

--- Check if we're able to perform a selection.
--- @param opts blink.cmp.CompletionListSelectOpts
--- @return boolean
function list.can_select(opts)
  local cmp = require('blink.cmp')
  local on_ghost_text = opts and opts.on_ghost_text
  if not cmp.is_menu_visible() and (not on_ghost_text or not cmp.is_ghost_text_visible()) then return false end

  if not opts or not opts.jump_by then return true end

  if list.selected_item_idx then
    local current = list.items[list.selected_item_idx][opts.jump_by]
    if not vim.tbl_contains({ 'string', 'number', 'boolean' }, type(current)) then return false end
  end

  return true
end

--- Jump to the item whose specified property differs from the current one. Supports cycling.
--- @param dir integer direction - 1 for next, -1 for previous
--- @param opts blink.cmp.CompletionListSelectOpts
--- @return boolean
function list.jump_by(dir, opts)
  opts = opts or {}
  assert(vim.tbl_contains({ 'string', 'function' }, type(opts.jump_by)), 'jump_by must be a string or function')

  if not list.items or #list.items == 0 or not list.selected_item_idx then return false end

  local current = list.items[list.selected_item_idx][opts.jump_by]
  if not vim.tbl_contains({ 'string', 'number', 'boolean' }, type(current)) then return false end

  local function try_jump(start_idx, end_idx, step)
    for i = start_idx, end_idx, step do
      if list.items[i][opts.jump_by] ~= current then return list.select(i, opts) end
    end
    return false
  end

  if dir == 1 then
    if try_jump(list.selected_item_idx + 1, #list.items, 1) then return true end
    if config().cycle.from_bottom then return try_jump(1, list.selected_item_idx - 1, 1) end
  elseif dir == -1 then
    if try_jump(list.selected_item_idx - 1, 1, -1) then return true end
    if config().cycle.from_top then return try_jump(#list.items, list.selected_item_idx + 1, -1) end
  end

  return false
end

---------- Preview ----------

function list.undo_preview()
  if list.preview_undo == nil then return end

  local text_edits_lib = require('blink.cmp.lib.text_edits')
  local text_edit = list.preview_undo.text_edit

  -- The text edit may be out of date due to the user typing more characters
  -- so we adjust the range to compensate
  -- TODO: Set offset_encoding
  local old_pos = list.preview_undo.pos_after
  local new_pos = context.get_pos()
  text_edit = text_edits_lib.compensate_for_cursor_movement(text_edit, old_pos, new_pos)

  require('blink.cmp.lib.text_edits').apply(text_edit)
  if list.preview_undo.pos_before ~= nil then
    require('blink.cmp.completion.trigger.context').set_cursor(list.preview_undo.pos_before)
  end

  list.preview_undo = nil
end

function list.apply_preview(item)
  -- undo the previous preview if it exists
  list.undo_preview()

  -- apply the new preview
  local undo_text_edit, undo_pos = require('blink.cmp.completion.accept.preview')(item)

  list.preview_undo = {
    text_edit = undo_text_edit,
    pos_before = undo_pos,
    pos_after = context.get_pos(),
  }
end

---------- Accept ----------

function list.accept(opts)
  opts = opts or {}

  local ctx = list.context
  if not ctx then return false end

  local idx = opts.index or list.selected_item_idx
  if not idx then return false end

  local item = list.items[idx]
  if not item then return false end

  list.undo_preview()
  require('blink.cmp.completion.accept')(ctx, item, function()
    list.accept_emitter:emit({ item = item, context = ctx })
    if opts.callback then opts.callback() end
  end)

  return true
end

return list
