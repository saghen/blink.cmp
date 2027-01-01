local nvim = require('blink.lib.nvim')

--- @class blink.cmp.Renderer
--- @field def blink.cmp.Draw
--- @field padding {[1]: integer, [2]:integer}
--- @field gap integer
--- @field columns blink.cmp.DrawColumn[]
--- @field bufnr? integer
--- @field line_count integer
--- @field reversed boolean Whether the first item is on the last line
---
--- @field new fun(draw: blink.cmp.Draw): blink.cmp.Renderer
--- @field draw fun(self: blink.cmp.Renderer, context: blink.cmp.Context, bufnr: integer, items: blink.cmp.CompletionItem[], draw?: blink.cmp.Draw)
--- @field write_lines fun(self: blink.cmp.Renderer)
--- @field set_reversed fun(self: blink.cmp.Renderer, reversed: boolean): boolean Returns true if the order changed
--- @field flip_idx fun(self: blink.cmp.Renderer, idx: integer): integer Converts between the index of an item and its line
--- @field get_columns fun(context: blink.cmp.Context, draw: blink.cmp.Draw): blink.cmp.DrawColumn[]
--- @field get_component_column_location fun(columns: blink.cmp.DrawColumn[], component_name: string): { [1]: integer, [2]: integer }
--- @field get_component_start_col fun(self: blink.cmp.Renderer, columns: blink.cmp.DrawColumn[], component_name: string): integer
--- @field get_alignment_start_col fun(self: blink.cmp.Renderer): integer

local ns = nvim.create_namespace('blink_cmp_renderer')

--- @type blink.cmp.Renderer
--- @diagnostic disable-next-line: missing-fields
local renderer = {}

---@param padding integer | { [1]: integer, [2]: integer }
---@return { [1]: integer, [2]: integer }
local function resolve_padding(padding)
  if type(padding) == 'number' then return { padding, padding } end
  return { padding[1] or 0, padding[2] or padding[1] or 0 }
end

function renderer.new(draw)
  local self = setmetatable({}, { __index = renderer })
  self.padding = resolve_padding(draw.padding)
  self.gap = draw.gap or 0
  self.def = draw
  self.line_count = 0
  self.reversed = false

  -- Setting highlights is slow and we update on every keystroke so we instead use a decoration provider
  -- which will only render highlights of the visible lines. This also avoids having to do virtual scroll
  -- like nvim-cmp does, which breaks on UIs like neovide
  nvim.set_decoration_provider(ns, {
    on_win = function(_, _, win_bufnr) return self.bufnr == win_bufnr end,
    on_line = function(_, _, bufnr, line)
      local item_idx = self:flip_idx(line + 1)
      local offset = self.padding and self.padding[1] or 0
      for _, column in ipairs(self.columns) do
        local text = column:get_line_text(item_idx)
        if #text > 0 then
          local highlights = column:get_line_highlights(item_idx)
          for _, highlight in ipairs(highlights) do
            local col = offset + highlight[1]
            local end_col = offset + highlight[2]
            nvim.buf_set_extmark(bufnr, ns, line, col, {
              end_col = end_col,
              hl_group = highlight.group,
              hl_mode = 'combine',
              hl_eol = true,
              ephemeral = true,
              priority = highlight.priority,
            })
          end
          offset = offset + #text + self.gap
        end
      end
    end,
  })

  return self
end

function renderer.get_columns(context, draw)
  local render_column = require('blink.cmp.completion.windows.render.column')

  local columns = draw.columns
  if type(columns) == 'function' then columns = columns(context) end
  --- @cast columns blink.cmp.DrawColumnDefinition[]

  --- @type blink.cmp.DrawColumn[]
  local columns_definitions = vim.tbl_map(function(column)
    --- @type blink.cmp.DrawComponent[]
    local components = {}
    for _, component_name in ipairs(column) do
      local component = draw.components and draw.components[component_name]
      assert(component ~= nil, 'No component definition found for component: "' .. component_name .. '"')
      table.insert(components, component)
    end
    return {
      component_names = column,
      components = components,
      gap = column.gap or 0,
      overlap_components = column.overlap_components or false,
    } --[[@as blink.cmp.DrawColumn]]
  end, columns)

  return vim.tbl_map(
    function(col) return render_column.new(col.component_names, col.components, col.gap, col.overlap_components) end,
    columns_definitions
  )
end

function renderer:draw(context, bufnr, items, draw)
  -- the draw config may change at runtime (per buffer/mode), so prefer the one passed by the caller
  draw = draw or self.def
  self.def = draw
  self.padding = resolve_padding(draw.padding)
  self.gap = draw.gap or 0

  local columns = self.get_columns(context, draw)
  local draw_contexts = require('blink.cmp.completion.windows.render.context').get_from_items(context, draw, items)

  -- render the columns
  for _, column in ipairs(columns) do
    column:render(context, draw_contexts)
  end

  self.columns = columns
  self.bufnr = bufnr
  self.line_count = #draw_contexts
  self:write_lines()
end

--- Applies the rendered columns to the buffer
function renderer:write_lines()
  local lines = {}
  for line_idx = 1, self.line_count do
    local item_idx = self:flip_idx(line_idx)
    local line = ''
    if self.padding[1] > 0 then line = string.rep(' ', self.padding[1]) end

    for _, column in ipairs(self.columns) do
      local text = column:get_line_text(item_idx)
      if #text > 0 then line = line .. text .. string.rep(' ', self.gap) end
    end
    line = line:sub(1, -self.gap - 1)

    if self.padding[2] > 0 then line = line .. string.rep(' ', self.padding[2]) end

    table.insert(lines, line)
  end

  nvim.set_option_value('modifiable', true, { buf = self.bufnr })
  nvim.buf_set_lines(self.bufnr, 0, -1, false, lines)
  nvim.set_option_value('modifiable', false, { buf = self.bufnr })
  nvim.set_option_value('modified', false, { buf = self.bufnr })
end

function renderer:set_reversed(reversed)
  if self.reversed == reversed then return false end
  self.reversed = reversed
  self:write_lines()
  return true
end

function renderer:flip_idx(idx)
  if not self.reversed then return idx end
  return math.max(self.line_count - idx + 1, 1)
end

function renderer.get_component_column_location(columns, component_name)
  for column_idx, column in ipairs(columns) do
    for component_idx, other_component_name in ipairs(column.component_names) do
      if other_component_name == component_name then return { column_idx, component_idx } end
    end
  end
  error('No component found with name: ' .. component_name)
end

function renderer:get_component_start_col(columns, component_name)
  local column_idx, component_idx = unpack(self.get_component_column_location(columns, component_name))

  -- add previous columns
  local start_col = self.padding[1]
  for i = 1, column_idx - 1 do
    local column = assert(columns[i])
    start_col = start_col + column.width + self.gap
  end

  -- add previous components
  local column = assert(columns[column_idx])
  local line = column.lines[1]
  if not line then return start_col end
  for i = 1, component_idx - 1 do
    start_col = start_col + #line[i]
  end

  return start_col
end

function renderer:get_alignment_start_col()
  local component_name = self.def.align_to
  if component_name == nil or component_name == 'none' or component_name == 'cursor' then return 0 end

  assert(self.columns ~= nil, 'Attempted to get alignment start col before drawing')
  return self:get_component_start_col(self.columns, component_name)
end

return renderer
