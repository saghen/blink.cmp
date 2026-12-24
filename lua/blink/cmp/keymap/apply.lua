local apply = {}

local cmp = require('blink.cmp')
local logger = require('blink.cmp.logger')
local fallback = require('blink.cmp.keymap.fallback')
local utils = require('blink.cmp.keymap.utils')

local snippet_commands = {
  'snippet_forward',
  'snippet_backward',
  'show_signature',
  'hide_signature',
  'show_signature_documentation',
  'hide_signature_documentation',
  'scroll_signature_up',
  'scroll_signature_down',
}

--- @param mode string
--- @param key string
--- @param commands blink.cmp.KeymapCommand[]
--- @param callback? fun(command: blink.cmp.KeymapCommand): boolean
local function apply_callback(mode, key, commands, callback)
  local do_fallback = fallback.wrap(mode, key)

  local consume_fallback_keys = function(mapping_only)
    mapping_only = mapping_only or false
    local keys = do_fallback(mapping_only)
    -- As typed in cmdline mode, so that 'wildchar' completion still works for <Tab>,
    -- except while recording a macro, where 't' would record the key a second time.
    local typed = mode == 'c' and vim.fn.reg_recording() == '' and 't' or ''
    for i = #keys, 1, -1 do
      local k = keys[i]
      -- Feed before the typeahead so fallback keys keep their original order.
      utils.feedkeys(k.key, k.mode .. 'i' .. typed)
    end
  end

  return function()
    -- Early return if disabled
    if not cmp.is_enabled() then
      consume_fallback_keys()
      return
    end

    -- Execute commands until one succeeds
    for _, command in ipairs(commands) do
      -- Fallback
      if command == 'fallback' or command == 'fallback_to_mappings' then
        consume_fallback_keys(command == 'fallback_to_mappings')
        return

      -- User function
      elseif type(command) == 'function' then
        local result = command(cmp)
        if type(result) == 'string' then
          if result ~= '' then
            -- Allow key composition using mode 't', e.g. '<C-n>' and insert before typeahead.
            utils.feedkeys(vim.keycode(result), 'ti')
            return
          end
        elseif result then
          return
        end

      -- Command
      elseif callback == nil or callback(command) then
        local fn = cmp[command]
        if type(fn) ~= 'function' then
          local message = string.format('blink.cmp: unknown command "%s"', tostring(command))
          logger:notify(vim.log.levels.WARN, message)
        else
          if fn() then return end
        end
      end
    end
  end
end

--- @param mode 'i'|'s'|'c'|'t'
--- @param keys_to_commands blink.cmp.KeymapList
--- @param command_filter? fun(commands: blink.cmp.KeymapCommand[]): boolean
--- @param filter_fn? fun(command: blink.cmp.KeymapCommand): boolean
local function set_keymaps_for_mode(mode, keys_to_commands, command_filter, filter_fn)
  for key, commands in pairs(keys_to_commands) do
    if commands == false then return end
    if not command_filter or command_filter(commands) then
      vim.api.nvim_buf_set_keymap(0, mode, key, '', {
        callback = apply_callback(mode, key, commands, filter_fn),
        desc = utils.get_description(commands),
        silent = false,
        noremap = true,
        expr = false,
        replace_keycodes = false,
      })
    end
  end
end

-- stylua: ignore
--- @type table<blink.cmp.KeymapMode, fun(keys_to_commands: blink.cmp.KeymapList)>
local keymaps_per_mode = {
  default = function(keys_to_commands)
    -- insert mode: uses both snippet and insert commands
    set_keymaps_for_mode('i', keys_to_commands)
    -- select mode: uses only snippet commands
    set_keymaps_for_mode('s', keys_to_commands, apply.has_snippet_commands, function(command) return vim.tbl_contains(snippet_commands, command) end)
  end,
  cmdline = function(keys_to_commands)
    -- cmdline mode: uses only insert commands
    set_keymaps_for_mode('c', keys_to_commands, apply.has_insert_command, function(command) return not vim.tbl_contains(snippet_commands, command) end)
  end,
}

--- @param commands blink.cmp.KeymapCommand[]
--- @return boolean
function apply.has_insert_command(commands)
  for _, command in ipairs(commands) do
    if not vim.tbl_contains(snippet_commands, command) and command ~= 'fallback' then return true end
  end
  return false
end

--- @param commands blink.cmp.KeymapCommand[]
--- @return boolean
function apply.has_snippet_commands(commands)
  for _, command in ipairs(commands) do
    if vim.tbl_contains(snippet_commands, command) or type(command) == 'function' then return true end
  end
  return false
end

--- Applies the keymaps based on the mode
--- @param mode blink.cmp.KeymapMode
--- @param keys_to_commands blink.cmp.KeymapList
function apply.keymaps(mode, keys_to_commands) keymaps_per_mode[mode](keys_to_commands) end

return apply
