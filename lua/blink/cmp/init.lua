if vim.fn.has('nvim-0.13') == 0 then error('blink.cmp v2 requires nvim 0.13+, consider pinning to v1') end

local success, mod = pcall(require, 'blink.lib')
if not success then error('blink.cmp v2 requires "saghen/blink.lib" installed via your package manager: ' .. mod) end
---@module "blink.lib"
local lib = mod

local logger = require('blink.cmp.logger')
local config = require('blink.cmp.config')
local native = require('blink.lib.native.managed').new({
  module_name = 'blink.cmp',
  library_name = 'blink_cmp_fuzzy',
  current_file_path = debug.getinfo(1, 'S').source:sub(2),
  logger = logger,
})

--- @class blink.cmp.API
local cmp = {}

--- Configure blink.cmp specific options for LSPs: `cmp.lsp.config(name, opts)` and `cmp.lsp.enable(name, enable)`
cmp.lsp = require('blink.cmp.lsp')

--- Built-in in-process servers, enabled in `setup`.
local builtin_servers = { 'blink_buffer', 'blink_path', 'blink_cmdline' }
-- Engine servers are enabled when their engine is loaded.
local engine_servers = {
  blink_luasnip = function() return config.snippets.is_loaded.luasnip() end,
  blink_mini_snippets = function() return config.snippets.is_loaded.mini_snippets() end,
  blink_vsnip = function() return config.snippets.is_loaded.vsnip() end,
}

--- Options removed in v2, rejected with a pointer to the upgrade guide
local removed_options = {
  sources = "in v2, completion sources are in-process LSP servers. Configure them with `vim.lsp.config(name, { settings })` and `require('blink.cmp').lsp.config(name, {...})`. A compatibility layer is coming soon in `blink.compat`",
  term = 'terminal completion is not available yet in v2',
}

function cmp.is_enabled()
  local mode = vim.api.nvim_get_mode().mode

  if mode:sub(1, 1) == 'c' then
    -- `vim.b.completion` on the mirror buffer, like any other buffer (e.g. from `after/ftplugin/blink-cmdline.lua`)
    return config.cmdline.enabled and vim.b[require('blink.cmp.cmdline').bufnr()].completion ~= false
  end
  -- terminal completion returns in a later version
  if mode:sub(1, 1) == 't' then return false end

  -- Disable in macros
  if vim.fn.reg_recording() ~= '' or vim.fn.reg_executing() ~= '' then return false end

  local user_enabled = config.enabled
  if type(user_enabled) == 'function' then user_enabled = user_enabled() end
  -- User explicitly ignores default conditions
  if user_enabled == 'force' then return true end

  -- Buffer explicitly set completion to true/false
  if user_enabled and vim.b.completion == true then return true end
  if vim.b.completion == false then return false end

  -- Exceptions
  if user_enabled and (vim.bo.filetype == 'dap-repl' or vim.startswith(vim.bo.filetype, 'dapui_')) then return true end

  return user_enabled and vim.bo.buftype ~= 'prompt' and vim.b.completion ~= false
end

--- Applies the configuration, forwarding `opts.lsp` to `cmp.lsp.config` and `cmp.lsp.enable`
--- @param opts blink.cmp.Config
--- @param lsp_filter? blink.cmp.LspFilter
--- @param config_filter? blink.lib.config.SetOpts
local function apply_config(opts, lsp_filter, config_filter)
  -- per server policy
  for name, lsp_opts in pairs(opts.lsp or {}) do
    lsp_opts = lib.tbl.copy(lsp_opts)
    if lsp_opts.enabled ~= nil then
      cmp.lsp.enable(name, lsp_opts.enabled, lsp_filter)
      lsp_opts.enabled = nil
    end
    cmp.lsp.config(name, lsp_opts, lsp_filter)
  end
  opts.lsp = nil

  config.set(opts, config_filter)
end

local has_setup = false
--- Initializes blink.cmp with the given configuration
--- @param opts? blink.cmp.Config
function cmp.setup(opts)
  if has_setup then logger:notify(vim.log.levels.WARN, "ran `require('blink.cmp').setup()` twice") end
  has_setup = true

  -- configuration
  opts = opts or {}
  ---@type blink.cmp.Config
  opts = lib.tbl.copy(opts)
  for key, reason in pairs(removed_options) do
    if vim.tbl_get(opts, unpack(vim.split(key, '.', { plain = true }))) ~= nil then
      error(('[blink.cmp] `%s` was removed: %s. See UPGRADE.md'):format(key, reason), 0)
    end
  end

  if opts.cmdline then
    apply_config(
      lib.tbl.omit(opts.cmdline, { 'enabled', 'keymap' }),
      { filetype = 'blink-cmdline' },
      { mode = 'cmdline' }
    )
    opts.cmdline = lib.tbl.pick(opts.cmdline, { 'enabled', 'keymap' })
  end
  apply_config(opts)

  -- setup native library
  if config.fuzzy.implementation ~= 'lua' then
    if not cmp.library_available() then
      if config.fuzzy.implementation == 'prefer_rust_with_warning' then
        logger:notify(vim.log.levels.WARN, 'Rust fuzzy matcher not available, falling back to Lua implementation.')
        logger:notify(vim.log.levels.WARN, {
          { 'V2 uses a new build/download system for the native library. Please add ' },
          { " build = function() require('blink.cmp').build():pwait() end ", 'DiagnosticVirtualTextInfo' },
          { ' to your lazy.nvim config. Then re-run the build via ' },
          { ' :Lazy build blink.cmp ', 'DiagnosticVirtualTextInfo' },
          { ' See ' },
          { ' :h blink-cmp-installation ', 'DiagnosticVirtualTextInfo' },
          { ' for more information.' },
        })
      elseif config.fuzzy.implementation == 'rust' then
        error(
          'Rust fuzzy matcher not available, did you forget to add build = function() require("blink.cmp").build():pwait() end to your lazy.nvim config?'
        )
      end
    else
      require('blink.cmp.fuzzy').set_implementation('rust')
    end
  end

  -- setup rest of plugin
  require('blink.cmp.highlights').setup()
  require('blink.cmp.keymap').setup()
  require('blink.cmp.completion').setup()
  require('blink.cmp.signature').setup()
  cmp.setup_builtin_lsps()
end

--- Enables the built-in in-process LSPs
function cmp.setup_builtin_lsps()
  vim.lsp.enable(builtin_servers)

  local auto_enabled_snippets = false
  local function any_third_party_engine_loaded()
    for _, is_loaded in pairs(engine_servers) do
      if is_loaded() then return true end
    end
    return false
  end

  local function enable_engine_servers(initial)
    for name, is_loaded in pairs(engine_servers) do
      if is_loaded() and not vim.lsp.is_enabled(name) then vim.lsp.enable(name) end
    end

    local preset = config.snippets.preset
    local third_party_loaded = any_third_party_engine_loaded()
    if initial and (preset == 'default' or (preset == 'auto' and not third_party_loaded)) then
      if not vim.lsp.is_enabled('blink_snippets') then
        vim.lsp.enable('blink_snippets')
        auto_enabled_snippets = true
      end
    elseif auto_enabled_snippets and preset == 'auto' and third_party_loaded then
      vim.lsp.enable('blink_snippets', false)
      auto_enabled_snippets = false
    end
  end
  enable_engine_servers(true)

  --- @param bufnr integer
  local function start_in_skipped_buffer(bufnr)
    local buftype = vim.bo[bufnr].buftype
    -- FileType autocmd never fires for buffers without a filetype
    if (buftype == '' or buftype == 'help') and vim.bo[bufnr].filetype ~= '' then return end

    local names = vim.list_extend(vim.deepcopy(builtin_servers), { 'blink_snippets' })
    vim.list_extend(names, vim.tbl_keys(engine_servers))
    for _, name in ipairs(names) do
      if vim.lsp.is_enabled(name) then
        ---@type vim.lsp.Config
        local server_config = vim.lsp.config[name]
        local filetypes = server_config.filetypes
        if filetypes == nil or vim.list_contains(filetypes, vim.bo[bufnr].filetype) then
          -- reuses the running client when there is one
          vim.lsp.start(server_config, { bufnr = bufnr })
        end
      end
    end
  end

  vim.api.nvim_create_autocmd('InsertEnter', {
    group = vim.api.nvim_create_augroup('BlinkCmpServers', { clear = true }),
    callback = function(ev)
      if not cmp.is_enabled() then return end
      enable_engine_servers(false)
      start_in_skipped_buffer(ev.buf)
    end,
  })
end

-------- Native Library --------

function cmp.get_repo_root() return native.repo_root end
function cmp.get_library_name() return native.library_name end
function cmp.library_available() return native:library_available() end

--- Builds the native library if it's not already available
--- @param opts? { force?: boolean, dev?: boolean }
--- @return vim.async.Task<string[]>
function cmp.build(opts)
  return native:build({ 'cargo', 'build', '--release' }, function(repo_root, platform)
    local target_dir = vim.uv.os_getenv('CARGO_TARGET_DIR') or repo_root .. '/target'
    return {
      target_dir .. '/release/libblink_cmp_fuzzy' .. platform.lib_extension,
      target_dir .. '/release/blink_cmp_fuzzy' .. platform.lib_extension,
    }
  end, opts)
end

--- Downloads the native library if it's not already available
--- @param opts? { force?: boolean, match?: string }
--- @return vim.async.Task<string>
function cmp.download(opts)
  return native:download(
    function(git_tag, platform)
      return 'https://github.com/saghen/blink.cmp/releases/download/'
        .. git_tag
        .. '/'
        .. platform.triple
        .. platform.lib_extension
    end,
    opts
  )
end

------- Public API -------

--- Checks if the completion list is active
function cmp.is_active() return require('blink.cmp.completion.list').context ~= nil end

--- Checks if the completion menu or ghost text is visible
--- @return boolean
function cmp.is_visible() return cmp.is_menu_visible() or cmp.is_ghost_text_visible() end

--- Checks if the completion menu is visible
--- @return boolean
function cmp.is_menu_visible() return require('blink.cmp.completion.windows.menu').win:is_open() end

--- Checks if the ghost text is visible
--- @return boolean
function cmp.is_ghost_text_visible() return require('blink.cmp.completion.windows.ghost_text').is_open() end

--- Checks if the documentation window is visible
--- @return boolean
function cmp.is_documentation_visible() return require('blink.cmp.completion.windows.documentation').win:is_open() end

--- @class blink.cmp.ShowOpts
--- @field lsp? string[] Optional custom list of LSPs to query
--- @field initial_selected_item_idx? integer The index of the item to select initially
--- @field callback? fun() Called after the menu is shown

--- Show the completion window
--- @param opts? blink.cmp.ShowOpts
--- @return boolean
function cmp.show(opts)
  opts = opts or {}

  if require('blink.cmp.completion.windows.menu').win:is_open() then
    if not opts.lsp then return false end

    -- Skip when passing the same list of clients
    local ctx = require('blink.cmp.completion.list').context
    if ctx and vim.deep_equal(ctx.lsp, opts.lsp) then return false end
  end

  require('blink.cmp.completion.windows.menu').force_auto_show()

  -- HACK: because blink is event based, we don't have an easy way to know when the "show"
  -- event completes. So we wait for the list to trigger the show event and check if we're
  -- still in the same context
  ---@type blink.cmp.Context?
  local context
  if opts.callback then
    vim.api.nvim_create_autocmd('User', {
      pattern = 'BlinkCmpShow',
      callback = function(event)
        if context ~= nil and event.data.context.id == context.id then opts.callback() end
      end,
      once = true,
    })
  end

  context = require('blink.cmp.completion.trigger').show({
    force = true,
    lsp = opts.lsp,
    trigger_kind = 'manual',
    initial_selected_item_idx = opts.initial_selected_item_idx,
  })
  return true
end

-- Show the completion window and select the first item
--- @param opts? blink.cmp.ShowOpts
--- @return boolean
function cmp.show_and_insert(opts)
  opts = opts or {}
  opts.initial_selected_item_idx = opts.initial_selected_item_idx or 1

  return cmp.show(opts)
end

--- Select the first completion item if there are multiple candidates, or accept it if there is only one, after showing
--- @param opts? blink.cmp.ShowOpts
--- @return boolean
function cmp.show_and_insert_or_accept_single(opts)
  local list = require('blink.cmp.completion.list')
  opts = opts or {}

  -- If the candidate list has been filtered down to exactly one item, accept it.
  if #list.items == 1 then
    list.accept({ index = 1, callback = opts.callback })
    return true
  end

  local callback = opts.callback
  opts.initial_selected_item_idx = opts.initial_selected_item_idx or 1
  opts.callback = function()
    if #list.items == 1 then
      list.accept({ index = 1, callback = callback })
    elseif callback then
      callback()
    end
  end

  return cmp.show(opts)
end

--- Hide the completion window
--- @param opts? { callback?: fun() }
--- @return boolean
function cmp.hide(opts)
  if not cmp.is_visible() then return false end

  require('blink.cmp.completion.trigger').hide()
  if opts and opts.callback then opts.callback() end
  return true
end

--- Cancel the current completion, undoing the preview from auto_insert
--- @param opts? { callback?: fun() }
--- @return boolean
function cmp.cancel(opts)
  if not cmp.is_visible() then return false end

  require('blink.cmp.completion.list').undo_preview()
  require('blink.cmp.completion.trigger').hide()
  if opts and opts.callback then opts.callback() end

  return true
end

--- Accept the current completion item
--- @param opts? blink.cmp.CompletionListAcceptOpts
--- @return boolean
function cmp.accept(opts)
  opts = opts or {}
  if not cmp.is_visible() and not opts.force then return false end

  local completion_list = require('blink.cmp.completion.list')
  local item = opts.index ~= nil and completion_list.items[opts.index] or completion_list.get_selected_item()
  if item == nil then return false end

  return completion_list.accept(opts)
end

--- Select the first completion item, if there's no selection, and accept
--- @param opts? blink.cmp.CompletionListSelectAndAcceptOpts
--- @return boolean
function cmp.select_and_accept(opts)
  opts = opts or {}
  if not cmp.is_visible() and not opts.force then return false end

  local completion_list = require('blink.cmp.completion.list')

  return completion_list.accept({
    index = completion_list.selected_item_idx or 1,
    callback = opts.callback,
  })
end

--- Accept the current completion item and feed an enter key to neovim (e.g. to execute the current command in cmdline mode)
--- @param opts? blink.cmp.CompletionListSelectAndAcceptOpts
--- @return boolean
function cmp.accept_and_enter(opts)
  return cmp.accept({
    callback = function()
      if opts and opts.callback then opts.callback() end
      vim.api.nvim_feedkeys(vim.api.nvim_replace_termcodes('<CR>', true, false, true), 'n', false)
    end,
  })
end

--- Select the first completion item, if there's no selection, accept and feed an enter key to neovim (e.g. to execute the current command in cmdline mode)
--- @param opts? blink.cmp.CompletionListSelectAndAcceptOpts
--- @return boolean
function cmp.select_accept_and_enter(opts)
  return cmp.select_and_accept({
    callback = function()
      if opts and opts.callback then opts.callback() end
      vim.api.nvim_feedkeys(vim.api.nvim_replace_termcodes('<CR>', true, false, true), 'n', false)
    end,
  })
end

--- Select the previous completion item
--- @param opts? blink.cmp.CompletionListSelectOpts
--- @return boolean
function cmp.select_prev(opts) return require('blink.cmp.completion.list').select_prev(opts) end

--- Select the next completion item
--- @param opts? blink.cmp.CompletionListSelectOpts
--- @return boolean
function cmp.select_next(opts) return require('blink.cmp.completion.list').select_next(opts) end

--- Inserts the next item (`auto_insert`), cycling to the top of the list if at the bottom, if `completion.list.cycle.from_bottom == true`.
--- This will trigger completions if none are available, unlike `select_next` which would fallback to the next keymap in this case.
--- @return boolean
function cmp.insert_next()
  if not cmp.is_active() then return cmp.show_and_insert() end

  return require('blink.cmp.completion.list').select_next({ auto_insert = true })
end

--- Inserts the previous item (`auto_insert`), cycling to the bottom of the list if at the top, if `completion.list.cycle.from_top == true`.
--- This will trigger completions if none are available, unlike `select_prev` which would fallback to the next keymap in this case.
--- @return boolean
function cmp.insert_prev()
  if not cmp.is_active() then return cmp.show_and_insert() end

  return require('blink.cmp.completion.list').select_prev({ auto_insert = true })
end

--- Gets the current context
--- @return blink.cmp.Context?
function cmp.get_context() return require('blink.cmp.completion.list').context end

--- Gets the currently selected completion item
--- @return blink.cmp.CompletionItem?
function cmp.get_selected_item() return require('blink.cmp.completion.list').get_selected_item() end

--- Gets the currently selected completion item index
--- @return integer?
function cmp.get_selected_item_idx() return require('blink.cmp.completion.list').selected_item_idx end

--- Gets the sorted list of completion items
--- @return blink.cmp.CompletionItem[]
function cmp.get_items() return require('blink.cmp.completion.list').items end

--- Show the documentation window
--- @return boolean
function cmp.show_documentation()
  local menu = require('blink.cmp.completion.windows.menu')
  local documentation = require('blink.cmp.completion.windows.documentation')
  if documentation.win:is_open() or not menu.win:is_open() then return false end

  local context = require('blink.cmp.completion.list').context
  local item = require('blink.cmp.completion.list').get_selected_item()
  if not item or not context then return false end

  documentation.show_item(context, item)
  return true
end

--- Hide the documentation window
--- @return boolean
function cmp.hide_documentation()
  local documentation = require('blink.cmp.completion.windows.documentation')
  if not documentation.win:is_open() then return false end

  documentation.close()
  return true
end

--- Scroll the documentation window up
--- @param count? integer
--- @return boolean
function cmp.scroll_documentation_up(count)
  local documentation = require('blink.cmp.completion.windows.documentation')
  if not documentation.win:is_open() then return false end

  return documentation.scroll_up(count or 4)
end

--- Scroll the documentation window down
--- @param count? integer
--- @return boolean
function cmp.scroll_documentation_down(count)
  local documentation = require('blink.cmp.completion.windows.documentation')
  if not documentation.win:is_open() then return false end

  return documentation.scroll_down(count or 4)
end

--- Check if the signature help window is visible
--- @return boolean
function cmp.is_signature_visible() return require('blink.cmp.signature.window').win:is_open() end

--- Show the signature help window
--- @return boolean
function cmp.show_signature()
  if not config.signature.enabled or cmp.is_signature_visible() then return false end

  require('blink.cmp.signature.trigger').show({ force = true })
  return true
end

--- Hide the signature help window
--- @return boolean
function cmp.hide_signature()
  if not config.signature.enabled or not cmp.is_signature_visible() then return false end

  require('blink.cmp.signature.trigger').hide()
  return true
end

--- Show the documentation in the signature help window
--- @return boolean
function cmp.show_signature_documentation()
  local signature = require('blink.cmp.signature.window')
  if not signature.win:is_open() or signature.should_show_documentation() then return false end

  signature.set_show_documentation(true)
  return true
end

--- Hide the documentation in the signature help window
--- @return boolean
function cmp.hide_signature_documentation()
  local signature = require('blink.cmp.signature.window')
  if not signature.win:is_open() or not signature.should_show_documentation() then return false end

  signature.set_show_documentation(false)
  return true
end

--- Scroll the signature window up
--- @param count? integer
--- @return boolean
function cmp.scroll_signature_up(count)
  local signature = require('blink.cmp.signature.window')
  if not signature.win:is_open() then return false end

  return signature.scroll_up(count or 4)
end

--- Scroll the signature window down
--- @param count? integer
--- @return boolean
function cmp.scroll_signature_down(count)
  local signature = require('blink.cmp.signature.window')
  if not signature.win:is_open() then return false end

  return signature.scroll_down(count or 4)
end

--- Check if a snippet is active, optionally filtering by direction
--- @param filter? { direction?: integer }
--- @return boolean
function cmp.snippet_active(filter) return config.snippets.active(filter) end

--- Move the cursor forward to the next snippet placeholder
--- @return boolean
function cmp.snippet_forward()
  local snippets = config.snippets
  if not snippets.active({ direction = 1 }) then return false end

  return snippets.jump(1)
end

--- Move the cursor backward to the previous snippet placeholder
--- @return boolean
function cmp.snippet_backward()
  local snippets = config.snippets
  if not snippets.active({ direction = -1 }) then return false end

  return snippets.jump(-1)
end

--- Ensures that blink.cmp will be notified last when a user adds a character
function cmp.resubscribe() require('blink.cmp.completion.trigger').resubscribe() end

--- Gets the capabilities to pass to the LSP client
--- @param override? lsp.ClientCapabilities Overrides blink.cmp's default capabilities
--- @param include_nvim_defaults? boolean Whether to include nvim's default capabilities
--- @return lsp.ClientCapabilities
function cmp.get_lsp_capabilities(override, include_nvim_defaults)
  return require('blink.cmp.lsp.capabilities')(override, include_nvim_defaults)
end

return cmp
