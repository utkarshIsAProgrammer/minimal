-- =============================================================================
-- MINIMAL CODE EDITOR - SHARED UI PRIMITIVES & FLOATING MODALS
-- Unified window chrome, vim.ui.input / vim.ui.select overrides, and confirm dialogs.
-- =============================================================================
local M = {}

-- Lazy: chrome/pickers require this module during their load (via panels/
-- pickers helpers), so eager requires here abort with
-- "loop or previous error loading module 'minimal_ui'" and all floating
-- dialogs/pickers break. Resolve only inside functions.
local function get_chrome()
  return require("minimal_chrome")
end
local function get_ui_state()
  return require("minimal_ui_state")
end
local function get_pickers()
  return require("minimal_pickers")
end

local function shorten_msg(text)
  text = tostring(text or "")
  -- one line
  text = text:gsub("\r\n?", "\n"):gsub("\n", " "):gsub("%s+", " "):gsub("^%s+", ""):gsub("%s+$", "")
  -- drop leading non-text symbols (no emoji in messages)
  text = text:gsub("^[^%w%s%p]+%s*", "")
  -- drop leading file:line:col noise (linter style): gopal:0:1:31; expected ;
  text = text:gsub("^[^%s]+:%d+:%d+:%d+%s*[:;]?%s*", "")
  text = text:gsub("^[^%s:]+:%d+:%d+:%s*", "")
  text = text:gsub("^[^%s:]+:%d+:%s*", "")
  text = text:gsub("^line%s+%d+%s*:?%s*", "")
  text = text:gsub("^col%a*%s+%d+%s*:?%s*", "")
  text = text:gsub("^[;:,%-]+%s*", "")
  -- common long tails
  text = text:gsub("%s*[%[%(].*[%])]%s*$", "")
  -- if still very long, keep first sentence-ish part
  if #text > 72 then
    local cut = text:sub(1, 72)
    local last_space = cut:match("^(.*)%s[^%s]*$")
    if last_space and #last_space >= 40 then
      text = last_space
    else
      text = cut:gsub("%s+$", "")
    end
  end
  text = text:gsub("%s+$", ""):gsub("[;:,]+$", "")
  return text
end

-- Install E486 "No matches found" filter at module-load time.
if not vim.g._minimal_e486_filter_installed then
  vim.g._minimal_e486_filter_installed = true
  local orig_err = vim.api.nvim_err_writeln
  vim.api.nvim_err_writeln = function(msg)
    if type(msg) == "string" and msg:match("No matches found with pattern") then
      return
    end
    if type(msg) == "string" then
      msg = shorten_msg(msg)
    end
    return orig_err(msg)
  end
  local orig_echo = vim.api.nvim_echo
  vim.api.nvim_echo = function(chunks, history, opts)
    if type(chunks) == "table" then
      for _, chunk in ipairs(chunks) do
        if
          type(chunk) == "table"
          and type(chunk[1]) == "string"
          and chunk[1]:match("No matches found with pattern")
        then
          return
        end
      end
    end
    return orig_echo(chunks, history, opts or {}) -- never forward nil opts (native 2-arg calls)
  end
  local orig_notify = vim.notify
  vim.notify = function(msg, level, o)
    if type(msg) == "string" and msg:match("No matches found with pattern") then
      return
    end
    return orig_notify(msg, level, o)
  end
end

function M.restore_editor_focus(ed)
  vim.schedule(function()
    if _G.active_menu_close_fn ~= nil then
      return
    end
    if ed and vim.api.nvim_win_is_valid(ed) then
      local b = vim.api.nvim_win_get_buf(ed)
      local ft = vim.bo[b].filetype
      local bt = vim.bo[b].buftype
      if ft ~= "NvimTree" and not vim.b[b].is_picker then
        pcall(vim.api.nvim_set_current_win, ed)
        if bt == "" and ft ~= "minimal_home" and not vim.b[b].is_homescreen then
          pcall(vim.cmd, "startinsert")
        end
        return
      end
    end
    local fallback = get_chrome().find_editor_win and get_chrome().find_editor_win()
    if fallback and vim.api.nvim_win_is_valid(fallback) then
      pcall(vim.api.nvim_set_current_win, fallback)
      local fb = vim.api.nvim_win_get_buf(fallback)
      if vim.bo[fb].buftype == "" and vim.bo[fb].filetype ~= "minimal_home" and not vim.b[fb].is_homescreen then
        pcall(vim.cmd, "startinsert")
      end
    end
  end)
end

local function _animations_on()
  local ok, prefs = pcall(require, "minimal_prefs")
  if not ok or not prefs or not prefs.prefs then
    return true
  end
  local pr = prefs.prefs
  if pr.animationsEnabled == false then
    return false
  end
  if pr.reducedMotion == true then
    return false
  end
  return true
end

-- Forward-declared open/close animation state so vim.api hooks and open_float stay synchronized.
local _open_anim_state = {}
local _close_anim_state = {}
local _border_glow = { orig = nil, owner_win = nil }
local _orig_nvim_open_win = vim.api.nvim_open_win
local _orig_nvim_win_set_cfg = vim.api.nvim_win_set_config

local function _get_prefs_tbl()
  local ok_p, mp = pcall(require, "minimal_prefs")
  return (ok_p and mp and mp.prefs) or _G.minimal_prefs or {}
end

local function _restore_border_glow(win)
  if win ~= nil and _border_glow.owner_win ~= win then
    return
  end
  if _border_glow.orig then
    pcall(vim.api.nvim_set_hl, 0, "FloatBorder", _border_glow.orig)
    _border_glow.orig = nil
  end
  _border_glow.owner_win = nil
end

local function _cancel_open_anim(win, snap_final)
  local st = _open_anim_state[win]
  if not st then
    return
  end
  _open_anim_state[win] = nil
  if st.timer then
    pcall(st.timer.stop, st.timer)
    pcall(st.timer.close, st.timer)
  end
  _restore_border_glow(win)
  if snap_final and win and vim.api.nvim_win_is_valid(win) then
    pcall(function()
      vim.wo[win].winblend = st.target_blend or ((_G.minimal_float_winblend and _G.minimal_float_winblend()) or 6)
    end)
    if st.animate_geo and not st.geo_locked and not st.geo_settled then
      st.stepping = true
      pcall(_orig_nvim_win_set_cfg, win, {
        relative = "editor",
        row = st.target_row,
        col = st.target_col,
        width = st.target_w,
        height = st.target_h,
      })
      st.stepping = false
      st.geo_settled = true
    end
  end
end

local function _snap_closing_anims()
  for cw, cst in pairs(_close_anim_state) do
    _close_anim_state[cw] = nil
    if cst.timer then
      pcall(cst.timer.stop, cst.timer)
      pcall(cst.timer.close, cst.timer)
    end
    if cw and vim.api.nvim_win_is_valid(cw) then
      pcall(vim.api.nvim_win_close, cw, true)
    end
    if type(cst.on_done) == "function" then
      pcall(cst.on_done)
    end
  end
end

function M.set_open_anim_target_blend(win, target_blend, opts)
  local st = win and _open_anim_state[win] or nil
  if not st then
    return false
  end
  st.target_blend = (target_blend ~= nil) and target_blend or (st.target_blend or ((_G.minimal_float_winblend and _G.minimal_float_winblend()) or 6))
  if type(opts) == "table" and opts.animate == false then
    _cancel_open_anim(win, true)
    return false
  end
  return true
end

--- Clean Spotlight/Raycast drop-in + smooth alpha dissolve + border accent gleam for panels & menus.
function M.animate_open_window(win, cfg, target_blend)
  if not win or not vim.api.nvim_win_is_valid(win) then
    return
  end
  target_blend = (target_blend ~= nil) and target_blend or ((_G.minimal_float_winblend and _G.minimal_float_winblend()) or 6)
  local uis = vim.api.nvim_list_uis()
  local p = _get_prefs_tbl()
  local mode = p.panelAnimations or "flowing"
  if
    not uis
    or #uis == 0
    or vim.g._minimal_reload_restore
    or vim.g._minimal_reloading
    or not _animations_on()
    or mode == "off"
    or p.cursorSmoothness == "instant"
    -- Terminal UI has no GPU compositor: the step-by-step winblend/geometry
    -- loop repaints the whole float many times and delays showing menus/pickers.
    -- Only animate in the Neovide GUI.
    or vim.g.neovide ~= true
  then
    pcall(function()
      vim.wo[win].winblend = target_blend
    end)
    return
  end
  local uv = vim.uv or vim.loop
  if not uv or not uv.new_timer then
    return
  end

  _snap_closing_anims()
  _cancel_open_anim(win, false)

  local cur_cfg = cfg or select(2, pcall(vim.api.nvim_win_get_config, win))
  local is_editor_float = (type(cur_cfg) == "table" and cur_cfg.relative == "editor")
  local t_row = is_editor_float and tonumber(cur_cfg.row) or nil
  local t_col = is_editor_float and tonumber(cur_cfg.col) or nil
  local t_w = is_editor_float and tonumber(cur_cfg.width) or nil
  local t_h = is_editor_float and tonumber(cur_cfg.height) or nil

  local is_toast = false
  pcall(function()
    local b = vim.api.nvim_win_get_buf(win)
    is_toast = (b and vim.b[b].is_toast == true)
  end)

  local subtle = (mode == "subtle" or p.cursorSmoothness == "subtle")
  local steps = subtle and 7 or 10
  local interval_ms = 12
  local ui_h = (uis[1] and uis[1].height) or vim.o.lines or 40

  -- Fixed final width & height from frame 0 (no text reflow or layout jump);
  -- drop down gently by 1-2 rows from just above target position.
  local drop_offset = (t_h and t_h >= 4) and (subtle and 1 or 2) or 1
  local start_row = t_row
  if is_editor_float and t_row ~= nil and t_h ~= nil then
    if t_row >= drop_offset then
      start_row = t_row - drop_offset
    elseif t_row >= 1 then
      start_row = t_row - 1
    else
      start_row = math.min(math.max(0, ui_h - t_h - 1), t_row + 1)
    end
  end
  local animate_geo = (
    is_editor_float
    and t_row ~= nil
    and t_col ~= nil
    and t_w ~= nil
    and t_h ~= nil
    and start_row ~= t_row
  )
  local has_border = (type(cur_cfg) == "table" and cur_cfg.border ~= nil and cur_cfg.border ~= "none")
  local use_glow = (
    is_editor_float
    and has_border
    and not is_toast
    and (cur_cfg.focusable ~= false)
    and (p.panelTrailVfx ~= false)
  )
  local cu = use_glow and require("minimal_core_utils") or nil
  local tg = use_glow and cu.get_theme_gradient(6) or nil

  local start_blend = 90
  local timer = uv.new_timer()
  if not timer then
    return
  end
  local st = {
    timer = timer,
    target_row = t_row,
    target_col = t_col,
    target_w = t_w,
    target_h = t_h,
    target_blend = target_blend,
    animate_geo = animate_geo,
    geo_locked = false,
    geo_settled = false,
    stepping = false,
    step = 0,
  }
  _open_anim_state[win] = st

  if use_glow and false then
    if not _border_glow.orig then
      _border_glow.orig = vim.api.nvim_get_hl(0, { name = "FloatBorder", link = false }) or {}
    end
    _border_glow.owner_win = win
    local orig_fg = _border_glow.orig.fg or (tg.is_light and 0x9a948a or 0x3e4451)
    local start_fg = cu.blend_rgb(tg.stops[1], orig_fg, 0.72)
    pcall(vim.api.nvim_set_hl, 0, "FloatBorder", { fg = start_fg, bg = _border_glow.orig.bg or "NONE" })
  end

  pcall(function()
    vim.wo[win].winblend = start_blend
  end)
  if animate_geo then
    st.stepping = true
    pcall(_orig_nvim_win_set_cfg, win, {
      relative = "editor",
      row = start_row,
      col = t_col,
      width = t_w,
      height = t_h,
    })
    st.stepping = false
  end

  local is_neovide = (vim.g.neovide == true)
  local geo_steps = is_neovide and 1 or math.min(4, steps)

  timer:start(
    interval_ms,
    interval_ms,
    vim.schedule_wrap(function()
      if _open_anim_state[win] ~= st or not vim.api.nvim_win_is_valid(win) then
        _cancel_open_anim(win, false)
        return
      end
      st.step = st.step + 1
      local t = math.min(1, st.step / steps)
      local inv = 1 - t
      local ease = 1 - (inv * inv * inv * inv) -- quartic ease-out

      local cur_blend = math.floor(start_blend + (target_blend - start_blend) * ease + 0.5)
      pcall(function()
        vim.wo[win].winblend = cur_blend
      end)

      -- In Neovide, trigger 1 clean move to target_row on tick 1 so the GPU compositor interpolates sub-pixel smooth;
      -- in terminal UI, ease smoothly across the 1-2 row drop without resizing width/height.
      if st.animate_geo and not st.geo_locked and not st.geo_settled then
        local gt = math.min(1, st.step / geo_steps)
        local ginv = 1 - gt
        local gease = 1 - (ginv * ginv * ginv)
        local cur_r = (st.step >= geo_steps) and st.target_row
          or math.floor(start_row + (st.target_row - start_row) * gease + 0.5)
        st.stepping = true
        pcall(_orig_nvim_win_set_cfg, win, {
          relative = "editor",
          row = cur_r,
          col = st.target_col,
          width = st.target_w,
          height = st.target_h,
        })
        st.stepping = false
        if st.step >= geo_steps then
          st.geo_settled = true
        end
      end

      if _border_glow.owner_win == win and _border_glow.orig and tg and tg.stops then
        local orig_fg = _border_glow.orig.fg or (tg.is_light and 0x9a948a or 0x3e4451)
        local glow_fg = cu.blend_rgb(tg.stops[1], orig_fg, 0.72 + 0.28 * ease)
        pcall(vim.api.nvim_set_hl, 0, "FloatBorder", { fg = glow_fg, bg = _border_glow.orig.bg or "NONE" })
      end

      if st.step >= steps then
        _cancel_open_anim(win, true)
      end
    end)
  )
end

--- Crisp alpha dissolve when closing floating panels or toasts (keeps size fixed, zero jitter).
function M.animate_close_window(win, on_done)
  if not win or not vim.api.nvim_win_is_valid(win) then
    if type(on_done) == "function" then
      pcall(on_done)
    end
    return
  end
  _cancel_open_anim(win, false)
  local uis = vim.api.nvim_list_uis()
  if not uis or #uis == 0 or vim.g._minimal_reloading or not _animations_on() or vim.g.neovide ~= true then
    pcall(vim.api.nvim_win_close, win, true)
    if type(on_done) == "function" then
      pcall(on_done)
    end
    return
  end
  local p = _get_prefs_tbl()
  local mode = p.panelAnimations or "flowing"
  if mode == "off" or p.cursorSmoothness == "instant" then
    pcall(vim.api.nvim_win_close, win, true)
    if type(on_done) == "function" then
      pcall(on_done)
    end
    return
  end
  local uv = vim.uv or vim.loop
  local ok_c, cur_cfg = pcall(vim.api.nvim_win_get_config, win)
  if not uv or not uv.new_timer or not ok_c or type(cur_cfg) ~= "table" or cur_cfg.relative ~= "editor" then
    pcall(vim.api.nvim_win_close, win, true)
    if type(on_done) == "function" then
      pcall(on_done)
    end
    return
  end

  local start_wb = tonumber(vim.wo[win].winblend) or 6
  pcall(function()
    if vim.api.nvim_win_is_valid(win) then
      local c2 = vim.api.nvim_win_get_config(win)
      c2.focusable = false
      pcall(_orig_nvim_win_set_cfg, win, c2)
    end
  end)

  local old_cst = _close_anim_state[win]
  if old_cst then
    _close_anim_state[win] = nil
    if old_cst.timer then
      pcall(old_cst.timer.stop, old_cst.timer)
      pcall(old_cst.timer.close, old_cst.timer)
    end
  end
  local timer = uv.new_timer()
  if not timer then
    pcall(vim.api.nvim_win_close, win, true)
    if type(on_done) == "function" then
      pcall(on_done)
    end
    return
  end
  local cst = { timer = timer, on_done = on_done }
  _close_anim_state[win] = cst

  local steps = 5
  local step = 0
  timer:start(
    16,
    16,
    vim.schedule_wrap(function()
      if _close_anim_state[win] ~= cst then
        pcall(timer.stop, timer)
        pcall(timer.close, timer)
        return
      end
      if not vim.api.nvim_win_is_valid(win) then
        _close_anim_state[win] = nil
        pcall(timer.stop, timer)
        pcall(timer.close, timer)
        if type(on_done) == "function" then
          pcall(on_done)
        end
        return
      end
      step = step + 1
      local t = math.min(1, step / steps)
      local ease = t * t
      pcall(function()
        vim.wo[win].winblend = math.floor(start_wb + (96 - start_wb) * ease + 0.5)
      end)
      if step >= steps then
        _close_anim_state[win] = nil
        pcall(timer.stop, timer)
        pcall(timer.close, timer)
        pcall(vim.api.nvim_win_close, win, true)
        if type(on_done) == "function" then
          pcall(on_done)
        end
      end
    end)
  )
end

--- Subtle theme-accent separator edge gleam when Sidebar opens (no-op in borderless minimal mode).
function M.pulse_sidebar_edge(_win)
  return
end

function M.animate_sidebar_drawer(win, _from_w, to_w, on_done)
  if win and vim.api.nvim_win_is_valid(win) and to_w and to_w >= 4 then
    pcall(vim.api.nvim_win_set_width, win, to_w)
  end
  M.pulse_sidebar_edge(win)
  if type(on_done) == "function" then
    pcall(on_done)
  end
end

function M.animate_win_width(win, from_w, to_w)
  return M.animate_sidebar_drawer(win, from_w, to_w)
end

function M.animate_win_height(win, _from_h, to_h, on_done)
  if win and vim.api.nvim_win_is_valid(win) and to_h then
    pcall(vim.api.nvim_win_set_height, win, to_h)
  end
  if type(on_done) == "function" then
    pcall(on_done)
  end
end

-- Soft fade-in for a window (winblend steps down smoothly at 60fps).
-- Skipped on the editor buffer during reload restore (reload uses its own curtain).
function M.fade_in_window(win, target)
  if not win or not vim.api.nvim_win_is_valid(win) then
    return
  end
  target = target or ((_G.minimal_float_winblend and _G.minimal_float_winblend()) or 6)
  if _open_anim_state[win] then
    return
  end
  if vim.g._minimal_reload_restore then
    pcall(function()
      vim.wo[win].winblend = target
    end)
    return
  end
  local uis = vim.api.nvim_list_uis()
  local p = _get_prefs_tbl()
  if
    not uis
    or #uis == 0
    or not _animations_on()
    or p.panelAnimations == "off"
    or p.cursorSmoothness == "instant"
    or vim.g.neovide ~= true
  then
    pcall(function()
      vim.wo[win].winblend = target
    end)
    return
  end
  local uv = vim.uv or vim.loop
  if not uv or not uv.new_timer then
    return
  end
  local start_blend = 78
  local steps = 6
  local step = 0
  pcall(function()
    vim.wo[win].winblend = start_blend
  end)
  local timer = uv.new_timer()
  if not timer then
    return
  end
  timer:start(
    16,
    16,
    vim.schedule_wrap(function()
      if not vim.api.nvim_win_is_valid(win) then
        pcall(timer.stop, timer)
        pcall(timer.close, timer)
        return
      end
      step = step + 1
      local t = math.min(1, step / steps)
      local ease = 1 - ((1 - t) * (1 - t) * (1 - t))
      pcall(function()
        vim.wo[win].winblend = math.floor(start_blend + (target - start_blend) * ease + 0.5)
      end)
      if step >= steps then
        pcall(timer.stop, timer)
        pcall(timer.close, timer)
      end
    end)
  )
end

-- Install universal open animation hook so every floating menu/panel glides smoothly on open.
local function install_panel_open_anim_hook()
  if vim.g._minimal_panel_anim_hook then
    return
  end
  vim.g._minimal_panel_anim_hook = true

  vim.api.nvim_open_win = function(buf, enter, cfg)
    local is_float = (type(cfg) == "table" and cfg.relative ~= nil and cfg.relative ~= "")
    local no_open_anim = (type(cfg) == "table" and cfg._no_open_anim == true)
    local c = cfg
    if is_float then
      c = vim.tbl_extend("force", {}, cfg)
      -- Borderless application: remove borders/titles from every floating window & panel uniformly.
      c.border = "none"
      c.title = nil
      c.title_pos = nil
      c.footer = nil
      c.footer_pos = nil
      c._no_open_anim = nil
    end
    local win = _orig_nvim_open_win(buf, enter, c)
    if win and vim.api.nvim_win_is_valid(win) and is_float then
      local skip = false
      local is_toast = false
      if buf and vim.api.nvim_buf_is_valid(buf) then
        pcall(function()
          if vim.b[buf].is_spotlight_dimmer or vim.b[buf].is_reload_curtain or vim.b[buf].is_minimal_scrollbar then
            skip = true
          end
          is_toast = (vim.b[buf].is_toast == true)
        end)
      end
      if not skip and not is_toast then
        -- Apply unified theme-exact panel surface bg (NEVER overrides explicit custom winhighlights like dimmers/toasts)
        pcall(function()
          local cur_wh = vim.wo[win].winhighlight
          if cur_wh == "" or cur_wh:find("Normal:NormalFloat", 1, true) then
            vim.wo[win].winhighlight = "Normal:MinimalFloatSurface,NormalFloat:MinimalFloatSurface"
          end
        end)
      end
      if c.relative == "editor" and not skip and (c.focusable ~= false or is_toast) and (c.width or 0) >= 12 and (c.height or 0) >= 1 and not no_open_anim then
        local target_wb = (c.winblend ~= nil) and c.winblend or ((_G.minimal_float_winblend and _G.minimal_float_winblend()) or 6)
        M.animate_open_window(win, c, target_wb)
      end
    end
    return win
  end

  vim.api.nvim_win_set_config = function(win, cfg)
    local c = cfg
    if type(cfg) == "table" and (cfg.border ~= nil or cfg.title ~= nil or cfg.title_pos ~= nil or cfg.footer ~= nil or cfg.footer_pos ~= nil or cfg._no_open_anim ~= nil) then
      c = vim.tbl_extend("force", {}, cfg)
      if c.border ~= nil then
        c.border = "none"
      end
      c.title = nil
      c.title_pos = nil
      c.footer = nil
      c.footer_pos = nil
      c._no_open_anim = nil
    end
    local st = win and _open_anim_state[win] or nil
    if st and not st.stepping and type(c) == "table" then
      if c.row ~= nil or c.col ~= nil or c.width ~= nil or c.height ~= nil then
        st.geo_locked = true
        if c.row ~= nil then
          st.target_row = c.row
        end
        if c.col ~= nil then
          st.target_col = c.col
        end
        if c.width ~= nil then
          st.target_w = c.width
        end
        if c.height ~= nil then
          st.target_h = c.height
        end
      end
    end
    return _orig_nvim_win_set_cfg(win, c)
  end

  local grp = vim.api.nvim_create_augroup("MinimalPanelAnimCleanup", { clear = true })
  vim.api.nvim_create_autocmd("WinClosed", {
    group = grp,
    callback = function(args)
      local w = tonumber(args.match)
      if w and _open_anim_state[w] then
        _cancel_open_anim(w, false)
      end
    end,
  })
  vim.api.nvim_create_autocmd("ColorScheme", {
    group = grp,
    callback = function()
      _border_glow.orig = nil
      _border_glow.owner_win = nil
    end,
  })
end

install_panel_open_anim_hook()

--- Smooth zero-text fade-out before :restart using exact theme Normal bg (zero layout shift).
--- Keeps the veil covering the window while finish_restart tears down splits/sidebars into :restart.
function M.animate_reload_out(on_done)
  if type(on_done) == "function" then
    on_done()
  end
end

local _reload_veil_win = nil
local _reload_veil_fading = false

--- Cover the screen in theme Normal bg BEFORE restore_session builds sidebar/editor/tabs
--- so no half-loaded or shifted frame ever reaches Neovide.
function M.begin_reload_veil()
  local uis = vim.api.nvim_list_uis()
  local p = _get_prefs_tbl()
  if not uis or #uis == 0 or not _animations_on() or p.reloadAnimation == false then
    return
  end
  if _reload_veil_win and vim.api.nvim_win_is_valid(_reload_veil_win) then
    return
  end
  _reload_veil_fading = false
  local w = math.max(20, vim.o.columns or 120)
  local h = math.max(6, vim.o.lines or 40)
  local buf = vim.api.nvim_create_buf(false, true)
  vim.b[buf].is_reload_curtain = true
  vim.bo[buf].buftype = "nofile"
  vim.bo[buf].bufhidden = "wipe"
  vim.bo[buf].modifiable = false

  local ok_w, cwin = pcall(_orig_nvim_open_win, buf, false, {
    relative = "editor",
    row = 0,
    col = 0,
    width = w,
    height = h,
    style = "minimal",
    border = "none",
    focusable = false,
    zindex = 220,
  })
  if not ok_w or not cwin or not vim.api.nvim_win_is_valid(cwin) then
    return
  end
  _reload_veil_win = cwin
  pcall(function()
    vim.wo[cwin].winhighlight = "Normal:Normal"
    vim.wo[cwin].winblend = 0
  end)
  -- Safety timeout so veil can never stay stuck if restore exits early
  vim.defer_fn(function()
    if _reload_veil_win == cwin and not _reload_veil_fading then
      M.end_reload_veil()
    end
  end, 250)
end

--- Smoothly dissolve the veil once Sidebar + Editor + Tabline + Terminal have finished settling.
function M.end_reload_veil()
  local cwin = _reload_veil_win
  if not cwin or not vim.api.nvim_win_is_valid(cwin) or _reload_veil_fading then
    return
  end
  _reload_veil_fading = true

  -- Resize veil to final screen dims cleanly right before fade
  pcall(_orig_nvim_win_set_cfg, cwin, {
    relative = "editor",
    row = 0,
    col = 0,
    width = math.max(20, vim.o.columns or 120),
    height = math.max(6, vim.o.lines or 40),
  })

  local uv = vim.uv or vim.loop
  local timer = uv and uv.new_timer and uv.new_timer()
  if not timer then
    _reload_veil_win = nil
    _reload_veil_fading = false
    pcall(vim.api.nvim_win_close, cwin, true)
    return
  end

  local steps = 2
  local step = 0
  timer:start(
    6,
    6,
    vim.schedule_wrap(function()
      step = step + 1
      local t = math.min(1, step / steps)
      local inv = 1 - t
      local ease = 1 - (inv * inv * inv * inv) -- smooth quartic ease-out matching editor fade_in_window
      if vim.api.nvim_win_is_valid(cwin) then
        pcall(function()
          vim.wo[cwin].winblend = math.floor(100 * ease + 0.5)
        end)
      end
      if step >= steps then
        pcall(timer.stop, timer)
        pcall(timer.close, timer)
        if _reload_veil_win == cwin then
          _reload_veil_win = nil
          _reload_veil_fading = false
        end
        if vim.api.nvim_win_is_valid(cwin) then
          pcall(vim.api.nvim_win_close, cwin, true)
        end
        if _G.update_sidebar_focus_visuals then
          local cw = vim.api.nvim_get_current_win()
          local cb = (cw and vim.api.nvim_win_is_valid(cw)) and vim.api.nvim_win_get_buf(cw) or nil
          pcall(_G.update_sidebar_focus_visuals, cb and vim.api.nvim_buf_is_valid(cb) and vim.bo[cb].filetype == "NvimTree", true)
        end
      end
    end)
  )
end

function M.animate_reload_in()
  M.begin_reload_veil()
  vim.schedule(M.end_reload_veil)
end

--- Refresh theme accent highlights used by floating panels & keybinding pickers.
function M.apply_float_gradient_hls()
  local cu = require("minimal_core_utils")
  local tg = cu.get_theme_gradient(6)
  pcall(vim.api.nvim_set_hl, 0, "MinimalFloatBorderFocused", { link = "FloatBorder" })
  pcall(vim.api.nvim_set_hl, 0, "FolderPickerSearch", { fg = tg.stops[1], bold = true })
  pcall(vim.api.nvim_set_hl, 0, "KeybindKey", { fg = tg.stops[3], bold = true })
  pcall(vim.api.nvim_set_hl, 0, "KeybindCatHeader", { fg = tg.stops[1], bold = true })
end

--- Return plain title string so panels use calm single-tone FloatTitle highlights.
function M.gradient_title(title_str)
  return title_str
end

function M.open_float(opts)
  opts = opts or {}
  if vim.g._minimal_reload_restore then
    opts.animate = false
  end
  local chrome = get_chrome()
  local ui_state = get_ui_state()
  local core_utils = require("minimal_core_utils")
  local ed = opts.editor_win or core_utils.find_editor_win() or vim.api.nvim_get_current_win()
  local ui = vim.api.nvim_list_uis()[1] or { width = vim.o.columns or 120, height = vim.o.lines or 40 }
  local width = math.min(opts.max_w or 88, math.max(opts.min_w or 36, math.floor(ui.width * (opts.w_ratio or 0.62))))
  if opts.width then
    width = math.min(opts.width, math.max(24, ui.width - 4))
  end
  if width > ui.width - 4 then
    width = math.max(24, ui.width - 4)
  end

  local height = math.min(opts.max_h or 24, math.max(opts.min_h or 4, math.floor(ui.height * (opts.h_ratio or 0.60))))
  if opts.height then
    height = math.min(opts.height, math.max(1, ui.height - 4))
  end
  if height > ui.height - 4 then
    height = math.max(1, ui.height - 4)
  end

  local row = opts.row or math.max(1, math.floor((ui.height - height) / (opts.y_div or 2.5)))
  local col = opts.col or math.max(1, math.floor((ui.width - width) / 2))

  local buf = vim.api.nvim_create_buf(false, true)
  vim.b[buf].is_picker = true
  vim.bo[buf].buftype = "nofile"
  vim.bo[buf].bufhidden = "wipe"
  vim.bo[buf].undolevels = -1

  M.apply_float_gradient_hls()
  local win_title = opts.title or ""
  local has_title = (type(opts.title) == "string" and opts.title ~= "")
    or (type(opts.title) == "table" and #opts.title > 0)
  local win = vim.api.nvim_open_win(buf, true, {
    relative = "editor",
    row = row,
    col = col,
    width = width,
    height = height,
    style = "minimal",
    border = "none",
    zindex = opts.zindex or 55,
  })

  vim.cmd("stopinsert")
  vim.wo[win].number = false
  vim.wo[win].relativenumber = false
  vim.wo[win].signcolumn = "no"
  vim.wo[win].foldcolumn = "0"
  vim.wo[win].cursorline = false
  vim.wo[win].wrap = false
  vim.wo[win].list = false
  vim.wo[win].spell = false
  vim.wo[win].winhighlight = "Normal:MinimalFloatSurface,NormalFloat:MinimalFloatSurface"
  local style_fn = chrome.style_minimal_float_win or _G.style_minimal_float_win
  local default_wb = (_G.minimal_float_winblend and _G.minimal_float_winblend()) or 6
  local target_wb = opts.winblend ~= nil and opts.winblend or default_wb
  if style_fn then
    style_fn(win, { winblend = target_wb, animate = opts.animate })
  else
    pcall(function()
      vim.wo[win].winblend = target_wb
    end)
  end
  if opts.animate == false then
    _cancel_open_anim(win, true)
    pcall(function()
      vim.wo[win].winblend = target_wb
    end)
  else
    M.fade_in_window(win, target_wb)
  end

  local partner_win = opts.partner_win
  local closed = false
  local function close_fn()
    if closed then
      return
    end
    closed = true
    if opts.on_close then
      pcall(opts.on_close)
    end
    local ui_state = get_ui_state()
    if ui_state.clear_active_menu then
      ui_state.clear_active_menu(close_fn)
    end
    if ui_state.restore_picker_cursor then
      pcall(ui_state.restore_picker_cursor)
    end
    if not opts.skip_focus_restore then
      M.restore_editor_focus(ed)
    end
    if win and vim.api.nvim_win_is_valid(win) then
      if opts.animate == false then
        pcall(vim.api.nvim_win_close, win, true)
      else
        M.animate_close_window(win)
      end
    end
  end

  local ui_state = get_ui_state()
  if ui_state.register_active_menu then
    ui_state.register_active_menu(close_fn, win)
  end
  if not opts.show_cursor and ui_state.set_picker_cursor then
    pcall(ui_state.set_picker_cursor, "MenuCursorHidden")
  end
  core_utils.safe_autocmd("WinLeave", {
    buffer = buf,
    callback = function()
      vim.schedule(function()
        if closed then
          return
        end
        local cur = vim.api.nvim_get_current_win()
        if cur == win or (partner_win and vim.api.nvim_win_is_valid(partner_win) and cur == partner_win) then
          return
        end
        close_fn()
      end)
    end,
  })

  return {
    buf = buf,
    win = win,
    width = width,
    height = height,
    ed = ed,
    set_partner_win = function(pw)
      partner_win = pw
    end,
    is_closed = function()
      return closed
    end,
    close = close_fn,
  }
end

-- Minimal floating modal confirmation dialog (replaces blocking vim.fn.confirm prompts)
function M.confirm(opts, on_choice)
  opts = opts or {}
  local title = opts.title or "Confirm"
  local msg = opts.message or "Are you sure?"
  local choices = opts.choices
    or {
      { label = "Yes", key = "y", hl = "DiagnosticWarn" },
      { label = "No", key = "n", hl = "Comment" },
    }
  local sel = opts.default_idx or #choices
  local msg_lines = vim.split(msg, "\n", { plain = true })
  local max_msg_w = 0
  for _, l in ipairs(msg_lines) do
    max_msg_w = math.max(max_msg_w, vim.fn.strdisplaywidth(l))
  end

  local btn_w = 0
  for _, ch in ipairs(choices) do
    btn_w = btn_w + vim.fn.strdisplaywidth(ch.label) + 8
  end
  local ui = vim.api.nvim_list_uis()[1] or { width = vim.o.columns or 120, height = vim.o.lines or 40 }
  local width = math.min(math.max(36, max_msg_w + 6, btn_w + 6), math.max(32, ui.width - 6))
  local height = #msg_lines + 3

  local f = M.open_float({
    width = width,
    height = height,
    title = " " .. title .. " ",
    zindex = 65,
  })
  local btn_spans = {}
  local decided = false

  local function finish(idx)
    if decided then
      return
    end
    decided = true
    local chosen = idx and choices[idx] or nil
    f.close()
    if on_choice then
      vim.schedule(function()
        pcall(on_choice, idx, chosen)
      end)
    end
  end

  local function render()
    if f.is_closed() or not vim.api.nvim_buf_is_valid(f.buf) then
      return
    end
    local lines = {}
    local spans = {}
    for _, ml in ipairs(msg_lines) do
      local txt = "  " .. ml
      table.insert(lines, txt)
      table.insert(spans, { #lines, 0, #txt, "Normal" })
    end
    table.insert(lines, "")

    local row_txt = "  "
    btn_spans = {}
    for i, ch in ipairs(choices) do
      local pill = (i == sel) and (" " .. ch.label .. " ") or (" " .. ch.label .. " ")
      local s_col = #row_txt
      row_txt = row_txt .. pill
      local e_col = #row_txt
      table.insert(btn_spans, { idx = i, s_col = s_col, e_col = e_col })
      table.insert(spans, { #lines + 1, s_col, e_col, (i == sel) and "FolderPickerSelected" or (ch.hl or "Comment") })
      if i < #choices then
        row_txt = row_txt .. "  "
      end
    end
    table.insert(lines, row_txt)

    vim.bo[f.buf].modifiable = true
    vim.api.nvim_buf_set_lines(f.buf, 0, -1, false, lines)
    vim.bo[f.buf].modifiable = false

    local ns = vim.api.nvim_create_namespace("MinimalModalConfirm")
    vim.api.nvim_buf_clear_namespace(f.buf, ns, 0, -1)
    for _, sp in ipairs(spans) do
      pcall(vim.api.nvim_buf_add_highlight, f.buf, ns, sp[4], sp[1] - 1, sp[2], sp[3])
    end
  end

  local modes = { "n", "i", "s", "v" }
  vim.keymap.set(modes, "<Left>", function()
    sel = ((sel - 2) % #choices) + 1
    render()
  end, { buffer = f.buf, nowait = true })
  vim.keymap.set(modes, "<Right>", function()
    sel = (sel % #choices) + 1
    render()
  end, { buffer = f.buf, nowait = true })
  vim.keymap.set(modes, "<Tab>", function()
    sel = (sel % #choices) + 1
    render()
  end, { buffer = f.buf, nowait = true })
  vim.keymap.set(modes, "<S-Tab>", function()
    sel = ((sel - 2) % #choices) + 1
    render()
  end, { buffer = f.buf, nowait = true })
  vim.keymap.set(modes, "<CR>", function()
    finish(sel)
  end, { buffer = f.buf, nowait = true })
  vim.keymap.set(modes, "<Esc>", function()
    finish(nil)
  end, { buffer = f.buf, nowait = true })
  vim.keymap.set(modes, "<C-c>", function()
    finish(nil)
  end, { buffer = f.buf, nowait = true })

  for i, ch in ipairs(choices) do
    if ch.key and #ch.key == 1 then
      vim.keymap.set(modes, ch.key:lower(), function()
        finish(i)
      end, { buffer = f.buf, nowait = true })
      vim.keymap.set(modes, ch.key:upper(), function()
        finish(i)
      end, { buffer = f.buf, nowait = true })
    end
    vim.keymap.set(modes, tostring(i), function()
      finish(i)
    end, { buffer = f.buf, nowait = true })
  end

  vim.keymap.set(modes, "<LeftMouse>", function()
    local ok_m, mp = pcall(vim.fn.getmousepos)
    if not ok_m or not mp then
      return
    end
    if mp.winid ~= f.win then
      finish(nil)
      return
    end
    local col0 = math.max(0, (mp.column or 1) - 1)
    if mp.line == #msg_lines + 2 then
      for _, bs in ipairs(btn_spans) do
        if col0 >= bs.s_col and col0 < bs.e_col then
          finish(bs.idx)
          return
        end
      end
    end
  end, { buffer = f.buf, nowait = true })

  render()
  return {
    buf = f.buf,
    win = f.win,
    choose = finish,
    close = function()
      finish(nil)
    end,
  }
end

-- Floating single-line input prompt (overrides vim.ui.input so cmdheight=0 stays clean)
function M.ui_input(opts, on_confirm)
  opts = opts or {}
  local prompt = vim.trim(tostring(opts.prompt or "Input"))
  if prompt:sub(-1) == ":" then
    prompt = prompt:sub(1, -2)
  end
  if prompt == "" then
    prompt = "Input"
  end

  local width = math.min(58, math.max(36, #prompt + 24))
  local f = M.open_float({
    width = width,
    height = 1,
    title = " " .. prompt .. " ",
    zindex = 65,
  })

  local sb
  local confirmed = false
  local function submit(val)
    if confirmed then
      return
    end
    confirmed = true
    f.close()
    if on_confirm then
      vim.schedule(function()
        pcall(on_confirm, val)
      end)
    end
  end

  local function render()
    if f.is_closed() or not vim.api.nvim_buf_is_valid(f.buf) then
      return
    end
    local disp = sb.get_display_line("  / ", "")
    vim.bo[f.buf].modifiable = true
    vim.api.nvim_buf_set_lines(f.buf, 0, -1, false, { disp })
    vim.bo[f.buf].modifiable = false
    local ns = vim.api.nvim_create_namespace("MinimalUIInput")
    vim.api.nvim_buf_clear_namespace(f.buf, ns, 0, -1)
    pcall(vim.api.nvim_buf_add_highlight, f.buf, ns, "FolderPickerSearch", 0, 0, 4)
  end

  sb = get_pickers().make_searchbar(tostring(opts.default or ""), render)
  get_pickers().bind_searchbar_keys(f.buf, sb)

  local modes = { "n", "i", "s", "v" }
  vim.keymap.set(modes, "<CR>", function()
    submit(sb.get_text())
  end, { buffer = f.buf, nowait = true })
  vim.keymap.set(modes, "<Esc>", function()
    submit(nil)
  end, { buffer = f.buf, nowait = true })
  vim.keymap.set(modes, "<C-c>", function()
    submit(nil)
  end, { buffer = f.buf, nowait = true })

  render()
  return {
    buf = f.buf,
    win = f.win,
    set_text = function(t)
      sb.set_text(t)
    end,
    submit = function()
      submit(sb.get_text())
    end,
    cancel = function()
      submit(nil)
    end,
  }
end

-- Floating searchable selector (overrides vim.ui.select)
function M.ui_select(items, opts, on_choice)
  items = items or {}
  opts = opts or {}
  if #items == 0 then
    if on_choice then
      pcall(on_choice, nil, nil)
    end
    return
  end

  local fmt = opts.format_item or tostring
  local formatted = {}
  local max_len = 38
  for idx, item in ipairs(items) do
    local label = tostring(fmt(item))
    max_len = math.max(max_len, vim.fn.strdisplaywidth(label) + 10)
    table.insert(formatted, { idx = idx, item = item, label = label })
  end

  local title = vim.trim(tostring(opts.prompt or "Select"))
  if title:sub(-1) == ":" then
    title = title:sub(1, -2)
  end
  if title == "" then
    title = "Select"
  end

  local width = math.min(68, math.max(38, max_len + 2))
  local height = math.min(16, #formatted + 2)
  local f = M.open_float({
    width = width,
    height = height,
    title = " " .. title .. " ",
    zindex = 62,
  })

  local sb
  local filtered = {}
  local sel = 1
  local scroll_top = 1
  local list_slots = math.max(1, height - 2)
  local row_map = {}
  local chosen = false

  local function finish(pick)
    if chosen then
      return
    end
    chosen = true
    f.close()
    if on_choice then
      vim.schedule(function()
        if pick then
          pcall(on_choice, pick.item, pick.idx)
        else
          pcall(on_choice, nil, nil)
        end
      end)
    end
  end

  local function refilter()
    local q = sb and sb.text:lower() or ""
    filtered = {}
    for _, it in ipairs(formatted) do
      if q == "" or it.label:lower():find(q, 1, true) then
        table.insert(filtered, it)
      end
    end
    sel = 1
    scroll_top = 1
  end

  local function render()
    if f.is_closed() or not vim.api.nvim_buf_is_valid(f.buf) then
      return
    end
    if #filtered > 0 then
      sel = math.max(1, math.min(#filtered, sel))
      if sel < scroll_top then
        scroll_top = sel
      end
      if sel > scroll_top + list_slots - 1 then
        scroll_top = sel - list_slots + 1
      end
    end

    local sline = sb.get_display_line("  / ", "Filter...")
    local lines = { sline, "" }
    local spans = {
      { 1, 0, 4, "FolderPickerSearch" },
    }
    if sb.text == "" then
      table.insert(spans, { 1, 4, #sline, "Comment" })
    end
    row_map = {}

    if #filtered == 0 then
      table.insert(lines, "   No matches")
      table.insert(spans, { #lines, 0, -1, "Comment" })
    else
      local last_i = math.min(#filtered, scroll_top + list_slots - 1)
      for i = scroll_top, last_i do
        local is_sel = (i == sel)
        local pfx = "   "
        local line = pfx .. filtered[i].label
        if vim.fn.strdisplaywidth(line) > width - 2 then
          line = vim.fn.strcharpart(line, 0, width - 5) .. "..."
        end
        table.insert(lines, line)
        row_map[#lines] = i
        if is_sel then
          table.insert(spans, { #lines, 0, #line, "FolderPickerSelected" })
        end
      end
    end

    vim.bo[f.buf].modifiable = true
    vim.api.nvim_buf_set_lines(f.buf, 0, -1, false, lines)
    vim.bo[f.buf].modifiable = false

    local ns = vim.api.nvim_create_namespace("MinimalUISelect")
    vim.api.nvim_buf_clear_namespace(f.buf, ns, 0, -1)
    for _, sp in ipairs(spans) do
      pcall(vim.api.nvim_buf_add_highlight, f.buf, ns, sp[4], sp[1] - 1, sp[2], sp[3])
    end
  end

  sb = get_pickers().make_searchbar("", function()
    refilter()
    render()
  end)
  get_pickers().bind_searchbar_keys(f.buf, sb)

  local function step(delta)
    if #filtered > 0 then
      sel = ((sel - 1 + delta) % #filtered) + 1
      render()
    end
  end

  local modes = { "n", "i", "s", "v" }
  vim.keymap.set(modes, "<Up>", function()
    step(-1)
  end, { buffer = f.buf, nowait = true })
  vim.keymap.set(modes, "<Down>", function()
    step(1)
  end, { buffer = f.buf, nowait = true })
  vim.keymap.set(modes, "<C-p>", function()
    step(-1)
  end, { buffer = f.buf, nowait = true })
  vim.keymap.set(modes, "<C-n>", function()
    step(1)
  end, { buffer = f.buf, nowait = true })
  vim.keymap.set(modes, "<ScrollWheelUp>", function()
    step(-1)
  end, { buffer = f.buf, nowait = true })
  vim.keymap.set(modes, "<ScrollWheelDown>", function()
    step(1)
  end, { buffer = f.buf, nowait = true })
  vim.keymap.set(modes, "<ScrollWheelLeft>", "<nop>", { buffer = f.buf, nowait = true })
  vim.keymap.set(modes, "<ScrollWheelRight>", "<nop>", { buffer = f.buf, nowait = true })
  vim.keymap.set(modes, "<CR>", function()
    finish(filtered[sel])
  end, { buffer = f.buf, nowait = true })
  vim.keymap.set(modes, "<Esc>", function()
    finish(nil)
  end, { buffer = f.buf, nowait = true })
  vim.keymap.set(modes, "<C-c>", function()
    finish(nil)
  end, { buffer = f.buf, nowait = true })
  vim.keymap.set(modes, "<LeftMouse>", function()
    local ok_m, mp = pcall(vim.fn.getmousepos)
    if ok_m and mp and mp.winid == f.win then
      if row_map[mp.line] then
        sel = row_map[mp.line]
        finish(filtered[sel])
      end
    else
      finish(nil)
    end
  end, { buffer = f.buf, nowait = true })

  refilter()
  render()
end

local toast_win = nil
local toast_buf = nil
local toast_timer = (vim.uv or vim.loop).new_timer()
local toast_ns = vim.api.nvim_create_namespace("MinimalToast")
local toast_close_cb = nil

local function close_toast()
  if toast_timer then
    pcall(toast_timer.stop, toast_timer)
  end
  local cw = toast_win
  local cb = toast_buf
  toast_win = nil
  toast_buf = nil
  local function wipe_buf()
    if cb and vim.api.nvim_buf_is_valid(cb) then
      pcall(vim.api.nvim_buf_delete, cb, { force = true })
    end
  end
  if cw and vim.api.nvim_win_is_valid(cw) then
    M.animate_close_window(cw, wipe_buf)
  else
    wipe_buf()
  end
end

-- Split one toast message into short lines that fit the box.
-- Each line is at most max_w - 4 display columns (icon + spaces included).
local function toast_wrap(text, max_w)
  local clean = tostring(text or ""):gsub("%s+", " "):gsub("^%s+", ""):gsub("%s+$", "")
  if clean == "" then
    return { "" }
  end
  local limit = math.max(12, max_w - 4)
  local lines = {}
  local cur = ""
  for w0 in clean:gmatch("%S+") do
    local word = w0
    local w = vim.fn.strdisplaywidth(word)
    if w > limit then
      if cur ~= "" then
        lines[#lines + 1] = cur
        cur = ""
      end
      while vim.fn.strdisplaywidth(word) > limit do
        local part = vim.fn.strcharpart(word, 0, limit)
        lines[#lines + 1] = part
        word = vim.fn.strcharpart(word, vim.fn.strchars(part))
      end
      cur = word
    elseif cur == "" then
      cur = word
    elseif vim.fn.strdisplaywidth(cur) + 1 + w <= limit then
      cur = cur .. " " .. word
    else
      lines[#lines + 1] = cur
      cur = word
    end
  end
  if cur ~= "" then
    lines[#lines + 1] = cur
  end
  if #lines == 0 then
    lines = { clean }
  end
  return lines
end

function M.notify(msg, level, _opts)
  local lv = level or vim.log.levels.INFO
  local text = shorten_msg(msg)
  if text == "" then
    return
  end
  local uis = vim.api.nvim_list_uis()
  if not uis or #uis == 0 then
    return
  end

  local ui = uis[1]
  local icon = ""
  local icon_hl = "DiagnosticOk"
  local timeout_ms = 2600
  if lv == vim.log.levels.ERROR then
    icon = "x "
    icon_hl = "DiagnosticError"
    timeout_ms = 4200
  elseif lv == vim.log.levels.WARN then
    icon = "! "
    icon_hl = "DiagnosticWarn"
    timeout_ms = 3400
  end
  if type(_opts) == "table" and tonumber(_opts.timeout) then
    timeout_ms = math.max(400, tonumber(_opts.timeout))
  end

  -- Box width: wide enough for short lines, never wider than the screen.
  -- Message lines wrap into this width. Nothing is cut with "...".
  local screen_w = ui.width or 100
  local max_w = math.max(24, math.min(56, screen_w - 6))
  local wrapped = toast_wrap(text, max_w)
  local display_lines = {}
  local content_w = 0
  for i, line in ipairs(wrapped) do
    local disp
    if i == 1 then
      disp = " " .. icon .. line .. " "
    else
      disp = " " .. string.rep(" ", #icon) .. line .. " "
    end
    display_lines[#display_lines + 1] = disp
    content_w = math.max(content_w, vim.fn.strdisplaywidth(disp))
  end
  -- Longer text gets a little more time so it can be read.
  if #display_lines > 2 then
    timeout_ms = math.max(timeout_ms, 1200 + #display_lines * 900)
  end

  local width = math.max(18, math.min(max_w, content_w + 2))
  local height = math.max(1, #display_lines)
  local row = math.max(1, (ui.height or 30) - height - 2)
  local col = math.max(1, screen_w - width - 2)

  vim.schedule(function()
    if vim.g.minimal_is_quitting then
      return
    end
    if not toast_buf or not vim.api.nvim_buf_is_valid(toast_buf) then
      toast_buf = vim.api.nvim_create_buf(false, true)
      vim.b[toast_buf].is_picker = true
      vim.bo[toast_buf].buftype = "nofile"
      vim.bo[toast_buf].bufhidden = "wipe"
      vim.bo[toast_buf].undolevels = -1
      vim.b[toast_buf].is_toast = true
    end
    vim.bo[toast_buf].modifiable = true
    pcall(vim.api.nvim_buf_set_lines, toast_buf, 0, -1, false, display_lines)
    vim.bo[toast_buf].modifiable = false

    vim.api.nvim_buf_clear_namespace(toast_buf, toast_ns, 0, -1)
    if #icon > 0 then
      pcall(vim.api.nvim_buf_add_highlight, toast_buf, toast_ns, icon_hl, 0, 1, 1 + #icon)
    end

    local win_cfg = {
      relative = "editor",
      row = row,
      col = col,
      width = width,
      height = height,
      style = "minimal",
      border = "rounded",
      focusable = false,
      zindex = 95,
    }
    if toast_win and vim.api.nvim_win_is_valid(toast_win) then
      pcall(vim.api.nvim_win_set_config, toast_win, win_cfg)
    else
      local ok_w, w = pcall(vim.api.nvim_open_win, toast_buf, false, win_cfg)
      if ok_w and w and vim.api.nvim_win_is_valid(w) then
        toast_win = w
        vim.wo[w].winhighlight = "Normal:NormalFloat,FloatBorder:FloatBorder"
        pcall(function()
          vim.wo[w].wrap = true
        end)
        local chrome = get_chrome()
        local style_fn = chrome.style_minimal_float_win or _G.style_minimal_float_win
        local toast_wb = (_G.minimal_float_winblend and _G.minimal_float_winblend()) or 8
        if style_fn then
          style_fn(w, { winblend = toast_wb })
        else
          pcall(function()
            vim.wo[w].winblend = toast_wb
          end)
        end
      end
    end

    if toast_timer then
      if not toast_close_cb then
        toast_close_cb = vim.schedule_wrap(close_toast)
      end
      pcall(toast_timer.stop, toast_timer)
      pcall(toast_timer.start, toast_timer, timeout_ms, 0, toast_close_cb)
    end
  end)
end

function M.install_vim_ui()
  if vim.g._minimal_vim_ui_installed then
    return
  end
  vim.g._minimal_vim_ui_installed = true
  -- Intercept error messages to filter the noisy URL-search E486.
  local orig_err_writeln = vim.api.nvim_err_writeln
  vim.api.nvim_err_writeln = function(msg)
    if type(msg) == "string" and msg:match("No matches found with pattern") then
      return -- swallow
    end
    if type(msg) == "string" then
      msg = shorten_msg(msg)
    end
    return orig_err_writeln(msg)
  end

  -- Also intercept nvim_echo (used by newer Neovim for messages)
  local orig_echo = vim.api.nvim_echo
  vim.api.nvim_echo = function(chunks, history, opts)
    if type(chunks) == "table" then
      for _, chunk in ipairs(chunks) do
        if
          type(chunk) == "table"
          and type(chunk[1]) == "string"
          and chunk[1]:match("No matches found with pattern")
        then
          return -- swallow
        end
      end
    end
    return orig_echo(chunks, history, opts or {}) -- never forward nil opts (native 2-arg calls)
  end

  -- Suppress noisy "No matches found" (E486) from vim.ui.open / _get_urls' URL search
  -- (e.g. when opening a non-URL path from nvim-tree's system-open or gx).
  local orig_ui_open = vim.ui.open
  vim.ui.open = function(target, opts)
    local ok, err = pcall(orig_ui_open, target, opts)
    if not ok then
      local msg = tostring(err or "")
      if not msg:match("No matches found") then
        vim.notify(msg, vim.log.levels.ERROR)
      end
      return false, err
    end
    return ok, err
  end

  if vim.ui._get_urls then
    local orig_get_urls = vim.ui._get_urls
    vim.ui._get_urls = function(...)
      local ok, res = pcall(orig_get_urls, ...)
      if not ok then
        local msg = tostring(res or "")
        if not msg:match("No matches found") then
          vim.notify(msg, vim.log.levels.ERROR)
        end
        return {}
      end
      return res
    end
  end

  vim.ui.input = function(opts, on_confirm)
    return M.ui_input(opts, on_confirm)
  end
  vim.ui.select = function(items, opts, on_choice)
    return M.ui_select(items, opts, on_choice)
  end
  vim.notify = function(msg, level, opts)
    return M.notify(msg, level, opts)
  end

  -- Replace built-in PopUp.Inspect (which flashes colored output into cmdheight=0
  -- and immediately disappears) with a clean borderless floating inspector card.
  pcall(function()
    M.show_inspect_float = function()
      local buf = vim.api.nvim_get_current_buf()
      local pos = vim.api.nvim_win_get_cursor(0)
      local row0, col0 = pos[1] - 1, pos[2]
      local ok, info = pcall(vim.inspect_pos, buf, row0, col0)
      if not ok or type(info) ~= "table" then
        M.notify("Nothing to inspect here", vim.log.levels.INFO)
        return
      end

      local lines = { "" }
      local spans = {}
      local function add_section(title, items)
        if not items or #items == 0 then return end
        lines[#lines + 1] = "  " .. title
        spans[#spans + 1] = { #lines - 1, 2, 2 + #title, "MinimalMenuSection" }
        for _, txt in ipairs(items) do
          lines[#lines + 1] = "    " .. txt
          spans[#spans + 1] = { #lines - 1, 4, 4 + #txt, "Normal" }
        end
        lines[#lines + 1] = ""
      end

      local ts_items = {}
      for _, it in ipairs(info.treesitter or {}) do
        local grp = it.hl_group or ""
        local lnk = (it.hl_group_link and it.hl_group_link ~= grp) and ("  →  " .. it.hl_group_link) or ""
        local lang = it.lang and ("  (" .. it.lang .. ")") or ""
        ts_items[#ts_items + 1] = grp .. lnk .. lang
      end
      add_section("Treesitter", ts_items)

      local syn_items = {}
      for _, it in ipairs(info.syntax or {}) do
        local grp = it.hl_group or ""
        local lnk = (it.hl_group_link and it.hl_group_link ~= grp) and ("  →  " .. it.hl_group_link) or ""
        syn_items[#syn_items + 1] = grp .. lnk
      end
      add_section("Syntax", syn_items)

      local sem_items = {}
      for _, it in ipairs(info.semantic_tokens or {}) do
        local grp = (it.opts and it.opts.hl_group) or ""
        if grp ~= "" then
          sem_items[#sem_items + 1] = grp
        end
      end
      add_section("Semantic Tokens", sem_items)

      local ext_items = {}
      for _, it in ipairs(info.extmarks or {}) do
        local grp = (it.opts and it.opts.hl_group) or ""
        if grp ~= "" then
          ext_items[#ext_items + 1] = grp
        end
      end
      add_section("Extmarks", ext_items)

      if #lines <= 1 then
        lines[#lines + 1] = "  No highlight or token under cursor"
        spans[#spans + 1] = { #lines - 1, 2, #lines[#lines], "Comment" }
        lines[#lines + 1] = ""
      end

      local max_w = 28
      for _, l in ipairs(lines) do
        max_w = math.max(max_w, vim.fn.strdisplaywidth(l) + 2)
      end
      local ui = vim.api.nvim_list_uis()[1] or { width = vim.o.columns or 120, height = vim.o.lines or 36 }
      local w = math.min(max_w, math.max(28, (ui.width or 120) - 8))
      local h = math.min(#lines, math.max(3, (ui.height or 36) - 6))

      local fbuf = vim.api.nvim_create_buf(false, true)
      vim.b[fbuf].is_picker = true
      vim.bo[fbuf].buftype = "nofile"
      vim.bo[fbuf].bufhidden = "wipe"
      vim.bo[fbuf].swapfile = false
      vim.api.nvim_buf_set_lines(fbuf, 0, -1, false, lines)
      vim.bo[fbuf].modifiable = false

      local fwin = vim.api.nvim_open_win(fbuf, true, {
        relative = "cursor",
        row = 1,
        col = 0,
        width = w,
        height = h,
        style = "minimal",
        border = "none",
        zindex = 70,
      })
      vim.wo[fwin].wrap = false
      vim.wo[fwin].cursorline = false
      vim.wo[fwin].winhighlight = "Normal:MinimalFloatSurface,NormalFloat:MinimalFloatSurface"
      local ns = vim.api.nvim_create_namespace("MinimalInspectFloat")
      for _, sp in ipairs(spans) do
        pcall(vim.api.nvim_buf_add_highlight, fbuf, ns, sp[4], sp[1], sp[2], sp[3])
      end

      local closed = false
      local ui_state = get_ui_state()
      local function close_fn()
        if closed then return end
        closed = true
        if ui_state.clear_active_menu then ui_state.clear_active_menu(close_fn) end
        if fwin and vim.api.nvim_win_is_valid(fwin) then
          pcall(vim.api.nvim_win_close, fwin, true)
        end
      end
      if ui_state.register_active_menu then
        ui_state.register_active_menu(close_fn, fwin)
      end
      for _, k in ipairs({ "<Esc>", "q", "<CR>", "<C-c>" }) do
        vim.keymap.set({ "n", "i", "v", "s" }, k, close_fn, { buffer = fbuf, nowait = true, silent = true })
      end
      vim.api.nvim_create_autocmd({ "BufLeave", "WinLeave" }, {
        buffer = fbuf,
        once = true,
        callback = close_fn,
      })
    end

    pcall(vim.cmd, "silent! aunmenu PopUp.Inspect")
    pcall(vim.cmd, "anoremenu 500.20 PopUp.Inspect <Cmd>lua require('minimal_ui').show_inspect_float()<CR>")
  end)
end

return M
