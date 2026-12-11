-- =============================================================================
-- MINIMAL UI STATE MODULE - Focus Mode, Zen Dim, Sidebar Cursor, Vim Mode
-- =============================================================================
local M = {}

-- Focus Mode: hide sidebar, tab bar, status bar
M.apply_focus_mode = function(enabled)
  if enabled then
    -- Save current state
    M._focus_saved = {
      showTopTabBar = vim.o.showtabline,
      showStatusBar = vim.o.laststatus,
    }
    vim.o.showtabline = 0
    vim.o.laststatus = 0
    if _G.toggle_tree then pcall(_G.toggle_tree) end -- close sidebar
  else
    if M._focus_saved then
      vim.o.showtabline = M._focus_saved.showTopTabBar
      vim.o.laststatus = M._focus_saved.showStatusBar
      M._focus_saved = nil
    end
  end
end
_G.apply_focus_mode = M.apply_focus_mode

-- Zen Dim: dim inactive windows
M.apply_zen_dim = function(enabled)
  if enabled then
    M._zen_dim_enabled = true
    vim.cmd([[
      augroup MinimalZenDim
        autocmd!
        autocmd WinEnter * setlocal winhighlight=Normal:Normal,NormalNC:NormalNC
        autocmd WinLeave * setlocal winhighlight=Normal:Normal,NormalNC:NormalNC
      augroup END
    ]])
    for _, w in ipairs(vim.api.nvim_list_wins()) do
      if vim.api.nvim_win_is_valid(w) then
        local cur_win = vim.api.nvim_get_current_win()
        if w ~= cur_win then
          pcall(vim.api.nvim_win_set_option, w, "winhighlight", "Normal:NormalNC")
        end
      end
    end
  else
    M._zen_dim_enabled = false
    pcall(vim.cmd, "augroup MinimalZenDim | autocmd! | augroup END")
    for _, w in ipairs(vim.api.nvim_list_wins()) do
      if vim.api.nvim_win_is_valid(w) then
        pcall(vim.api.nvim_win_set_option, w, "winhighlight", "")
      end
    end
  end
end
_G.apply_zen_dim = M.apply_zen_dim

-- Sidebar cursor handling
local sidebar_cursor_hidden = false
M.hide_sidebar_cursor = function()
  sidebar_cursor_hidden = true
  local win = vim.api.nvim_get_current_win()
  local buf = vim.api.nvim_win_get_buf(win)
  if vim.bo[buf].filetype == "NvimTree" then
    vim.opt_local.guicursor = "a:CursorHidden"
  end
end
_G.hide_sidebar_cursor = M.hide_sidebar_cursor

M.restore_sidebar_cursor = function()
  sidebar_cursor_hidden = false
  local win = vim.api.nvim_get_current_win()
  local buf = vim.api.nvim_win_get_buf(win)
  if vim.bo[buf].filetype == "NvimTree" then
    vim.opt_local.guicursor = _G.get_default_guicursor()
  end
end
_G.restore_sidebar_cursor = M.restore_sidebar_cursor

-- Vim mode toggle (Alt+;)
local _blocked_ctrl_keys = { "<C-l>", "<C-o>", "<C-r>", "<C-t>", "<C-^>", "<C-@>" }
local function _block_ctrl_keys()
  for _, k in ipairs(_blocked_ctrl_keys) do
    vim.keymap.set({ "i", "n", "v", "s" }, k, "<nop>", { silent = true })
  end
end
local function _unblock_ctrl_keys()
  for _, k in ipairs(_blocked_ctrl_keys) do
    pcall(vim.keymap.del, { "i", "n", "v", "s" }, k)
  end
end

M.set_vim_mode = function(active, opts)
  opts = opts or {}
  if active then
    M._vim_mode_was_active = true
    vim.opt.selection = "exclusive"
    _block_ctrl_keys()
    if opts.enter_normal then
      vim.cmd("stopinsert")
    end
  else
    M._vim_mode_was_active = false
    vim.opt.selection = "inclusive"
    _unblock_ctrl_keys()
  end
end
_G.set_vim_mode = M.set_vim_mode

M.toggle_vim_mode = function()
  local new_state = not M._vim_mode_was_active
  M.set_vim_mode(new_state, { enter_normal = true })
  vim.notify("Vim mode " .. (new_state and "ON" or "OFF"), vim.log.levels.INFO)
end
_G.toggle_vim_mode = M.toggle_vim_mode

-- Active menu tracking
M.active_menu_close_fn = nil
M.register_active_menu = function(close_fn, win)
  M.active_menu_close_fn = close_fn
  if win then M.active_menu_win = win end
end
_G.register_active_menu = M.register_active_menu

M.clear_active_menu = function(close_fn)
  if M.active_menu_close_fn == close_fn then
    M.active_menu_close_fn = nil
    M.active_menu_win = nil
  end
end
_G.clear_active_menu = M.clear_active_menu

M.restore_picker_cursor = function()
  if _G.set_picker_cursor then pcall(_G.set_picker_cursor, "MenuCursorHidden") end
end
_G.restore_picker_cursor = M.restore_picker_cursor

M.set_picker_cursor = function(name)
  -- Placeholder - actual implementation in minimal_chrome
end
_G.set_picker_cursor = M.set_picker_cursor

-- Spotlight dimmer
M.spotlight_dimmer_enabled = false

return M