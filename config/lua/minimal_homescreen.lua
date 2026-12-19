-- =============================================================================
-- MINIMAL CODE EDITOR - WELCOME HOMESCREEN
-- =============================================================================
local M = {}
if _G._minimal_homescreen_loaded and type(_G._minimal_homescreen_module) == "table" then
  return _G._minimal_homescreen_module
end
_G._minimal_homescreen_loaded = true
_G._minimal_homescreen_module = M

local core_utils = require("minimal_core_utils")
local minimal_terminal = require("minimal_terminal")
local ui_state = require("minimal_ui_state")
local minimal_themes = require("minimal_themes")
local minimal_panels = require("minimal_panels")
local minimal_prefs = require("minimal_prefs")

local find_editor_win = core_utils.find_editor_win
local safe_autocmd = core_utils.safe_autocmd

-- Lazy requires to avoid circular dependency (core → chrome → homescreen → pickers/keys → chrome)
local function get_pickers()
  return require("minimal_pickers")
end
local function get_chrome()
  return require("minimal_chrome")
end
local function get_keys()
  return require("minimal_keys")
end

M.Homescreen = {}
local Homescreen = M.Homescreen

Homescreen.buf = nil
Homescreen.active_idx = 1
Homescreen.recent_files = {}
Homescreen.recent_projects = {}
Homescreen.row_action_map = {}
Homescreen.row_recent_map = {}
Homescreen.hitboxes = {}
Homescreen.selectable_items = {}
Homescreen.hover_id = nil
Homescreen.session_info = { ok = false, count = 0 }

local _git_footer_cache = {}
local _git_footer_inflight = {}
local function get_home_git_summary(cwd)
  if not cwd or cwd == "" or vim.fn.isdirectory(cwd) ~= 1 then
    return nil
  end
  local hit = _git_footer_cache[cwd]
  local now = os.time()
  if hit and (now - (hit.t or 0)) < 5 then
    return hit
  end
  if vim.system and not _git_footer_inflight[cwd] then
    _git_footer_inflight[cwd] = true
    vim.system({ "git", "-C", cwd, "status", "--porcelain=v1", "-b" }, { text = true }, function(res)
      _git_footer_inflight[cwd] = nil
      local info = { is_git = false, branch = "", changed = 0, t = os.time() }
      if res.code == 0 and res.stdout then
        info.is_git = true
        local lines = vim.split(vim.trim(res.stdout), "\n", { plain = true })
        local hdr = lines[1] or ""
        local br = hdr:match("^##%s+No commits yet on%s+([^%.%s]+)") or hdr:match("^##%s+([^%.%s]+)")
        info.branch = br or "HEAD"
        local cnt = 0
        for i = 2, #lines do
          if lines[i] and lines[i] ~= "" then
            cnt = cnt + 1
          end
        end
        info.changed = cnt
      end
      _git_footer_cache[cwd] = info
      vim.schedule(function()
        if Homescreen.buf and vim.api.nvim_buf_is_valid(Homescreen.buf) then
          for _, w in ipairs(vim.api.nvim_list_wins()) do
            if vim.api.nvim_win_is_valid(w) and vim.api.nvim_win_get_buf(w) == Homescreen.buf then
              pcall(Homescreen.render)
              break
            end
          end
        end
      end)
    end)
  end
  return hit
end

local banner_lines = {
  "  ▄██████▄  ▄██████▄  ▄██████▄   ▄██████▄   ▄██████▄  ",
  " ███    ███ ███    ███ ███    ███ ███    ███ ███    ███ ",
  " ███    ███ ███    ███ ███    ███ ███    ███ ███    ███ ",
  " ███    ███ ███    ███ ███    ███ ███    ███ ███    ███ ",
  " ███    ███ ███    ███ ███    ███ ███    ███ ███    ███ ",
  " ▀██████▀   ▀██████▀   ▀██████▀   ▀██████▀   ▀██████▀  ",
}

local home_actions = {
  {
    key = "n",
    label = "New File",
    hint = "Ctrl+N",
    action = function()
      M.homescreen_new_file()
    end,
  },
  {
    key = "F",
    label = "Fast Open",
    hint = "Ctrl+Shift+N",
    action = function()
      local ok, f = pcall(require, "minimal_features")
      if ok and f and f.open_fast_open then
        f.open_fast_open()
      end
    end,
  },
  {
    key = "o",
    label = "Open Folder",
    hint = "Ctrl+K Ctrl+O",
    action = function()
      get_pickers().open_folder_picker()
    end,
  },
  {
    key = "s",
    label = "Search Project",
    hint = "Ctrl+Shift+F",
    action = function()
      minimal_panels.open_project_search()
    end,
  },
  {
    key = "t",
    label = "Themes & Display",
    hint = "Ctrl+K Ctrl+T",
    action = function()
      minimal_themes.open_theme_picker()
    end,
  },
  {
    key = ",",
    label = "Settings",
    hint = "Ctrl+,",
    action = function()
      require("minimal_settings").open()
    end,
  },
  {
    key = "q",
    label = "Quit Editor",
    hint = "Ctrl+Q",
    action = function()
      get_keys().quit_minimal()
    end,
  },
}

M.homescreen_new_file = function(initial_char)
  local ed = find_editor_win()
  if ed and vim.api.nvim_win_is_valid(ed) then
    vim.api.nvim_set_current_win(ed)
  end
  local old_hbuf = Homescreen.buf
  vim.cmd("enew")
  if old_hbuf and vim.api.nvim_buf_is_valid(old_hbuf) then
    pcall(vim.api.nvim_buf_delete, old_hbuf, { force = true })
    Homescreen.buf = nil
  end
  if initial_char and initial_char ~= "" then
    vim.api.nvim_set_current_line(initial_char)
    vim.api.nvim_win_set_cursor(0, { 1, #initial_char })
  end
  if vim.bo[vim.api.nvim_get_current_buf()].modifiable then
    pcall(vim.cmd, "startinsert")
  end
  if _G.sync_top_tabline then
    pcall(_G.sync_top_tabline)
  end
end

local _recent_cache = nil
local _recent_cache_at = 0
safe_autocmd({ "BufWritePost", "BufReadPost" }, {
  callback = function()
    _recent_cache = nil
  end,
})

function Homescreen.get_recent_files()
  local now = vim.uv.now()
  if _recent_cache and (now - _recent_cache_at) < 2000 then
    return _recent_cache
  end
  local uv_h = vim.uv or vim.loop
  local recent = {}
  local seen = {}
  for _, f in ipairs(vim.v.oldfiles or {}) do
    if #recent >= 3 then
      break
    end
    if f and f ~= "" and uv_h.fs_stat(f) and not seen[f] then
      if not f:match("COMMIT_EDITMSG") and not f:match("^/tmp") and not f:match("%.git/") then
        seen[f] = true
        table.insert(recent, f)
      end
    end
  end
  _recent_cache = recent
  _recent_cache_at = now
  return recent
end

function Homescreen.activate_selection()
  local item = Homescreen.selectable_items and Homescreen.selectable_items[Homescreen.active_idx]
  if item and item.run then
    item.run()
  end
end

local function get_win_textoff(win)
  if not win or not vim.api.nvim_win_is_valid(win) then
    return 0
  end
  local ok_wi, wi = pcall(vim.fn.getwininfo, win)
  return (ok_wi and type(wi) == "table" and wi[1] and tonumber(wi[1].textoff)) or 0
end

local function find_hitbox_at(mouse)
  if not mouse or not mouse.line then
    return nil
  end
  if
    Homescreen.buf
    and vim.api.nvim_buf_is_valid(Homescreen.buf)
    and mouse.winid
    and vim.api.nvim_win_is_valid(mouse.winid)
  then
    if vim.api.nvim_win_get_buf(mouse.winid) ~= Homescreen.buf then
      return nil
    end
  elseif mouse.winid ~= vim.api.nvim_get_current_win() then
    return nil
  end
  local textoff = get_win_textoff(mouse.winid)
  local click_x = (mouse.wincol and mouse.wincol > 0) and math.max(1, mouse.wincol - textoff) or (mouse.column or 0)
  local list = Homescreen.hitboxes and Homescreen.hitboxes[mouse.line]
  if not list then
    return nil
  end
  for _, box in ipairs(list) do
    if click_x >= box.s_col and click_x <= box.e_col then
      return box
    end
  end
  return nil
end

function Homescreen.on_click()
  local mouse = vim.fn.getmousepos()
  if mouse and mouse.winid and mouse.winid > 0 and mouse.winid ~= vim.api.nvim_get_current_win() then
    if
      Homescreen.buf
      and vim.api.nvim_buf_is_valid(Homescreen.buf)
      and vim.api.nvim_win_is_valid(mouse.winid)
      and vim.api.nvim_win_get_buf(mouse.winid) == Homescreen.buf
    then
      pcall(vim.api.nvim_set_current_win, mouse.winid)
    else
      return false
    end
  end
  local box = find_hitbox_at(mouse)
  if box and box.run then
    vim.schedule(function()
      local ok, err = xpcall(function()
        box.run(mouse)
      end, debug.traceback)
      if not ok then
        vim.notify("Homescreen action error: " .. tostring(err):gsub("\n.*", ""), vim.log.levels.WARN)
      end
    end)
  end
  return true
end

local function lock_homescreen_scroll(win)
  if not win or not vim.api.nvim_win_is_valid(win) then
    return
  end
  pcall(vim.api.nvim_win_call, win, function()
    local view = vim.fn.winsaveview()
    -- Keep the viewport pinned to the top-left, but preserve the cursor
    -- position so the visible cursor can sit on the selected item.
    if view.topline ~= 1 or view.leftcol ~= 0 then
      vim.fn.winrestview({ topline = 1, leftcol = 0, lnum = view.lnum, col = view.col })
    end
  end)
end

local function lock_homescreen_view(win)
  if not win or not vim.api.nvim_win_is_valid(win) then
    return
  end
  vim.wo[win].number = false
  vim.wo[win].relativenumber = false
  vim.wo[win].cursorline = false
  vim.wo[win].signcolumn = "no"
  vim.wo[win].winbar = ""
  vim.wo[win].scrolloff = 0
  vim.wo[win].sidescrolloff = 0
  vim.wo[win].foldenable = false
  vim.wo[win].foldcolumn = "0"
  if vim.wo[win].foldmethod ~= "manual" then
    vim.wo[win].foldmethod = "manual"
  end
  vim.wo[win].list = false
  lock_homescreen_scroll(win)
end

local function enforce_homescreen_state(win)
  win = win or vim.api.nvim_get_current_win()
  if not win or not vim.api.nvim_win_is_valid(win) or vim.api.nvim_win_get_config(win).relative ~= "" then
    return
  end
  local buf = vim.api.nvim_win_get_buf(win)
  if not buf or not vim.api.nvim_buf_is_valid(buf) then
    return
  end
  if vim.bo[buf].filetype ~= "minimal_home" and not vim.b[buf].is_homescreen then
    return
  end

  lock_homescreen_view(win)
  if _G.update_sidebar_focus_visuals then
    pcall(_G.update_sidebar_focus_visuals, false)
  end
  if _G.sync_top_tabline then
    pcall(_G.sync_top_tabline)
  end
  if win == vim.api.nvim_get_current_win() and _G.active_menu_close_fn == nil and not ui_state.active_menu_close_fn then
    if ui_state.set_picker_cursor then
      ui_state.set_picker_cursor("HomescreenCursorHidden")
    end
    local m = vim.fn.mode()
    if m ~= "n" then
      pcall(vim.cmd, "stopinsert")
      if m:match("^[vV\22sS\19]") then
        pcall(vim.api.nvim_feedkeys, vim.api.nvim_replace_termcodes("<C-\\><C-n>", true, false, true), "n", false)
      end
    end
  end
end

local function open_recent_file_path(rf)
  if not rf or vim.fn.filereadable(rf) ~= 1 then
    return
  end
  local old_hbuf = Homescreen.buf
  vim.cmd("silent! edit " .. vim.fn.fnameescape(rf))
  if old_hbuf and vim.api.nvim_buf_is_valid(old_hbuf) then
    pcall(vim.api.nvim_buf_delete, old_hbuf, { force = true })
    Homescreen.buf = nil
  end
  if vim.bo[vim.api.nvim_get_current_buf()].modifiable then
    pcall(vim.cmd, "startinsert")
  end
  if _G.sync_top_tabline then
    pcall(_G.sync_top_tabline)
  end
end

local function hex_to_int(s)
  if type(s) ~= "string" then
    return nil
  end
  local h = s:match("^#?(%x%x%x%x%x%x)$")
  return h and tonumber(h, 16) or nil
end

local function blend_rgb(c1, c2, t)
  local r1, g1, b1 = math.floor(c1 / 65536) % 256, math.floor(c1 / 256) % 256, c1 % 256
  local r2, g2, b2 = math.floor(c2 / 65536) % 256, math.floor(c2 / 256) % 256, c2 % 256
  local r = math.floor(r1 + (r2 - r1) * t + 0.5)
  local g = math.floor(g1 + (g2 - g1) * t + 0.5)
  local b = math.floor(b1 + (b2 - b1) * t + 0.5)
  return r * 65536 + g * 256 + b
end

local function get_theme_palette_ints()
  local out = {}
  local raw = vim.g.minimal_theme_palette
  if (type(raw) ~= "table" or #raw < 3) and minimal_themes and minimal_themes.ThemeEngine then
    local te = minimal_themes.ThemeEngine
    local tid = (vim.g.colors_name and vim.g.colors_name ~= "") and vim.g.colors_name
      or (te.get_active_theme and te.get_active_theme())
    for _, t in ipairs(te.themes or {}) do
      if t.id == tid and type(t.palette) == "table" then
        raw = t.palette
        break
      end
    end
  end
  if type(raw) == "table" then
    for i = 1, #raw do
      local iv = hex_to_int(raw[i])
      if iv then
        table.insert(out, iv)
      end
    end
  end
  return out
end

local function ensure_home_extra_hls()
  local is_light = (vim.o.background == "light")
  local norm = vim.api.nvim_get_hl(0, { name = "Normal", link = false }) or {}
  local fn_hl = vim.api.nvim_get_hl(0, { name = "Function", link = false }) or {}
  local kw_hl = vim.api.nvim_get_hl(0, { name = "Keyword", link = false }) or {}
  local type_hl = vim.api.nvim_get_hl(0, { name = "Type", link = false }) or {}
  local vis_hl = vim.api.nvim_get_hl(0, { name = "Visual", link = false }) or {}
  local comm_hl = vim.api.nvim_get_hl(0, { name = "Comment", link = false }) or {}
  local str_hl = vim.api.nvim_get_hl(0, { name = "String", link = false }) or {}

  local pal = get_theme_palette_ints()
  local norm_bg = norm.bg or pal[1] or (is_light and 0xfafbfd or 0x0b0e17)
  local norm_fg = norm.fg or pal[2] or (is_light and 0x1e2430 or 0xcdd6f4)
  local accent1 = pal[3] or fn_hl.fg or (is_light and 0x0052cc or 0x82aaff)
  local accent2 = pal[4]
    or (
      (kw_hl.fg and kw_hl.fg ~= accent1) and kw_hl.fg
      or ((type_hl.fg and type_hl.fg ~= accent1) and type_hl.fg or blend_rgb(accent1, norm_fg, 0.35))
    )
  local accent3 = pal[5]
    or (
      (str_hl.fg and str_hl.fg ~= accent2) and str_hl.fg
      or ((type_hl.fg and type_hl.fg ~= accent2) and type_hl.fg or blend_rgb(accent2, accent1, 0.5))
    )
  local ok_fg = str_hl.fg or pal[5] or accent1
  local muted_fg = comm_hl.fg or (is_light and 0x7c8494 or 0x565f89)

  -- Multi-stop gradient from the current active theme's real palette across the 6 banner rows
  for i = 1, 6 do
    local t = (i - 1) / 5
    local col = (t <= 0.5) and blend_rgb(accent1, accent2, t * 2) or blend_rgb(accent2, accent3, (t - 0.5) * 2)
    pcall(vim.api.nvim_set_hl, 0, "MinimalHomeBanner" .. i, { fg = col, bold = true })
  end

  -- 6 live theme palette swatch colors (slots 3..8 of the active theme palette, with blended fallback)
  local sw_fallbacks = {
    accent1,
    accent2,
    accent3,
    (type_hl.fg or blend_rgb(accent2, accent3, 0.5)),
    blend_rgb(accent1, accent3, 0.5),
    norm_fg,
  }
  for i = 1, 6 do
    local sw_col = pal[i + 2] or sw_fallbacks[i]
    pcall(vim.api.nvim_set_hl, 0, "MinimalHomeSwatch" .. i, { fg = sw_col, bold = true })
  end

  local hover_bg = vis_hl.bg or blend_rgb(norm_bg, accent1, is_light and 0.12 or 0.18)
  local sel_bg = blend_rgb(norm_bg, accent1, is_light and 0.08 or 0.10)
  local border_fg = blend_rgb(norm_bg, muted_fg, is_light and 0.48 or 0.58)
  local track_fg = blend_rgb(norm_bg, muted_fg, is_light and 0.38 or 0.45)

  pcall(vim.api.nvim_set_hl, 0, "MinimalHomeCardBorder", { fg = border_fg })
  pcall(vim.api.nvim_set_hl, 0, "MinimalHomeCardSep", { fg = border_fg })
  pcall(vim.api.nvim_set_hl, 0, "MinimalHomeSelBar", { fg = accent1, bold = true })
  pcall(vim.api.nvim_set_hl, 0, "MinimalHomeSelBg", { bg = sel_bg })
  pcall(vim.api.nvim_set_hl, 0, "MinimalHomeGoalFill", { fg = ok_fg, bold = true })
  pcall(vim.api.nvim_set_hl, 0, "MinimalHomeGoalMid", { fg = blend_rgb(ok_fg, accent1, 0.55), bold = true })
  pcall(vim.api.nvim_set_hl, 0, "MinimalHomeGoalEmpty", { fg = track_fg })
  pcall(vim.api.nvim_set_hl, 0, "MinimalHomeGit", { fg = accent1, bold = true })
  pcall(vim.api.nvim_set_hl, 0, "MinimalHomeHover", { bg = hover_bg, bold = true })
  pcall(vim.api.nvim_set_hl, 0, "MinimalHomeContinue", { fg = ok_fg, bold = true })
  pcall(vim.api.nvim_set_hl, 0, "MinimalHomeToday", { fg = norm_fg, bold = true })
  pcall(vim.api.nvim_set_hl, 0, "MinimalHomeSparkle", { fg = accent3, bold = true })
  pcall(vim.api.nvim_set_hl, 0, "MinimalHomeGreeting", { fg = accent1, bold = true })
end

function Homescreen.render()
  local ed = find_editor_win()
  if not ed or not vim.api.nvim_win_is_valid(ed) then
    if Homescreen.buf and vim.api.nvim_buf_is_valid(Homescreen.buf) then
      for _, w in ipairs(vim.api.nvim_list_wins()) do
        if vim.api.nvim_win_is_valid(w) and vim.api.nvim_win_get_buf(w) == Homescreen.buf then
          ed = w
          break
        end
      end
    end
  end
  if not ed or not vim.api.nvim_win_is_valid(ed) then
    return
  end
  if not Homescreen.buf or not vim.api.nvim_buf_is_valid(Homescreen.buf) then
    return
  end

  ensure_home_extra_hls()
  local win_w = vim.api.nvim_win_get_width(ed)
  local win_h = vim.api.nvim_win_get_height(ed)
  local cwd = (core_utils.safe_getcwd and core_utils.safe_getcwd()) or vim.fn.getcwd()
  local two_col = (win_w >= 80)

  -- Gather data for actions, Continue Session, Recent Projects, Recent Files, Git & Work Today
  local ok_sess, sess = pcall(require, "minimal_session")
  local sess_info = (ok_sess and sess and sess.has_restorable_session) and sess.has_restorable_session(cwd)
    or { ok = false, count = 0 }
  Homescreen.session_info = sess_info

  local actions = {}
  if sess_info.ok then
    table.insert(actions, {
      key = "c",
      label = "Continue Session",
      hint = sess_info.count .. (sess_info.count == 1 and " file" or " files"),
      is_continue = true,
      action = function()
        if ok_sess and sess and sess.continue_last_session then
          sess.continue_last_session(cwd)
        end
      end,
    })
  end
  for _, a in ipairs(home_actions) do
    table.insert(actions, a)
  end

  local projects = (ok_sess and sess and sess.get_recent_projects) and sess.get_recent_projects(3) or {}
  local all_recent = Homescreen.get_recent_files()
  Homescreen.recent_projects = projects
  Homescreen.recent_files = {}
  for i = 1, math.min(3, #all_recent) do
    Homescreen.recent_files[i] = all_recent[i]
  end

  local content_lines = {}
  local hl_spans = {}
  local raw_hitboxes = {}
  local raw_action_map = {}
  local raw_recent_map = {}
  local selectable_items = {}
  local line_hover_spans = {}

  local function add_hitbox(l_idx, id, s_vcol, e_vcol, s_byte, e_byte, run)
    raw_hitboxes[l_idx] = raw_hitboxes[l_idx] or {}
    table.insert(raw_hitboxes[l_idx], { s_col = s_vcol, e_col = e_vcol, id = id, run = run })
    if id and Homescreen.hover_id == id then
      table.insert(line_hover_spans, { l_idx, s_byte, e_byte, "MinimalHomeHover" })
    end
  end

  -- 1. Gradient Header (full 6-row banner when vertical room allows, sleek 1-line emblem on compact splits)
  if win_h >= 27 then
    local banner_width = 54
    local banner_pad = math.max(0, math.floor((win_w - banner_width) / 2))
    local b_pad_str = string.rep(" ", banner_pad)

    -- Sparkle line above banner
    local sparkle_line = "✨  ·  ✨  ·  ✨  ·  ✨  ·  ✨  ·  ✨"
    local sp_pad = math.max(0, math.floor((win_w - vim.fn.strdisplaywidth(sparkle_line)) / 2))
    table.insert(content_lines, string.rep(" ", sp_pad) .. sparkle_line)
    table.insert(hl_spans, { #content_lines, sp_pad, -1, "MinimalHomeSparkle" })

    for row_i, bl in ipairs(banner_lines) do
      table.insert(content_lines, b_pad_str .. bl)
      table.insert(hl_spans, { #content_lines, banner_pad, -1, "MinimalHomeBanner" .. row_i })
    end
    -- Sparkle line below banner
    local sp2_pad = math.max(0, math.floor((win_w - vim.fn.strdisplaywidth(sparkle_line)) / 2))
    table.insert(content_lines, string.rep(" ", sp2_pad) .. sparkle_line)
    table.insert(hl_spans, { #content_lines, sp2_pad, -1, "MinimalHomeSparkle" })

    local tagline = "crafted by indiedev"
    local tagline_pad = math.max(0, banner_pad + banner_width - #tagline)
    local tagline_str = string.rep(" ", tagline_pad) .. tagline
    table.insert(content_lines, tagline_str)
    table.insert(hl_spans, { #content_lines, tagline_pad, -1, "MinimalHomeTagline" })
  else
    local mini_hdr = "◆  M I N I M A L   ·   crafted by indiedev"
    local mpad = math.max(0, math.floor((win_w - vim.fn.strdisplaywidth(mini_hdr)) / 2))
    table.insert(content_lines, string.rep(" ", mpad) .. mini_hdr)
    table.insert(hl_spans, { #content_lines, mpad, -1, "MinimalHomeBanner1" })
  end

  -- 1b. Pure-aesthetic Live Theme Palette Swatch Ribbon (updates dynamically with active theme)
  do
    local rule_w = (win_w >= 64) and 10 or 5
    local left_rule = string.rep("─", rule_w) .. "   "
    local right_rule = "   " .. string.rep("─", rule_w)
    local dots_part = "●  ●  ●  ●  ●  ●"
    local strip = left_rule .. dots_part .. right_rule
    local strip_w = vim.fn.strdisplaywidth(strip)
    local spad = math.max(0, math.floor((win_w - strip_w) / 2))
    table.insert(content_lines, "")
    table.insert(content_lines, string.rep(" ", spad) .. strip)
    local l_idx = #content_lines
    local b0 = spad
    local d_byte0 = b0 + #left_rule
    table.insert(hl_spans, { l_idx, b0, d_byte0, "MinimalHomeCardBorder" })
    for di = 1, 6 do
      local off = (di - 1) * 5 -- "●" (3 bytes) + "  " (2 bytes) = 5 bytes
      table.insert(hl_spans, { l_idx, d_byte0 + off, d_byte0 + off + 3, "MinimalHomeSwatch" .. di })
    end
    table.insert(hl_spans, { l_idx, d_byte0 + #dots_part, -1, "MinimalHomeCardBorder" })
    local d_vc0 = spad + vim.fn.strdisplaywidth(left_rule)
    local d_w = vim.fn.strdisplaywidth(dots_part)
    add_hitbox(l_idx, "palette_swatch", d_vc0 + 1, d_vc0 + d_w, d_byte0, d_byte0 + #dots_part, function()
      minimal_themes.open_theme_picker()
    end)
  end

  -- 1c. Time-of-day greeting + soft divider
  do
    local hour = tonumber(os.date("%H")) or 12
    local greet = (hour < 12) and "Good morning"
      or (hour < 17) and "Good afternoon"
      or "Good evening"
    local greet_txt = greet .. "  ·  welcome back to Minimal"
    local gpad = math.max(0, math.floor((win_w - vim.fn.strdisplaywidth(greet_txt)) / 2))
    table.insert(content_lines, "")
    table.insert(content_lines, string.rep(" ", gpad) .. greet_txt)
    local l_idx = #content_lines
    table.insert(hl_spans, { l_idx, gpad, gpad + #greet, "MinimalHomeGreeting" })
    table.insert(hl_spans, { l_idx, gpad + #greet, -1, "MinimalHomeHint" })
    local divider = string.rep("═", math.min(40, win_w - 4))
    local dpad = math.max(0, math.floor((win_w - vim.fn.strdisplaywidth(divider)) / 2))
    table.insert(content_lines, string.rep(" ", dpad) .. divider)
    local l2 = #content_lines
    table.insert(hl_spans, { l2, dpad, dpad + vim.fn.strdisplaywidth(divider), "MinimalHomeCardBorder" })
  end

  -- 2. Sleek Segmented 24-hour "Today" progress bar + continuous Best focus streak + optional Focus indicator
  do
    local ok_wf, feat = pcall(require, "minimal_features")
    local st = (ok_wf and feat and feat.daily_stats) and select(2, pcall(feat.daily_stats)) or nil
    local work_sec = math.max(0, (type(st) == "table" and tonumber(st.work_sec)) or 0)
    local work_str = (work_sec > 0 and type(st) == "table" and st.work) and (st.work .. " / 24h") or "Ready (24h)"
    local best_sec = (type(st) == "table" and tonumber(st.longest_focus_sec)) or 0
    local peak_str = (best_sec >= 60 and type(st) == "table" and st.longest_focus)
        and ("  ·  Best " .. st.longest_focus)
      or ""
    local bar_w = (win_w >= 78) and 24 or 12
    local goal_sec = 24 * 3600
    local ratio = math.min(1, work_sec / goal_sec)
    local filled = (work_sec > 0) and math.min(bar_w, math.max(1, math.floor(ratio * bar_w + 0.5))) or 0
    local fill_s = ""
    if filled > 0 then
      fill_s = (filled < bar_w) and (string.rep("━", filled - 1) .. "╸") or string.rep("━", filled)
    end
    local empty_s = string.rep("─", bar_w - filled)

    local focus_seg = ""
    local ok_ch, ch = pcall(require, "minimal_chrome")
    local fs = (ok_ch and ch and ch._focus_state) or nil
    if fs and fs.active then
      local pomo = fs.pomo or {}
      local task = (fs.task and vim.trim(fs.task) ~= "") and vim.trim(fs.task) or nil
      if pomo.running and pomo.phase == "work" then
        local rem = (pomo.ends_at and pomo.ends_at > 0) and math.max(0, pomo.ends_at - os.time())
          or (pomo.remaining or 0)
        focus_seg = string.format("  ·  ● %s (%d:%02d)", task or "Focus", math.floor(rem / 60), rem % 60)
      elseif task then
        focus_seg = "  ·  ● " .. task
      else
        focus_seg = "  ·  ● Focus"
      end
    end

    local pre_s = "⚡ Today  "
    local mid_s = "  " .. work_str .. peak_str .. focus_seg
    local full_txt = pre_s .. fill_s .. empty_s .. mid_s
    if win_w > 12 and vim.fn.strdisplaywidth(full_txt) > win_w - 2 and work_sec > 0 then
      work_str = (type(st) == "table" and st.work) or "0m"
      mid_s = "  " .. work_str .. peak_str .. focus_seg
      full_txt = pre_s .. fill_s .. empty_s .. mid_s
    end
    local tpad = math.max(0, math.floor((win_w - vim.fn.strdisplaywidth(full_txt)) / 2))
    table.insert(content_lines, "")
    table.insert(content_lines, string.rep(" ", tpad) .. full_txt)
    local l_idx = #content_lines
    local b_pre = tpad
    local b_fill = b_pre + #pre_s
    local b_emp = b_fill + #fill_s
    local b_mid = b_emp + #empty_s
    table.insert(hl_spans, { l_idx, b_pre, b_fill, "MinimalHomeToday" })
    if filled > 0 then
      local half_chars = math.floor(filled / 2)
      local b_grad = b_fill + (half_chars * 3)
      if b_grad > b_fill then
        table.insert(hl_spans, { l_idx, b_fill, b_grad, "MinimalHomeGoalFill" })
      end
      if b_emp > b_grad then
        table.insert(hl_spans, { l_idx, b_grad, b_emp, "MinimalHomeGoalMid" })
      end
    end
    table.insert(hl_spans, { l_idx, b_emp, b_mid, "MinimalHomeGoalEmpty" })
    table.insert(hl_spans, { l_idx, b_mid, -1, "MinimalHomeHint" })
  end

  local dev_ok, dev = pcall(require, "nvim-web-devicons")

  local function format_action_entry(a, item_idx, _pad_left, max_w)
    local is_sel = (Homescreen.active_idx == item_idx)
    local pointer = is_sel and " ▎ " or "   "
    local key_part = "[" .. a.key .. "] "
    local label_part = a.label
    local hint_part = (a.hint and a.hint ~= "") and (" (" .. a.hint .. ")") or ""
    local body = pointer .. key_part .. label_part .. hint_part
    if max_w and vim.fn.strdisplaywidth(body) > max_w then
      body = vim.fn.strcharpart(body, 0, max_w - 2) .. ".."
    end
    local disp_w = vim.fn.strdisplaywidth(body)
    local b_len = #body
    local b_ptr = math.min(b_len, #pointer)
    local b_key = math.min(b_len, b_ptr + #key_part)
    local b_lbl = math.min(b_len, b_key + #label_part)
    local hls = {
      { 0, b_ptr, is_sel and "MinimalHomeSelBar" or "Comment" },
      { b_ptr, b_key, a.is_continue and "MinimalHomeContinue" or "MinimalHomeKey" },
      { b_key, b_lbl, a.is_continue and "MinimalHomeContinue" or "MinimalHomeDesc" },
      { b_lbl, b_len, "MinimalHomeHint" },
    }
    if is_sel and b_len > 1 then
      table.insert(hls, { 1, b_len, "MinimalHomeSelBg" })
    end
    return {
      text = body,
      disp_w = disp_w,
      s_rel_vcol = is_sel and 2 or 4,
      highlights = hls,
      run = a.action,
      legacy_action = a,
      id = "act_" .. a.key,
    }
  end

  local function format_project_entry(proj, num_idx, item_idx, max_w)
    local is_sel = (Homescreen.active_idx == item_idx)
    local pointer = is_sel and " ▎ " or "   "
    local key_part = "[" .. (3 + num_idx) .. "] "
    local icon = "󰉋  "
    local g_info = get_home_git_summary(proj.path)
    local health_dot = (g_info and g_info.is_git) and " ●" or ""
    local health_hl = (g_info and g_info.is_git)
        and ((g_info.changed > 0) and "DiagnosticWarn" or "MinimalHomeContinue")
      or "Comment"
    local badge = (proj.file_count and proj.file_count > 0) and ("  " .. proj.file_count .. "f") or ""
    local name_part = proj.name
    local avail =
      math.max(10, (max_w or 38) - vim.fn.strdisplaywidth(pointer .. key_part .. icon .. badge .. health_dot))
    if vim.fn.strdisplaywidth(name_part) > avail then
      name_part = vim.fn.strcharpart(name_part, 0, avail - 2) .. ".."
    end
    local body = pointer .. key_part .. icon .. name_part .. badge .. health_dot
    local disp_w = vim.fn.strdisplaywidth(body)
    local b_dot0 = #pointer + #key_part + #icon + #name_part + #badge
    local hls = {
      { 0, #pointer, is_sel and "MinimalHomeSelBar" or "Comment" },
      { #pointer, #pointer + #key_part, "MinimalHomeKey" },
      { #pointer + #key_part, #pointer + #key_part + #icon + #name_part, "MinimalHomeRecent" },
      { #pointer + #key_part + #icon + #name_part, b_dot0, "MinimalHomeHint" },
    }
    if health_dot ~= "" then
      table.insert(hls, { b_dot0, #body, health_hl })
    end
    if is_sel then
      table.insert(hls, { 1, #body, "MinimalHomeSelBg" })
    end
    return {
      text = body,
      disp_w = disp_w,
      s_rel_vcol = is_sel and 2 or 4,
      highlights = hls,
      run = function()
        get_pickers().open_workspace_folder(proj.path)
      end,
      id = "proj_" .. num_idx,
    }
  end

  local function format_file_entry(fpath, num_idx, item_idx, max_w)
    local is_sel = (Homescreen.active_idx == item_idx)
    local pointer = is_sel and " ▎ " or "   "
    local key_part = "[" .. num_idx .. "] "
    local fname = vim.fn.fnamemodify(fpath, ":t")
    local fdir = vim.fn.fnamemodify(fpath, ":~:.:h")
    if fdir == "." then
      fdir = ""
    else
      fdir = " (" .. fdir .. ")"
    end
    local ext = vim.fn.fnamemodify(fname, ":e")
    local icon = (dev_ok and dev.get_icon(fname, ext, { default = true })) or ""
    local name_str = icon .. "  " .. fname .. fdir
    local avail = math.max(10, (max_w or 38) - vim.fn.strdisplaywidth(pointer .. key_part))
    if vim.fn.strdisplaywidth(name_str) > avail then
      name_str = vim.fn.strcharpart(name_str, 0, avail - 2) .. ".."
    end
    local body = pointer .. key_part .. name_str
    local disp_w = vim.fn.strdisplaywidth(body)
    local hls = {
      { 0, #pointer, is_sel and "MinimalHomeSelBar" or "Comment" },
      { #pointer, #pointer + #key_part, "MinimalHomeKey" },
      { #pointer + #key_part, #body, "MinimalHomeRecent" },
    }
    if is_sel then
      table.insert(hls, { 1, #body, "MinimalHomeSelBg" })
    end
    return {
      text = body,
      disp_w = disp_w,
      s_rel_vcol = is_sel and 2 or 4,
      highlights = hls,
      run = function()
        open_recent_file_path(fpath)
      end,
      legacy_file = fpath,
      id = "file_" .. num_idx,
    }
  end

  -- Register ordered selectable items for arrow/Tab/Enter navigation
  for row_i, a in ipairs(actions) do
    table.insert(selectable_items, { col = 1, section = "act", row_in_col = row_i, id = "act_" .. a.key, run = a.action })
  end
  for i, p in ipairs(projects) do
    table.insert(selectable_items, {
      col = 2,
      section = "proj",
      row_in_col = i,
      id = "proj_" .. i,
      run = function()
        get_pickers().open_workspace_folder(p.path)
      end,
    })
  end
  for i, rf in ipairs(Homescreen.recent_files) do
    table.insert(selectable_items, {
      col = 2,
      section = "file",
      row_in_col = #projects + i + 1,
      id = "file_" .. i,
      run = function()
        open_recent_file_path(rf)
      end,
    })
  end
  Homescreen.selectable_items = selectable_items
  if Homescreen.active_idx > #selectable_items then
    Homescreen.active_idx = math.max(1, #selectable_items)
  end
  if Homescreen.active_idx < 1 then
    Homescreen.active_idx = 1
  end

  -- 3. Rounded Split-Card Body (2-Column vs Compact Single Column)
  table.insert(content_lines, "")
  if two_col then
    local col1_w = 34
    local col2_w = 36
    local card_w = col1_w + col2_w + 7 -- "│ " + col1 + " │ " + col2 + " │"
    local card_pad = math.max(1, math.floor((win_w - card_w) / 2))
    local pad_s = string.rep(" ", card_pad)

    -- Rounded top frame: ╭───┬───╮
    local top_border = pad_s
      .. "╭"
      .. string.rep("─", col1_w + 2)
      .. "┬"
      .. string.rep("─", col2_w + 2)
      .. "╮"
    table.insert(content_lines, top_border)
    table.insert(hl_spans, { #content_lines, card_pad, -1, "MinimalHomeCardBorder" })

    -- Build Left Rows (heading + actions)
    local h_act = "   󰌌   QUICK ACTIONS"
    local left_rows = {
      { is_head = true, text = h_act, disp_w = vim.fn.strdisplaywidth(h_act) },
    }
    for idx, a in ipairs(actions) do
      table.insert(left_rows, format_action_entry(a, idx, card_pad, col1_w))
    end

    -- Build Right Rows (Recent Projects + Recent Files)
    local h_proj = "   󰉋   RECENT PROJECTS"
    local right_rows = {
      { is_head = true, text = h_proj, disp_w = vim.fn.strdisplaywidth(h_proj) },
    }
    local proj_base = #actions
    if #projects == 0 then
      local empty_p = "   No saved projects yet"
      table.insert(right_rows, { is_muted = true, text = empty_p, disp_w = vim.fn.strdisplaywidth(empty_p) })
    else
      for i, p in ipairs(projects) do
        table.insert(right_rows, format_project_entry(p, i, proj_base + i, col2_w))
      end
    end
    table.insert(right_rows, { text = "", disp_w = 0 })
    local h_files = "   󰈙   RECENT FILES"
    table.insert(right_rows, { is_head = true, text = h_files, disp_w = vim.fn.strdisplaywidth(h_files) })
    local file_base = proj_base + #projects
    if #Homescreen.recent_files == 0 then
      local empty_f = "   No recent files yet"
      table.insert(right_rows, { is_muted = true, text = empty_f, disp_w = vim.fn.strdisplaywidth(empty_f) })
    else
      for i, rf in ipairs(Homescreen.recent_files) do
        table.insert(right_rows, format_file_entry(rf, i, file_base + i, col2_w))
      end
    end

    local l_border_str = "│ "
    local m_border_str = " │ "
    local r_border_str = " │"
    local max_rows = math.max(#left_rows, #right_rows)
    for r = 1, max_rows do
      local L = left_rows[r] or { text = "", disp_w = 0 }
      local R = right_rows[r] or { text = "", disp_w = 0 }
      local pad_L = string.rep(" ", math.max(0, col1_w - L.disp_w))
      local pad_R = string.rep(" ", math.max(0, col2_w - R.disp_w))
      local line_str = pad_s .. l_border_str .. L.text .. pad_L .. m_border_str .. R.text .. pad_R .. r_border_str
      table.insert(content_lines, line_str)
      local l_idx = #content_lines

      -- Highlight card vertical borders
      table.insert(hl_spans, { l_idx, card_pad, card_pad + 3, "MinimalHomeCardBorder" })

      local left_byte0 = card_pad + #l_border_str
      local left_vcol0 = card_pad + 2
      if L.is_head then
        table.insert(hl_spans, { l_idx, left_byte0, left_byte0 + #L.text, "MinimalHomeHeader" })
      elseif L.highlights then
        for _, h in ipairs(L.highlights) do
          table.insert(hl_spans, { l_idx, left_byte0 + h[1], left_byte0 + h[2], h[3] })
        end
        local s_vc = left_vcol0 + L.s_rel_vcol
        local e_vc = left_vcol0 + L.disp_w
        add_hitbox(l_idx, L.id, s_vc, e_vc, left_byte0 + (L.s_rel_vcol - 1), left_byte0 + #L.text, L.run)
        if L.legacy_action then
          raw_action_map[l_idx] = { action = L.legacy_action, s_col = s_vc, e_col = e_vc }
        end
      end

      local mid_byte0 = left_byte0 + #L.text + #pad_L
      table.insert(hl_spans, { l_idx, mid_byte0 + 1, mid_byte0 + 4, "MinimalHomeCardBorder" })

      local right_byte0 = mid_byte0 + #m_border_str
      local right_vcol0 = left_vcol0 + math.max(col1_w, L.disp_w) + 3
      if R.is_head then
        table.insert(hl_spans, { l_idx, right_byte0, right_byte0 + #R.text, "MinimalHomeHeader" })
      elseif R.is_muted then
        table.insert(hl_spans, { l_idx, right_byte0, right_byte0 + #R.text, "Comment" })
      elseif R.highlights then
        for _, h in ipairs(R.highlights) do
          table.insert(hl_spans, { l_idx, right_byte0 + h[1], right_byte0 + h[2], h[3] })
        end
        local s_vc = right_vcol0 + R.s_rel_vcol
        local e_vc = right_vcol0 + R.disp_w
        add_hitbox(l_idx, R.id, s_vc, e_vc, right_byte0 + (R.s_rel_vcol - 1), right_byte0 + #R.text, R.run)
        if R.legacy_file then
          raw_recent_map[l_idx] = { path = R.legacy_file, s_col = s_vc, e_col = e_vc }
        end
      end

      local right_border_byte0 = right_byte0 + #R.text + #pad_R + 1
      table.insert(hl_spans, { l_idx, right_border_byte0, right_border_byte0 + 3, "MinimalHomeCardBorder" })
    end

    -- Rounded bottom frame: ╰───┴───╯
    local bot_border = pad_s
      .. "╰"
      .. string.rep("─", col1_w + 2)
      .. "┴"
      .. string.rep("─", col2_w + 2)
      .. "╯"
    table.insert(content_lines, bot_border)
    table.insert(hl_spans, { #content_lines, card_pad, -1, "MinimalHomeCardBorder" })
  else
    -- Compact single-column layout on narrow splits (< 80 cols)
    local box_w = math.min(48, math.max(30, win_w - 4))
    local box_pad = math.max(1, math.floor((win_w - box_w) / 2))
    local pad_s = string.rep(" ", box_pad)

    for idx, a in ipairs(actions) do
      local L = format_action_entry(a, idx, box_pad, box_w)
      table.insert(content_lines, pad_s .. L.text)
      local l_idx = #content_lines
      for _, h in ipairs(L.highlights) do
        table.insert(hl_spans, { l_idx, box_pad + h[1], box_pad + h[2], h[3] })
      end
      local s_vc = box_pad + L.s_rel_vcol
      local e_vc = box_pad + L.disp_w
      add_hitbox(l_idx, L.id, s_vc, e_vc, box_pad + (L.s_rel_vcol - 1), box_pad + #L.text, L.run)
      raw_action_map[l_idx] = { action = a, s_col = s_vc, e_col = e_vc }
    end

    local proj_base = #actions
    if #projects > 0 and #content_lines + 4 < win_h - 3 then
      table.insert(content_lines, "")
      table.insert(content_lines, pad_s .. "   󰉋   RECENT PROJECTS")
      table.insert(hl_spans, { #content_lines, box_pad + 3, -1, "MinimalHomeHeader" })
      for i, p in ipairs(projects) do
        local R = format_project_entry(p, i, proj_base + i, box_w)
        table.insert(content_lines, pad_s .. R.text)
        local l_idx = #content_lines
        for _, h in ipairs(R.highlights) do
          table.insert(hl_spans, { l_idx, box_pad + h[1], box_pad + h[2], h[3] })
        end
        add_hitbox(
          l_idx,
          R.id,
          box_pad + R.s_rel_vcol,
          box_pad + R.disp_w,
          box_pad + (R.s_rel_vcol - 1),
          box_pad + #R.text,
          R.run
        )
      end
    end

    local file_base = proj_base + #projects
    if #Homescreen.recent_files > 0 and #content_lines + 4 < win_h - 3 then
      table.insert(content_lines, "")
      table.insert(content_lines, pad_s .. "   󰈙   RECENT FILES")
      table.insert(hl_spans, { #content_lines, box_pad + 3, -1, "MinimalHomeHeader" })
      for i, rf in ipairs(Homescreen.recent_files) do
        local R = format_file_entry(rf, i, file_base + i, box_w)
        table.insert(content_lines, pad_s .. R.text)
        local l_idx = #content_lines
        for _, h in ipairs(R.highlights) do
          table.insert(hl_spans, { l_idx, box_pad + h[1], box_pad + h[2], h[3] })
        end
        local s_vc = box_pad + R.s_rel_vcol
        local e_vc = box_pad + R.disp_w
        add_hitbox(l_idx, R.id, s_vc, e_vc, box_pad + (R.s_rel_vcol - 1), box_pad + #R.text, R.run)
        raw_recent_map[l_idx] = { path = rf, s_col = s_vc, e_col = e_vc }
      end
    end
  end

  -- 4. Single-Line Interactive Footer (📁 cwd · ⎇ branch · N changed) + Calm Craft Quote
  do
    local cwd_short = vim.fn.fnamemodify(cwd, ":~")
    if vim.fn.strdisplaywidth(cwd_short) > 36 then
      cwd_short = "…" .. vim.fn.strcharpart(cwd_short, math.max(0, vim.fn.strchars(cwd_short) - 34))
    end
    local folder_badge = "󰉋 " .. cwd_short
    local git_info = get_home_git_summary(cwd)
    local git_badge = ""
    local sep_s = ""
    if git_info and git_info.is_git then
      local ch_str = (git_info.changed > 0) and (" · " .. git_info.changed .. " changed") or " · clean"
      git_badge = "⎇ " .. git_info.branch .. ch_str
      sep_s = "   ·   "
    end
    local footer = folder_badge .. sep_s .. git_badge
    local f_pad = math.max(1, math.floor((win_w - vim.fn.strdisplaywidth(footer)) / 2))
    table.insert(content_lines, string.rep(" ", f_pad) .. footer)
    local l_idx = #content_lines
    local fb_w = vim.fn.strdisplaywidth(folder_badge)
    table.insert(hl_spans, { l_idx, f_pad, f_pad + #folder_badge, "MinimalHomeHint" })
    add_hitbox(l_idx, "footer_folder", f_pad + 1, f_pad + fb_w, f_pad, f_pad + #folder_badge, function()
      get_pickers().open_folder_picker()
    end)
    if git_badge ~= "" then
      local gb_byte0 = f_pad + #folder_badge + #sep_s
      local gb_vc0 = f_pad + fb_w + vim.fn.strdisplaywidth(sep_s)
      table.insert(hl_spans, { l_idx, f_pad + #folder_badge, gb_byte0, "Comment" })
      table.insert(hl_spans, { l_idx, gb_byte0, gb_byte0 + #git_badge, "MinimalHomeGit" })
      add_hitbox(
        l_idx,
        "footer_git",
        gb_vc0 + 1,
        gb_vc0 + vim.fn.strdisplaywidth(git_badge),
        gb_byte0,
        gb_byte0 + #git_badge,
        function()
          minimal_panels.open_git_panel()
        end
      )
    end
  end

  -- Vertical centering (never exceed win_h so the buffer never needs to scroll)
  local total_lines = #content_lines
  local top_padding = math.max(0, math.floor((win_h - total_lines) / 2))
  local final_lines = {}
  for _ = 1, top_padding do
    table.insert(final_lines, "")
  end
  for _, l in ipairs(content_lines) do
    table.insert(final_lines, l)
  end

  Homescreen.row_action_map = {}
  Homescreen.row_recent_map = {}
  Homescreen.hitboxes = {}
  for r, act in pairs(raw_action_map) do
    Homescreen.row_action_map[r + top_padding] = act
  end
  for r, rf in pairs(raw_recent_map) do
    Homescreen.row_recent_map[r + top_padding] = rf
  end
  for r, boxes in pairs(raw_hitboxes) do
    Homescreen.hitboxes[r + top_padding] = boxes
  end

  vim.bo[Homescreen.buf].modifiable = true
  vim.api.nvim_buf_set_lines(Homescreen.buf, 0, -1, false, final_lines)
  vim.bo[Homescreen.buf].modifiable = false

  local ns_id = vim.api.nvim_create_namespace("minimal_homescreen_hl")
  vim.api.nvim_buf_clear_namespace(Homescreen.buf, ns_id, 0, -1)

  for _, sp in ipairs(hl_spans) do
    local line_idx = sp[1] + top_padding - 1
    pcall(vim.api.nvim_buf_add_highlight, Homescreen.buf, ns_id, sp[4], line_idx, sp[2], sp[3])
  end
  for _, sp in ipairs(line_hover_spans) do
    local line_idx = sp[1] + top_padding - 1
    pcall(vim.api.nvim_buf_add_highlight, Homescreen.buf, ns_id, sp[4], line_idx, sp[2], sp[3])
  end

  lock_homescreen_view(ed)

  -- Show the real cursor on the active selectable item, so the homescreen
  -- never looks cursorless (it was previously hidden entirely).
  do
    local item = selectable_items[Homescreen.active_idx]
    local want_id = item and item.id
    if want_id and vim.api.nvim_win_is_valid(ed) then
      local target_line, target_col
      for lnum, boxes in pairs(Homescreen.hitboxes or {}) do
        for _, b in ipairs(boxes) do
          if b.id == want_id then
            target_line = lnum
            local txt = final_lines[lnum] or ""
            local s = txt:find("[", 1, true)
            target_col = s and (s - 1) or 0
            break
          end
        end
        if target_line then
          break
        end
      end
      if target_line and target_line >= 1 and target_line <= #final_lines then
        pcall(vim.api.nvim_win_set_cursor, ed, { target_line, math.max(0, target_col or 0) })
      end
    end
  end
end

function Homescreen.setup_keymaps(buf)
  local function move_up()
    local total_items = #(Homescreen.selectable_items or {})
    if total_items == 0 then
      return
    end
    Homescreen.active_idx = Homescreen.active_idx - 1
    if Homescreen.active_idx < 1 then
      Homescreen.active_idx = total_items
    end
    Homescreen.render()
  end

  local function move_down()
    local total_items = #(Homescreen.selectable_items or {})
    if total_items == 0 then
      return
    end
    Homescreen.active_idx = Homescreen.active_idx + 1
    if Homescreen.active_idx > total_items then
      Homescreen.active_idx = 1
    end
    Homescreen.render()
  end

  local function jump_column(target_col)
    local items = Homescreen.selectable_items or {}
    if #items == 0 then
      return
    end
    local cur = items[Homescreen.active_idx]
    local cur_col = cur and cur.col or 1
    if target_col == nil then
      target_col = (cur_col == 1) and 2 or 1
    end
    -- On narrow layout or if jumping section, switch between col 1 (actions) <-> col 2 (projects/files)
    if cur_col == target_col then
      -- Inside same group/side, cycle between sections: actions -> projects -> files -> actions
      local sec_order = { "act", "proj", "file" }
      local cur_sec = cur and cur.section or "act"
      local start_s = (cur_sec == "act") and 2 or ((cur_sec == "proj") and 3 or 1)
      for step = 0, 2 do
        local want = sec_order[((start_s + step - 1) % 3) + 1]
        for idx, it in ipairs(items) do
          if it.section == want then
            Homescreen.active_idx = idx
            Homescreen.render()
            return
          end
        end
      end
      return
    end
    local cur_row = cur and cur.row_in_col or 1
    local best_idx, best_dist = nil, math.huge
    for idx, it in ipairs(items) do
      if it.col == target_col then
        local d = math.abs((it.row_in_col or idx) - cur_row)
        if d < best_dist then
          best_dist = d
          best_idx = idx
        end
      end
    end
    if best_idx then
      Homescreen.active_idx = best_idx
      Homescreen.render()
    end
  end

  local function jump_section(delta)
    local items = Homescreen.selectable_items or {}
    if #items == 0 then
      return
    end
    local sec_order = { "act", "proj", "file" }
    local available = {}
    for _, sec in ipairs(sec_order) do
      for idx, it in ipairs(items) do
        if it.section == sec then
          table.insert(available, idx)
          break
        end
      end
    end
    if #available <= 1 then
      return
    end
    local cur_sec = items[Homescreen.active_idx] and items[Homescreen.active_idx].section or "act"
    local pos = 1
    for i, first_idx in ipairs(available) do
      if items[first_idx].section == cur_sec then
        pos = i
        break
      end
    end
    local next_pos = ((pos - 1 + delta) % #available) + 1
    Homescreen.active_idx = available[next_pos]
    Homescreen.render()
  end

  -- Disable all scrolling & drag-scrolling on Homescreen
  local no_scroll_keys = {
    "<ScrollWheelUp>",
    "<ScrollWheelDown>",
    "<ScrollWheelLeft>",
    "<ScrollWheelRight>",
    "<S-ScrollWheelUp>",
    "<S-ScrollWheelDown>",
    "<C-ScrollWheelUp>",
    "<C-ScrollWheelDown>",
    "<M-ScrollWheelUp>",
    "<M-ScrollWheelDown>",
    "<LeftDrag>",
    "<RightDrag>",
    "<MiddleDrag>",
    "<MiddleMouse>",
    "<RightMouse>",
    "<PageUp>",
    "<PageDown>",
    "<kPageUp>",
    "<kPageDown>",
    "<C-Up>",
    "<C-Down>",
    "<C-y>",
    "<C-e>",
    "<C-u>",
    "<C-d>",
    "<C-f>",
    "<S-Up>",
    "<S-Down>",
    "<S-Left>",
    "<S-Right>",
    "<C-Home>",
    "<C-End>",
    "<Home>",
    "<End>",
  }
  for _, k in ipairs(no_scroll_keys) do
    vim.keymap.set({ "n", "i", "s", "v", "x" }, k, "<nop>", { buffer = buf, nowait = true, silent = true })
  end

  vim.keymap.set({ "n", "i", "s", "v" }, "<Up>", move_up, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "<C-p>", move_up, { buffer = buf, nowait = true })

  vim.keymap.set({ "n", "i", "s", "v" }, "<Down>", move_down, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "<C-n>", move_down, { buffer = buf, nowait = true })

  vim.keymap.set({ "n", "i", "s", "v" }, "<Left>", function()
    jump_column(1)
  end, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "<Right>", function()
    jump_column(2)
  end, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "<Tab>", function()
    jump_section(1)
  end, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "<S-Tab>", function()
    jump_section(-1)
  end, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "j", move_down, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "k", move_up, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "h", function()
    jump_column(1)
  end, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "l", function()
    jump_column(2)
  end, { buffer = buf, nowait = true })

  vim.keymap.set({ "n", "i", "s", "v" }, "<CR>", function()
    Homescreen.activate_selection()
  end, { buffer = buf, nowait = true })

  -- NOTE: plain (non-expr) mappings -- on_click switches buffers/windows,
  -- which Neovim forbids during <expr> mapping evaluation
  -- ("not allowed to change text or change window").
  local function homescreen_mouse_fallback()
    local mouse = vim.fn.getmousepos()
    if mouse and mouse.winid and mouse.winid > 0 and vim.api.nvim_win_is_valid(mouse.winid) then
      vim.api.nvim_set_current_win(mouse.winid)
      if mouse.line and mouse.line >= 1 then
        pcall(vim.api.nvim_win_set_cursor, mouse.winid, { mouse.line, math.max(0, (mouse.column or 1) - 1) })
      end
    end
  end
  vim.keymap.set({ "n", "i", "s", "v" }, "<LeftMouse>", function()
    if Homescreen.on_click() == false then
      homescreen_mouse_fallback()
    end
  end, { buffer = buf, nowait = true })

  vim.keymap.set({ "n", "i", "s", "v" }, "<2-LeftMouse>", function()
    if Homescreen.on_click() == false then
      homescreen_mouse_fallback()
    end
  end, { buffer = buf, nowait = true })

  vim.keymap.set({ "n", "i", "s", "v" }, "<MouseMove>", function()
    local ok_m, mouse = pcall(vim.fn.getmousepos)
    if not ok_m then
      return
    end
    local box = find_hitbox_at(mouse)
    local new_id = box and box.id or nil
    if new_id ~= Homescreen.hover_id then
      Homescreen.hover_id = new_id
      pcall(Homescreen.render)
    end
  end, { buffer = buf, nowait = true, silent = true })

  -- Escape key: exit insert mode, or do nothing in normal mode
  vim.keymap.set({ "i", "s" }, "<Esc>", function()
    vim.cmd("stopinsert")
  end, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "v" }, "<Esc>", "<nop>", { buffer = buf, nowait = true })

  -- Leaving the dashboard must always be possible by keyboard:
  -- Ctrl+W (close file) / Ctrl+B (sidebar) / Ctrl+` (terminal) / Ctrl+P
  -- (shortcuts) are global maps in minimal_keys, but here the homescreen
  -- is in a window where find_editor_win() returns the homescreen window
  -- itself, so close_buffer() no-ops ("homescreen -> return") and nothing
  -- happens. Forward them explicitly in this buffer.
  vim.keymap.set({ "n", "i", "s", "v" }, "<C-w>", "<nop>", { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "<C-b>", function()
    -- From the dashboard, Ctrl+B must land in the editor with the sidebar
    -- toggled (not focus the editor first and then miss the toggle).
    local ed = find_editor_win()
    if ed and vim.api.nvim_win_is_valid(ed) then
      vim.api.nvim_set_current_win(ed)
    end
    local k = get_keys()
    if k.toggle_tree then
      k.toggle_tree()
    end
  end, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "<C-`>", function()
    local ed = find_editor_win()
    if ed and vim.api.nvim_win_is_valid(ed) then
      vim.api.nvim_set_current_win(ed)
    end
    minimal_terminal.toggle_terminal()
  end, { buffer = buf, nowait = true })

  -- Action hotkeys (only the actions shown on screen)
  vim.keymap.set({ "n", "i", "s", "v" }, "c", function()
    local ok_s, sess = pcall(require, "minimal_session")
    if ok_s and sess and sess.continue_last_session then
      sess.continue_last_session()
    end
  end, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "n", function()
    M.homescreen_new_file()
  end, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "o", function()
    get_pickers().open_folder_picker()
  end, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "s", function()
    minimal_panels.open_project_search()
  end, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "t", function()
    minimal_themes.open_theme_picker()
  end, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, ",", function()
    require("minimal_settings").open()
  end, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "q", function()
    get_keys().quit_minimal()
  end, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "F", function()
    local ok, feat = pcall(require, "minimal_features")
    if ok and feat and feat.open_fast_open then
      feat.open_fast_open()
    end
  end, { buffer = buf, nowait = true })

  for i = 1, 3 do
    vim.keymap.set({ "n", "i", "s", "v" }, tostring(i), function()
      local rf = Homescreen.recent_files and Homescreen.recent_files[i]
      open_recent_file_path(rf)
    end, { buffer = buf, nowait = true })
  end

  for i = 1, 3 do
    vim.keymap.set({ "n", "i", "s", "v" }, tostring(3 + i), function()
      local proj = Homescreen.recent_projects and Homescreen.recent_projects[i]
      if proj and proj.path then
        get_pickers().open_workspace_folder(proj.path)
      end
    end, { buffer = buf, nowait = true })
  end

  -- Any other printable key does nothing on the home screen.
  -- Only the action keys above, arrows, and mouse clicks act.
  -- A new file opens only with `n`, Ctrl+W, or Enter on "New File".
  for c = 32, 126 do
    local ch = string.char(c)
    if not ch:match("[cnostqFhjkl,123456]") then
      vim.keymap.set({ "n", "i", "s", "v" }, ch, "<nop>", { buffer = buf, nowait = true, silent = true })
    end
  end
  -- Letters with no action also do nothing.
  for _, ch in ipairs({
    "a",
    "b",
    "d",
    "e",
    "f",
    "g",
    "i",
    "m",
    "p",
    "r",
    "u",
    "v",
    "w",
    "x",
    "y",
    "z",
    "A",
    "B",
    "C",
    "D",
    "E",
    "G",
    "H",
    "I",
    "J",
    "K",
    "L",
    "M",
    "N",
    "O",
    "P",
    "Q",
    "R",
    "S",
    "T",
    "U",
    "V",
    "W",
    "X",
    "Y",
    "Z",
  }) do
    vim.keymap.set({ "n", "i", "s", "v" }, ch, "<nop>", { buffer = buf, nowait = true, silent = true })
  end
end

local _home_refresh_timer = nil
local function _stop_home_refresh()
  if _home_refresh_timer then
    pcall(function()
      _home_refresh_timer:stop()
    end)
    pcall(function()
      _home_refresh_timer:close()
    end)
    _home_refresh_timer = nil
  end
end

local function _start_home_refresh()
  _stop_home_refresh()
  local uv = vim.uv or vim.loop
  if not uv then
    return
  end
  _home_refresh_timer = uv.new_timer()
  _home_refresh_timer:start(
    30000,
    30000,
    vim.schedule_wrap(function()
      local buf = Homescreen.buf
      if not buf or not vim.api.nvim_buf_is_valid(buf) then
        _stop_home_refresh()
        return
      end
      local visible = false
      for _, w in ipairs(vim.api.nvim_list_wins()) do
        if vim.api.nvim_win_is_valid(w) and vim.api.nvim_win_get_buf(w) == buf then
          visible = true
          break
        end
      end
      if visible then
        pcall(Homescreen.render)
      else
        _stop_home_refresh()
      end
    end)
  )
end

M.open_homescreen = function()
  if not Homescreen.buf or not vim.api.nvim_buf_is_valid(Homescreen.buf) then
    -- Clear any stale phantom buffer named "minimal" so nvim_buf_set_name never fails with E95.
    for _, b in ipairs(vim.api.nvim_list_bufs()) do
      if vim.api.nvim_buf_is_valid(b) then
        local bname = vim.api.nvim_buf_get_name(b)
        if
          (bname == "minimal" or vim.fn.fnamemodify(bname, ":t") == "minimal")
          and vim.fn.filereadable(bname) ~= 1
          and not vim.bo[b].modified
        then
          local lc = vim.api.nvim_buf_line_count(b)
          local l1 = (lc >= 1) and (vim.api.nvim_buf_get_lines(b, 0, 1, false)[1] or "") or ""
          if lc <= 1 and l1 == "" then
            pcall(vim.api.nvim_buf_delete, b, { force = true })
          end
        end
      end
    end
    Homescreen.buf = vim.api.nvim_create_buf(false, true)
    vim.b[Homescreen.buf].is_homescreen = true
    vim.bo[Homescreen.buf].filetype = "minimal_home"
    vim.bo[Homescreen.buf].buftype = "nofile"
    vim.bo[Homescreen.buf].bufhidden = "wipe"
    vim.bo[Homescreen.buf].swapfile = false
    vim.bo[Homescreen.buf].undolevels = -1
    vim.bo[Homescreen.buf].buflisted = false
    pcall(vim.api.nvim_buf_set_name, Homescreen.buf, "minimal")
    Homescreen.setup_keymaps(Homescreen.buf)
  else
    vim.b[Homescreen.buf].is_homescreen = true
    vim.bo[Homescreen.buf].filetype = "minimal_home"
    vim.bo[Homescreen.buf].buftype = "nofile"
    vim.bo[Homescreen.buf].buflisted = false
  end

  local ed = find_editor_win()
  if not ed or not vim.api.nvim_win_is_valid(ed) then
    if Homescreen.buf and vim.api.nvim_buf_is_valid(Homescreen.buf) then
      for _, w in ipairs(vim.api.nvim_list_wins()) do
        if vim.api.nvim_win_is_valid(w) and vim.api.nvim_win_get_buf(w) == Homescreen.buf then
          ed = w
          break
        end
      end
    end
  end
  if not ed or not vim.api.nvim_win_is_valid(ed) then
    vim.cmd("aboveleft split")
    ed = vim.api.nvim_get_current_win()
  end

  vim.api.nvim_win_set_buf(ed, Homescreen.buf)
  if vim.api.nvim_get_current_win() ~= ed and vim.api.nvim_win_is_valid(ed) then
    vim.api.nvim_set_current_win(ed)
  end

  -- Clean up any empty unnamed scratch/orphan buffers left over
  for _, b in ipairs(vim.api.nvim_list_bufs()) do
    if vim.api.nvim_buf_is_valid(b) and b ~= Homescreen.buf then
      local bname = vim.api.nvim_buf_get_name(b)
      local bft = vim.bo[b].filetype
      local bbt = vim.bo[b].buftype
      if bname == "" and (bbt == "" or bbt == "nofile") and (bft == "" or bft == "minimal_home") then
        local line_count = vim.api.nvim_buf_line_count(b)
        if line_count <= 1 then
          local lines = vim.api.nvim_buf_get_lines(b, 0, 1, false)
          if not lines[1] or lines[1] == "" then
            vim.bo[b].buflisted = false
            pcall(vim.api.nvim_buf_delete, b, { force = true })
          end
        end
      end
    end
  end

  -- Invisible gutter exactly matching the editor width (see
  -- minimal_homescreen_statuscolumn): no digits on the dashboard, and
  -- switching homescreen <-> file never shifts content horizontally.
  vim.wo[ed].number = false
  vim.wo[ed].relativenumber = false
  vim.wo[ed].cursorline = false
  vim.wo[ed].signcolumn = "no"
  vim.wo[ed].statuscolumn = "%!v:lua.require('minimal_folding').minimal_homescreen_statuscolumn()"
  vim.wo[ed].wrap = false
  vim.wo[ed].spell = false
  vim.wo[ed].list = false
  vim.wo[ed].foldenable = false
  vim.wo[ed].foldcolumn = "0"
  vim.wo[ed].foldmethod = "manual"
  vim.wo[ed].scrolloff = 0
  vim.wo[ed].sidescrolloff = 0

  vim.cmd("stopinsert")
  if ui_state.set_picker_cursor then
    ui_state.set_picker_cursor("HomescreenCursorHidden")
  end
  if _G.sync_top_tabline then
    pcall(_G.sync_top_tabline)
  end
  Homescreen.render()
  if not vim.g._minimal_reload_restore then
    local ok_u, uim = pcall(require, "minimal_ui")
    if ok_u and uim and uim.fade_in_window then
      pcall(uim.fade_in_window, ed, 0)
    end
  end
  _start_home_refresh()
end

vim.api.nvim_create_user_command("Minimal", function()
  M.open_homescreen()
end, {})
vim.api.nvim_create_user_command("Home", function()
  M.open_homescreen()
end, {})
vim.keymap.set({ "n", "i", "v", "s" }, "<C-M-h>", function()
  M.open_homescreen()
end, { desc = "Go to Minimal Homescreen" })

local last_home_w, last_home_h = 0, 0
safe_autocmd({ "VimResized", "WinResized" }, {
  callback = function()
    if Homescreen.buf and vim.api.nvim_buf_is_valid(Homescreen.buf) then
      for _, w in ipairs(vim.api.nvim_list_wins()) do
        if vim.api.nvim_win_is_valid(w) and vim.api.nvim_win_get_buf(w) == Homescreen.buf then
          local cw = vim.api.nvim_win_get_width(w)
          local ch = vim.api.nvim_win_get_height(w)
          if cw ~= last_home_w or ch ~= last_home_h then
            last_home_w, last_home_h = cw, ch
            Homescreen.render()
          end
          break
        end
      end
    end
  end,
})

safe_autocmd("WinScrolled", {
  callback = function()
    if Homescreen.buf and vim.api.nvim_buf_is_valid(Homescreen.buf) then
      local w = vim.api.nvim_get_current_win()
      if w and vim.api.nvim_win_is_valid(w) and vim.api.nvim_win_get_buf(w) == Homescreen.buf then
        lock_homescreen_scroll(w)
      end
    end
  end,
})

safe_autocmd("BufEnter", {
  callback = function(args)
    local buf = args.buf
    if not buf or not vim.api.nvim_buf_is_valid(buf) then
      return
    end
    local ft = vim.bo[buf].filetype
    local bt = vim.bo[buf].buftype
    if ft == "minimal_home" or vim.b[buf].is_homescreen then
      enforce_homescreen_state(vim.api.nvim_get_current_win())
    elseif bt == "" and ft ~= "NvimTree" and ft ~= "color-picker" and not vim.b[buf].is_picker then
      local win = vim.api.nvim_get_current_win()
      if win and vim.api.nvim_win_is_valid(win) and vim.api.nvim_win_get_config(win).relative == "" then
        local ch = get_chrome()
        if ch and ch.sync_window_editor_options then
          ch.sync_window_editor_options(win)
        else
          local p = minimal_prefs.prefs or minimal_prefs.defaults or {}
          vim.wo[win].number = (p.lineNumbers ~= "off")
          vim.wo[win].relativenumber = (p.lineNumbers == "relative")
          vim.wo[win].cursorline = (p.cursorLineHighlight ~= false)
          vim.wo[win].signcolumn = p.signColumn or "yes:1"
          vim.wo[win].scrolloff = tonumber(p.scrollOff) or 2
          vim.wo[win].wrap = (not vim.b[buf].minimal_large_file) and (p.wrap ~= false)
          vim.bo[buf].fixeol = (p.insertFinalNewline ~= false)
        end
      end
    end
  end,
})

M.open = M.open_homescreen

_G.apply_homescreen_highlights = function()
  pcall(ensure_home_extra_hls)
  if Homescreen.buf and vim.api.nvim_buf_is_valid(Homescreen.buf) then
    for _, w in ipairs(vim.api.nvim_list_wins()) do
      if vim.api.nvim_win_is_valid(w) and vim.api.nvim_win_get_buf(w) == Homescreen.buf then
        pcall(Homescreen.render)
        break
      end
    end
  end
end

safe_autocmd("ColorScheme", {
  callback = function()
    if _G.apply_homescreen_highlights then
      pcall(_G.apply_homescreen_highlights)
    end
  end,
})

safe_autocmd({ "WinEnter", "BufWinEnter", "FocusGained", "ModeChanged", "TermClose" }, {
  callback = function()
    local cur = vim.api.nvim_get_current_win()
    if cur and vim.api.nvim_win_is_valid(cur) then
      local b = vim.api.nvim_win_get_buf(cur)
      if b and vim.api.nvim_buf_is_valid(b) and (vim.bo[b].filetype == "minimal_home" or vim.b[b].is_homescreen) then
        pcall(ensure_home_extra_hls)
        enforce_homescreen_state(cur)
      end
    end
  end,
})

return M
