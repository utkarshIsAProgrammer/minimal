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
local minimal_terminal = setmetatable({}, {
  __index = function(_, k)
    return require("minimal_terminal")[k]
  end,
})
local ui_state = require("minimal_ui_state")
local minimal_themes = require("minimal_themes")
local minimal_panels = setmetatable({}, {
  __index = function(_, k)
    return require("minimal_panels")[k]
  end,
})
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

-- Rounded hairline line-art lowercase "minimal" logo (solid theme color, uniform 2-space kerning)
local banner_lines = {
  "         ╷         ╷                  ╷",
  "                                      │",
  "╭──┬──╮  ╷  ╭───╮  ╷  ╭──┬──╮  ╭───╮  │",
  "│  │  │  │  │   │  │  │  │  │  ╭───┤  │",
  "╵  ╵  ╵  ╵  ╵   ╵  ╵  ╵  ╵  ╵  ╰───╯  ╵",
}

local home_actions = {
  {
    key = "n",
    label = "New File",
    tone = "new",
    action = function()
      M.homescreen_new_file()
    end,
  },
  {
    key = "F",
    label = "Fast Open",
    tone = "fast",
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
    tone = "open",
    action = function()
      get_pickers().open_folder_picker()
    end,
  },
  {
    key = "s",
    label = "Search",
    tone = "search",
    action = function()
      minimal_panels.open_project_search()
    end,
  },
  {
    key = "t",
    label = "Themes",
    tone = "themes",
    action = function()
      minimal_themes.open_theme_picker()
    end,
  },
  {
    key = ",",
    label = "Settings",
    tone = "settings",
    action = function()
      require("minimal_settings").open()
    end,
  },
  {
    key = "q",
    label = "Quit",
    tone = "quit",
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
  local buf_before = vim.api.nvim_get_current_buf()
  vim.cmd("enew")
  local buf_after = vim.api.nvim_get_current_buf()
  if buf_before ~= buf_after and old_hbuf and vim.api.nvim_buf_is_valid(old_hbuf) then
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
  local ed = find_editor_win()
  if ed and vim.api.nvim_win_is_valid(ed) then
    vim.api.nvim_set_current_win(ed)
  end
  vim.cmd("silent! edit " .. vim.fn.fnameescape(rf))
  local new_buf = vim.api.nvim_get_current_buf()
  if old_hbuf and vim.api.nvim_buf_is_valid(old_hbuf) and new_buf ~= old_hbuf then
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

M.open_recent_menu = function()
  local ok_sess, sess = pcall(require, "minimal_session")
  local recent = Homescreen.get_recent_files and Homescreen.get_recent_files() or {}
  local projects = (ok_sess and type(sess) == "table" and sess.get_recent_projects) and sess.get_recent_projects(8) or {}

  local choices = {}
  for _, f in ipairs(recent) do
    table.insert(choices, {
      kind = "file",
      path = f,
      label = "File: " .. vim.fn.fnamemodify(f, ":t") .. "  (" .. vim.fn.fnamemodify(f, ":~:.:h") .. ")",
    })
  end
  for _, p in ipairs(projects) do
    local ppath = (type(p) == "table") and p.path or p
    local pname = (type(p) == "table") and p.name or vim.fn.fnamemodify(ppath, ":t")
    if pname == "" then pname = ppath end
    table.insert(choices, {
      kind = "project",
      path = ppath,
      label = "Project: " .. pname .. "  (" .. vim.fn.fnamemodify(ppath, ":~") .. ")",
    })
  end

  if #choices == 0 then
    vim.notify("No recent files or projects", vim.log.levels.INFO)
    return
  end

  vim.ui.select(choices, {
    prompt = "Recent files and projects",
    format_item = function(item) return item.label end,
  }, function(choice)
    if not choice then return end
    if choice.kind == "file" then
      open_recent_file_path(choice.path)
    elseif choice.kind == "project" then
      get_pickers().open_workspace_folder(choice.path)
    end
  end)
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

  -- Solid single theme color across the shadowless MINIMAL ASCII banner
  local rule_fg = blend_rgb(norm_bg, muted_fg, is_light and 0.28 or 0.34)
  for i = 1, 7 do
    pcall(vim.api.nvim_set_hl, 0, "MinimalHomeBanner" .. i, { fg = accent1, bold = true })
  end

  local hover_bg = vis_hl.bg or blend_rgb(norm_bg, accent1, is_light and 0.11 or 0.16)
  local sel_bg = blend_rgb(norm_bg, accent1, is_light and 0.07 or 0.09)
  local border_fg = blend_rgb(norm_bg, muted_fg, is_light and 0.48 or 0.58)
  local track_fg = blend_rgb(norm_bg, muted_fg, is_light and 0.38 or 0.45)
  local label_fg = blend_rgb(norm_bg, norm_fg, is_light and 0.82 or 0.88)
  local label_active_fg = blend_rgb(norm_fg, is_light and 0x000000 or 0xffffff, is_light and 0.28 or 0.42)
  local key_muted_fg = blend_rgb(norm_bg, muted_fg, is_light and 0.72 or 0.78)
  local footer_fg = blend_rgb(norm_bg, muted_fg, is_light and 0.76 or 0.82)
  local boot_fg = blend_rgb(norm_bg, muted_fg, is_light and 0.52 or 0.56)

  -- Single unified theme color for all quick actions (matches the solid logo color)
  local act_lbl_idle = blend_rgb(norm_fg, accent1, is_light and 0.30 or 0.35)
  local act_lbl_active = blend_rgb(accent1, is_light and 0x000000 or 0xffffff, is_light and 0.12 or 0.24)
  for _, tone in ipairs({ "continue", "new", "fast", "recent", "open", "search", "themes", "settings", "quit" }) do
    local cap = tone:sub(1, 1):upper() .. tone:sub(2)
    pcall(vim.api.nvim_set_hl, 0, "MinimalHomeActLabel" .. cap, { fg = act_lbl_idle })
    pcall(vim.api.nvim_set_hl, 0, "MinimalHomeActLabelActive" .. cap, { fg = act_lbl_active, bg = sel_bg, bold = true })
    pcall(vim.api.nvim_set_hl, 0, "MinimalHomeActKey" .. cap, { fg = accent1 })
    pcall(vim.api.nvim_set_hl, 0, "MinimalHomeActKeyActive" .. cap, { fg = accent1, bg = sel_bg, bold = true })
    pcall(vim.api.nvim_set_hl, 0, "MinimalHomeActBar" .. cap, { fg = accent1, bg = sel_bg, bold = true })
  end

  pcall(vim.api.nvim_set_hl, 0, "MinimalHomeTitle", { fg = accent1, bold = true })
  pcall(vim.api.nvim_set_hl, 0, "MinimalHomeRule", { fg = rule_fg })
  pcall(vim.api.nvim_set_hl, 0, "MinimalHomeSection", { fg = blend_rgb(norm_bg, muted_fg, is_light and 0.68 or 0.72) })
  pcall(vim.api.nvim_set_hl, 0, "MinimalHomeGreeting", { fg = blend_rgb(norm_bg, muted_fg, is_light and 0.72 or 0.76) })
  pcall(vim.api.nvim_set_hl, 0, "MinimalHomeSpark", { fg = blend_rgb(norm_bg, accent1, is_light and 0.68 or 0.72) })
  pcall(vim.api.nvim_set_hl, 0, "MinimalHomeWarn", { fg = (vim.api.nvim_get_hl(0, { name = "DiagnosticWarn", link = false }) or {}).fg or (is_light and 0xb57614 or 0xd09214) })
  pcall(vim.api.nvim_set_hl, 0, "MinimalHomeItem", { fg = label_fg })
  pcall(vim.api.nvim_set_hl, 0, "MinimalHomeItemActive", { fg = label_active_fg, bg = sel_bg, bold = true })
  pcall(vim.api.nvim_set_hl, 0, "MinimalHomeItemKey", { fg = key_muted_fg })
  pcall(vim.api.nvim_set_hl, 0, "MinimalHomeItemKeyActive", { fg = accent1, bg = sel_bg, bold = true })

  pcall(vim.api.nvim_set_hl, 0, "MinimalHomeCardBorder", { fg = border_fg })
  pcall(vim.api.nvim_set_hl, 0, "MinimalHomeCardSep", { fg = border_fg })
  pcall(vim.api.nvim_set_hl, 0, "MinimalHomeSelBar", { fg = accent1, bg = sel_bg, bold = true })
  pcall(vim.api.nvim_set_hl, 0, "MinimalHomeSelBg", { bg = sel_bg })
  pcall(vim.api.nvim_set_hl, 0, "HomescreenCursorHidden", { blend = 100, nocombine = true, fg = sel_bg, bg = sel_bg })
  pcall(vim.api.nvim_set_hl, 0, "MinimalHomeLabel", { fg = label_fg })
  pcall(vim.api.nvim_set_hl, 0, "MinimalHomeLabelActive", { fg = label_active_fg, bg = sel_bg, bold = true })
  pcall(vim.api.nvim_set_hl, 0, "MinimalHomeKeyMuted", { fg = key_muted_fg })
  pcall(vim.api.nvim_set_hl, 0, "MinimalHomeKeyActive", { fg = accent1, bg = sel_bg, bold = true })
  pcall(vim.api.nvim_set_hl, 0, "MinimalHomeCount", { fg = key_muted_fg })
  pcall(vim.api.nvim_set_hl, 0, "MinimalHomeCountActive", { fg = key_muted_fg, bg = sel_bg })
  pcall(vim.api.nvim_set_hl, 0, "MinimalHomeGoalFill", { fg = ok_fg, bold = true })
  pcall(vim.api.nvim_set_hl, 0, "MinimalHomeGoalMid", { fg = blend_rgb(ok_fg, accent1, 0.55), bold = true })
  pcall(vim.api.nvim_set_hl, 0, "MinimalHomeGoalEmpty", { fg = track_fg })
  pcall(vim.api.nvim_set_hl, 0, "MinimalHomeGit", { fg = accent1 })
  pcall(vim.api.nvim_set_hl, 0, "MinimalHomeFooter", { fg = footer_fg })
  pcall(vim.api.nvim_set_hl, 0, "MinimalHomeBoot", { fg = boot_fg })
  pcall(vim.api.nvim_set_hl, 0, "MinimalHomeHover", { bg = hover_bg })
  pcall(vim.api.nvim_set_hl, 0, "MinimalHomeContinue", { fg = ok_fg })
  pcall(vim.api.nvim_set_hl, 0, "MinimalHomeContinueActive", { fg = ok_fg, bg = sel_bg, bold = true })
  pcall(vim.api.nvim_set_hl, 0, "MinimalHomeToday", { fg = norm_fg, bold = true })
  -- Ensure legacy groups remain well-defined even on themes that omit them (e.g. cosmos)
  pcall(vim.api.nvim_set_hl, 0, "MinimalHomeKey", { fg = accent1 })
  pcall(vim.api.nvim_set_hl, 0, "MinimalHomeDesc", { fg = label_fg })
  pcall(vim.api.nvim_set_hl, 0, "MinimalHomeHint", { fg = footer_fg })
  pcall(vim.api.nvim_set_hl, 0, "MinimalHomeHeader", { fg = accent1, bold = true })
  pcall(vim.api.nvim_set_hl, 0, "MinimalHomeRecent", { fg = label_fg })
  pcall(vim.api.nvim_set_hl, 0, "MinimalHomeTagline", { fg = footer_fg })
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
  local spacious = (win_h >= 26)

  -- Gather session & recent data (avoid eagerly loading minimal_session during first paint)
  local sess = package.loaded["minimal_session"]
  local sess_ok = (type(sess) == "table")
  local sess_info = (sess_ok and sess.has_restorable_session) and sess.has_restorable_session(cwd)
    or { ok = false, count = 0 }
  Homescreen.session_info = sess_info

  local actions = {}
  if sess_info.ok then
    table.insert(actions, {
      key = "c",
      label = "Continue Session",
      meta = (sess_info.count and sess_info.count > 0) and (" · " .. tostring(sess_info.count)) or "",
      tone = "continue",
      is_continue = true,
      action = function()
        local ok_s, s = pcall(require, "minimal_session")
        if ok_s and type(s) == "table" and s.continue_last_session then
          s.continue_last_session(cwd)
        end
      end,
    })
  end
  for _, a in ipairs(home_actions) do
    table.insert(actions, a)
  end

  local projects = (sess_ok and sess.get_recent_projects) and sess.get_recent_projects(3) or {}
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

  local function add_hitbox(l_idx, id, s_vcol, e_vcol, s_byte, e_byte, run, cursor_col)
    raw_hitboxes[l_idx] = raw_hitboxes[l_idx] or {}
    table.insert(raw_hitboxes[l_idx], {
      s_col = s_vcol,
      e_col = e_vcol,
      id = id,
      run = run,
      cursor_col = cursor_col,
    })
    if id and Homescreen.hover_id == id then
      table.insert(line_hover_spans, { l_idx, s_byte, e_byte, "MinimalHomeHover" })
    end
  end

  -- Calm time-of-day greeting helper
  local function get_greeting_line()
    local t = os.date("*t")
    local h = t and t.hour or 12
    local greet = (h >= 5 and h < 12) and "Good Morning"
      or ((h >= 12 and h < 17) and "Good Afternoon" or ((h >= 17 and h < 22) and "Good Evening" or "Late Night"))
    local date_s = os.date("%a, %d %b")
    return greet .. "  ·  " .. date_s
  end

  -- Delicate 7-day activity sparkline (only shown when there is recorded activity)
  local function build_sparkline(hist)
    if type(hist) ~= "table" or #hist == 0 then
      return ""
    end
    local max_v = 0
    for i = 1, #hist do
      local v = tonumber(hist[i]) or 0
      if v > max_v then max_v = v end
    end
    if max_v <= 0 then
      return ""
    end
    local blocks = { "▁", "▂", "▃", "▄", "▅", "▆", "▇", "█" }
    local out = {}
    for i = 1, #hist do
      local v = math.max(0, tonumber(hist[i]) or 0)
      local idx = (v <= 0) and 1 or math.min(8, math.max(2, math.floor((v / max_v) * 7 + 1.5)))
      out[i] = blocks[idx]
    end
    return table.concat(out)
  end

  -- Register ordered selectable items: actions (col 1), recent files (col 2), projects (col 2)
  for row_i, a in ipairs(actions) do
    table.insert(selectable_items, { col = 1, section = "act", row_in_col = row_i, id = "act_" .. a.key, run = a.action })
  end
  for i, rf in ipairs(Homescreen.recent_files) do
    table.insert(selectable_items, {
      col = 2,
      section = "file",
      row_in_col = i,
      id = "file_" .. i,
      run = function()
        open_recent_file_path(rf)
      end,
    })
  end
  for i, p in ipairs(projects) do
    table.insert(selectable_items, {
      col = 2,
      section = "proj",
      row_in_col = #Homescreen.recent_files + i,
      id = "proj_" .. i,
      run = function()
        get_pickers().open_workspace_folder(p.path)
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

  -- Quick lookup from item id -> global selectable index
  local item_idx_by_id = {}
  for idx, it in ipairs(selectable_items) do
    item_idx_by_id[it.id] = idx
  end

  local has_right = (#Homescreen.recent_files > 0 or #projects > 0)
  local two_col = has_right and (win_w >= 72)
  local total_w = two_col and math.min(67, win_w - 6) or math.min(38, math.max(24, win_w - 6))
  local outer_pad = math.max(0, math.floor((win_w - total_w) / 2))
  local outer_s = string.rep(" ", outer_pad)
  -- Symmetric 4-space open-air column gap (pure whitespace, no divider mark)
  local divider_s = "     "
  local divider_w = vim.fn.strdisplaywidth(divider_s)
  local col_l_w = two_col and math.floor((total_w - divider_w) / 2) or total_w
  local col_r_w = two_col and (total_w - col_l_w - divider_w) or total_w
  local inner_w = math.max(18, col_l_w - 4)
  local inner_pad = outer_pad + 3
  local inner_s = string.rep(" ", inner_pad)

  -- Active focus / daily stats metadata (never eagerly require heavy modules on frame 0)
  local focus_txt = ""
  do
    local ch = package.loaded["minimal_chrome"]
    local fs = (type(ch) == "table" and ch._focus_state) or nil
    if fs and fs.active then
      local pomo = fs.pomo or {}
      local task = (fs.task and vim.trim(fs.task) ~= "") and vim.trim(fs.task) or "Focus"
      if pomo.running and pomo.phase == "work" then
        local rem = (pomo.ends_at and pomo.ends_at > 0) and math.max(0, pomo.ends_at - os.time())
          or (pomo.remaining or 0)
        focus_txt = string.format("● %s · %d:%02d", task, math.floor(rem / 60), rem % 60)
      else
        focus_txt = "● " .. task
      end
    end
  end
  local feat = package.loaded["minimal_features"]
  local st = (type(feat) == "table" and feat.daily_stats) and select(2, pcall(feat.daily_stats)) or nil
  if not feat and not Homescreen._deferred_stats_scheduled then
    Homescreen._deferred_stats_scheduled = true
    vim.defer_fn(function()
      if pcall(require, "minimal_features") then
        pcall(Homescreen.render)
      end
    end, 80)
  end
  local work_sec = math.max(0, (type(st) == "table" and tonumber(st.work_sec)) or 0)
  local work_str = (work_sec > 0 and type(st) == "table" and st.work) or ""
  local spark_str = (type(st) == "table") and build_sparkline(st.history_7d) or ""

  -- 1. Rounded hairline line-art "minimal" logo + warm greeting
  do
    local bw = vim.fn.strdisplaywidth(banner_lines[1])
    if win_w >= bw + 2 then
      local b_pad = math.max(0, math.floor((win_w - bw) / 2))
      local b_pad_s = string.rep(" ", b_pad)
      for row_i, bl in ipairs(banner_lines) do
        table.insert(content_lines, b_pad_s .. bl)
        table.insert(hl_spans, { #content_lines, b_pad, -1, "MinimalHomeBanner" .. row_i })
      end
    else
      local title = "minimal"
      local t_pad = math.max(0, math.floor((win_w - #title) / 2))
      table.insert(content_lines, string.rep(" ", t_pad) .. title)
      table.insert(hl_spans, { #content_lines, t_pad, t_pad + #title, "MinimalHomeTitle" })
    end

    local greet = get_greeting_line()
    local g_pad = math.max(0, math.floor((win_w - vim.fn.strdisplaywidth(greet)) / 2))
    table.insert(content_lines, "")
    table.insert(content_lines, string.rep(" ", g_pad) .. greet)
    table.insert(hl_spans, { #content_lines, g_pad, g_pad + #greet, "MinimalHomeGreeting" })
  end

  -- Helper: build a single formatted column cell with exact byte spans & hitbox info
  local function build_action_cell(a, w)
    local id = "act_" .. a.key
    local is_sel = (Homescreen.active_idx == item_idx_by_id[id])
    local tone = a.tone or (a.is_continue and "continue" or "new")
    local cap = tone:sub(1, 1):upper() .. tone:sub(2)
    local ptr = "   "
    local lbl = a.label
    local meta = a.meta or ""
    local key_s = a.key
    local tail = " "
    local inner = math.max(6, w - 4)
    local kw = vim.fn.strdisplaywidth(key_s)
    local lw = vim.fn.strdisplaywidth(lbl) + vim.fn.strdisplaywidth(meta)
    local max_lw = math.max(4, inner - kw - 2)
    if lw > max_lw then
      meta = ""
      if vim.fn.strdisplaywidth(lbl) > max_lw then
        lbl = vim.fn.strcharpart(lbl, 0, math.max(3, max_lw - 1)) .. "…"
      end
      lw = vim.fn.strdisplaywidth(lbl)
    end
    local gap = string.rep(" ", math.max(2, inner - lw - kw))
    local text = ptr .. lbl .. meta .. gap .. key_s .. tail
    local b_ptr = #ptr
    local b_lbl = b_ptr + #lbl
    local b_meta = b_lbl + #meta
    local b_key0 = b_meta + #gap
    local b_key1 = b_key0 + #key_s
    local b_end = #text
    local spans = {}
    if is_sel then
      table.insert(spans, { 1, b_end, "MinimalHomeSelBg" })
      table.insert(spans, { 1, b_ptr, "MinimalHomeActBar" .. cap })
    end
    table.insert(spans, { b_ptr, b_lbl, is_sel and ("MinimalHomeActLabelActive" .. cap) or ("MinimalHomeActLabel" .. cap) })
    if #meta > 0 then
      table.insert(spans, { b_lbl, b_meta, is_sel and "MinimalHomeCountActive" or "MinimalHomeCount" })
    end
    table.insert(spans, { b_key0, b_key1, is_sel and ("MinimalHomeActKeyActive" .. cap) or ("MinimalHomeActKey" .. cap) })
    return {
      text = text,
      disp_w = vim.fn.strdisplaywidth(text),
      spans = spans,
      id = id,
      run = a.action,
      cursor_off = b_ptr,
      legacy_action = a,
      hv_s = 1,
      hv_e = b_end,
    }
  end

  local function build_section_cell(title, w)
    local pad_l = "   "
    local avail = math.max(1, w - 3)
    local txt = title
    local tw = vim.fn.strdisplaywidth(txt)
    if tw > avail then
      txt = vim.fn.strcharpart(txt, 0, avail)
      tw = vim.fn.strdisplaywidth(txt)
    end
    local text = pad_l .. txt .. string.rep(" ", math.max(0, w - 3 - tw))
    return {
      text = text,
      disp_w = vim.fn.strdisplaywidth(text),
      spans = { { 3, 3 + #txt, "MinimalHomeSection" } },
    }
  end

  local function build_blank_cell(w)
    return { text = string.rep(" ", w), disp_w = w, spans = {} }
  end

  local function build_file_cell(rf, num_i, w)
    local id = "file_" .. num_i
    local is_sel = (Homescreen.active_idx == item_idx_by_id[id])
    local ptr = "   "
    local key_s = tostring(num_i)
    local tail = " "
    local inner = math.max(6, w - 4)
    local fname = vim.fn.fnamemodify(rf, ":t")
    local max_lw = math.max(4, inner - 1 - 2)
    if vim.fn.strdisplaywidth(fname) > max_lw then
      fname = vim.fn.strcharpart(fname, 0, math.max(3, max_lw - 1)) .. "…"
    end
    local lw = vim.fn.strdisplaywidth(fname)
    local gap = string.rep(" ", math.max(2, inner - lw - 1))
    local text = ptr .. fname .. gap .. key_s .. tail
    local b_ptr = #ptr
    local b_lbl = b_ptr + #fname
    local b_key0 = b_lbl + #gap
    local b_key1 = b_key0 + #key_s
    local b_end = #text
    local spans = {}
    if is_sel then
      table.insert(spans, { 1, b_end, "MinimalHomeSelBg" })
      table.insert(spans, { 1, b_ptr, "MinimalHomeSelBar" })
    end
    table.insert(spans, { b_ptr, b_lbl, is_sel and "MinimalHomeItemActive" or "MinimalHomeItem" })
    table.insert(spans, { b_key0, b_key1, is_sel and "MinimalHomeItemKeyActive" or "MinimalHomeItemKey" })
    return {
      text = text,
      disp_w = vim.fn.strdisplaywidth(text),
      spans = spans,
      id = id,
      run = function() open_recent_file_path(rf) end,
      cursor_off = b_ptr,
      legacy_file = rf,
      hv_s = 1,
      hv_e = b_end,
    }
  end

  local function build_project_cell(proj, num_i, w)
    local id = "proj_" .. num_i
    local is_sel = (Homescreen.active_idx == item_idx_by_id[id])
    local ptr = "   "
    local key_s = tostring(3 + num_i)
    local tail = " "
    local inner = math.max(6, w - 4)
    local g_info = get_home_git_summary(proj.path)
    local dot_s = (g_info and g_info.is_git) and "  ●" or ""
    local dot_hl = (g_info and g_info.is_git)
        and ((g_info.changed > 0) and "MinimalHomeWarn" or "MinimalHomeContinue")
      or "MinimalHomeItemKey"
    if is_sel and dot_s ~= "" then
      dot_hl = (g_info.changed > 0) and "MinimalHomeWarn" or "MinimalHomeContinueActive"
    end
    local dot_w = vim.fn.strdisplaywidth(dot_s)
    local pname = proj.name
    local max_lw = math.max(4, inner - 1 - 2 - dot_w)
    if vim.fn.strdisplaywidth(pname) > max_lw then
      pname = vim.fn.strcharpart(pname, 0, math.max(3, max_lw - 1)) .. "…"
    end
    local lw = vim.fn.strdisplaywidth(pname) + dot_w
    local gap = string.rep(" ", math.max(2, inner - lw - 1))
    local text = ptr .. pname .. dot_s .. gap .. key_s .. tail
    local b_ptr = #ptr
    local b_lbl = b_ptr + #pname
    local b_dot = b_lbl + #dot_s
    local b_key0 = b_dot + #gap
    local b_key1 = b_key0 + #key_s
    local b_end = #text
    local spans = {}
    if is_sel then
      table.insert(spans, { 1, b_end, "MinimalHomeSelBg" })
      table.insert(spans, { 1, b_ptr, "MinimalHomeSelBar" })
    end
    table.insert(spans, { b_ptr, b_lbl, is_sel and "MinimalHomeItemActive" or "MinimalHomeItem" })
    if dot_s ~= "" then
      table.insert(spans, { b_lbl, b_dot, dot_hl })
    end
    table.insert(spans, { b_key0, b_key1, is_sel and "MinimalHomeItemKeyActive" or "MinimalHomeItemKey" })
    return {
      text = text,
      disp_w = vim.fn.strdisplaywidth(text),
      spans = spans,
      id = id,
      run = function() get_pickers().open_workspace_folder(proj.path) end,
      cursor_off = b_ptr,
      hv_s = 1,
      hv_e = b_end,
    }
  end

  -- Build left & right column cell stacks
  local left_cells = { build_section_cell("Actions", col_l_w), build_blank_cell(col_l_w) }
  for _, a in ipairs(actions) do
    table.insert(left_cells, build_action_cell(a, col_l_w))
  end

  local right_cells = {}
  if two_col then
    if #Homescreen.recent_files > 0 then
      table.insert(right_cells, build_section_cell("Recent Files", col_r_w))
      table.insert(right_cells, build_blank_cell(col_r_w))
      for i, rf in ipairs(Homescreen.recent_files) do
        table.insert(right_cells, build_file_cell(rf, i, col_r_w))
      end
    end
    if #projects > 0 then
      if #right_cells > 0 then
        table.insert(right_cells, build_blank_cell(col_r_w))
      end
      table.insert(right_cells, build_section_cell("Projects", col_r_w))
      if #Homescreen.recent_files == 0 then
        table.insert(right_cells, build_blank_cell(col_r_w))
      end
      for i, p in ipairs(projects) do
        table.insert(right_cells, build_project_cell(p, i, col_r_w))
      end
    end
  end

  local function emit_cell_meta(l_idx, byte_off, vcol_off, cell)
    for _, sp in ipairs(cell.spans or {}) do
      table.insert(hl_spans, { l_idx, byte_off + sp[1], byte_off + sp[2], sp[3] })
    end
    if cell.id and cell.run then
      add_hitbox(
        l_idx,
        cell.id,
        vcol_off + 2,
        vcol_off + cell.disp_w,
        byte_off + (cell.hv_s or 1),
        byte_off + (cell.hv_e or #cell.text),
        cell.run,
        byte_off + (cell.cursor_off or 3)
      )
      if cell.legacy_action then
        raw_action_map[l_idx] = { action = cell.legacy_action, s_col = vcol_off + 2, e_col = vcol_off + cell.disp_w }
      end
      if cell.legacy_file then
        raw_recent_map[l_idx] = { path = cell.legacy_file, s_col = vcol_off + 2, e_col = vcol_off + cell.disp_w }
      end
    end
  end

  -- 2. Open-air two-column layout (pure symmetric whitespace)
  table.insert(content_lines, "")
  if spacious then
    table.insert(content_lines, "")
  end

  if two_col then
    local n_rows = math.max(#left_cells, #right_cells)
    for ri = 1, n_rows do
      local lc = left_cells[ri] or build_blank_cell(col_l_w)
      local rc = right_cells[ri] or build_blank_cell(col_r_w)
      local line = outer_s .. lc.text .. divider_s .. rc.text
      table.insert(content_lines, line)
      local l_idx = #content_lines
      emit_cell_meta(l_idx, outer_pad, outer_pad, lc)
      emit_cell_meta(l_idx, outer_pad + #lc.text + #divider_s, outer_pad + lc.disp_w + divider_w, rc)
    end
  else
    for _, lc in ipairs(left_cells) do
      table.insert(content_lines, outer_s .. lc.text)
      emit_cell_meta(#content_lines, outer_pad, outer_pad, lc)
    end
    if #Homescreen.recent_files > 0 then
      table.insert(content_lines, "")
      local hdr = build_section_cell("Recent Files", total_w)
      table.insert(content_lines, outer_s .. hdr.text)
      emit_cell_meta(#content_lines, outer_pad, outer_pad, hdr)
      for i, rf in ipairs(Homescreen.recent_files) do
        local c = build_file_cell(rf, i, total_w)
        table.insert(content_lines, outer_s .. c.text)
        emit_cell_meta(#content_lines, outer_pad, outer_pad, c)
      end
    end
  end

  table.insert(content_lines, "")
  if spacious then
    table.insert(content_lines, "")
  end

  -- 3. Quiet productive status strip (cwd · branch · optional focus/activity) + centered boot time
  do
    local cwd_short = vim.fn.fnamemodify(cwd, ":~")
    if vim.fn.strdisplaywidth(cwd_short) > 28 then
      cwd_short = "…" .. vim.fn.strcharpart(cwd_short, math.max(0, vim.fn.strchars(cwd_short) - 26))
    end
    local git_info = get_home_git_summary(cwd)
    local segs = { { txt = cwd_short, hl = "MinimalHomeFooter", id = "footer_folder", run = function() get_pickers().open_folder_picker() end } }
    if git_info and git_info.is_git then
      local ch_str = (git_info.changed > 0) and (" · " .. git_info.changed .. " changed") or " · clean"
      table.insert(segs, { txt = git_info.branch .. ch_str, hl = "MinimalHomeGit", id = "footer_git", run = function() minimal_panels.open_git_panel() end })
    end
    if focus_txt ~= "" then
      table.insert(segs, { txt = focus_txt, hl = "MinimalHomeContinue" })
    elseif work_str ~= "" then
      table.insert(segs, { txt = work_str .. " today", hl = "MinimalHomeFooter" })
      if spark_str ~= "" then
        table.insert(segs, { txt = spark_str, hl = "MinimalHomeSpark", no_sep = true })
      end
    end

    local sep = "   ·   "
    local full_parts = {}
    for i, sg in ipairs(segs) do
      if i > 1 then
        table.insert(full_parts, sg.no_sep and "  " or sep)
      end
      table.insert(full_parts, sg.txt)
    end
    local footer_txt = table.concat(full_parts)
    if vim.fn.strdisplaywidth(footer_txt) > win_w - 2 then
      sep = "  ·  "
      full_parts = {}
      for i, sg in ipairs(segs) do
        if i > 1 then
          table.insert(full_parts, sg.no_sep and " " or sep)
        end
        table.insert(full_parts, sg.txt)
      end
      footer_txt = table.concat(full_parts)
    end
    local f_pad = math.max(0, math.floor((win_w - vim.fn.strdisplaywidth(footer_txt)) / 2))
    table.insert(content_lines, string.rep(" ", f_pad) .. footer_txt)
    local l_idx = #content_lines
    local cur_b = f_pad
    local cur_vc = f_pad
    for i, sg in ipairs(segs) do
      if i > 1 then
        local sp_s = sg.no_sep and (vim.fn.strdisplaywidth(footer_txt) <= win_w - 2 and "  " or " ") or sep
        local sp_w = vim.fn.strdisplaywidth(sp_s)
        table.insert(hl_spans, { l_idx, cur_b, cur_b + #sp_s, "MinimalHomeBoot" })
        cur_b = cur_b + #sp_s
        cur_vc = cur_vc + sp_w
      end
      local sg_w = vim.fn.strdisplaywidth(sg.txt)
      table.insert(hl_spans, { l_idx, cur_b, cur_b + #sg.txt, sg.hl })
      if sg.id and sg.run then
        add_hitbox(l_idx, sg.id, cur_vc + 1, cur_vc + sg_w, cur_b, cur_b + #sg.txt, sg.run)
      end
      cur_b = cur_b + #sg.txt
      cur_vc = cur_vc + sg_w
    end

    local boot_ms = vim.g._minimal_boot_ms
    if not boot_ms then
      local start = vim.g._minimal_boot_start_hr
      local uv = vim.uv or vim.loop
      if start and uv and uv.hrtime then
        boot_ms = math.floor(((uv.hrtime() - start) / 1000000) + 0.5)
        vim.g._minimal_boot_ms = boot_ms
      end
    end
    if boot_ms then
      table.insert(content_lines, "")
      if spacious then
        table.insert(content_lines, "")
      end
      local boot_line = tostring(boot_ms) .. " ms"
      local b_pad = math.max(0, math.floor((win_w - vim.fn.strdisplaywidth(boot_line)) / 2))
      table.insert(content_lines, string.rep(" ", b_pad) .. boot_line)
      table.insert(hl_spans, { #content_lines, b_pad, b_pad + #boot_line, "MinimalHomeBoot" })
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

  -- Place cursor cleanly on the active item's label start
  do
    local item = selectable_items[Homescreen.active_idx]
    local want_id = item and item.id
    if want_id and vim.api.nvim_win_is_valid(ed) then
      local target_line, target_col
      for lnum, boxes in pairs(Homescreen.hitboxes or {}) do
        for _, b in ipairs(boxes) do
          if b.id == want_id then
            target_line = lnum
            target_col = b.cursor_col or math.max(0, (b.s_col or 1) - 1)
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
      local sec_order = { "act", "file", "proj" }
      local cur_sec = cur and cur.section or "act"
      local start_s = (cur_sec == "act") and 2 or ((cur_sec == "file") and 3 or 1)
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
    local sec_order = { "act", "file", "proj" }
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

  -- Allow command-line access from the homescreen (cmdheight=0 hides the prompt).
  pcall(vim.keymap.del, "n", ":", { buffer = buf })
  pcall(vim.keymap.del, "i", ":", { buffer = buf })
  pcall(vim.keymap.set, { "n", "i" }, ":", function()
    vim.o.cmdheight = 1
    local m = vim.fn.mode()
    if m ~= "n" then
      vim.api.nvim_feedkeys(vim.api.nvim_replace_termcodes("<Esc>", true, false, true), "n", false)
    end
    vim.fn.feedkeys(":", "n")
  end, { buffer = buf, silent = true, nowait = true, desc = "Command line" })
  pcall(vim.api.nvim_create_autocmd, "CmdlineLeave", {
    buffer = buf,
    callback = function()
      vim.defer_fn(function() vim.o.cmdheight = 0 end, 50)
    end,
  })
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
  -- Block unmapped Alt+letter combos so terminal/GUI <Esc><key> or <M-key>
  -- never falls through into single-letter Homescreen shortcuts (e.g. Alt+S -> s).
  for _, k in ipairs({ "<M-s>", "<M-S>", "<M-q>", "<M-Q>", "<M-r>", "<M-R>", "<M-f>" }) do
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
    if ok_s and type(sess) == "table" and sess.continue_last_session then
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
  vim.keymap.set({ "n", "i", "s", "v" }, "/", function()
    local ok, feat = pcall(require, "minimal_features")
    if ok and feat and feat.open_fast_open then
      feat.open_fast_open()
    end
  end, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "r", function()
    M.open_recent_menu()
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
  local nop_opts = { noremap = true, nowait = true, silent = true }
  local nop_modes = { "n", "i", "s", "v" }
  local set_bkm = vim.api.nvim_buf_set_keymap
  for c = 32, 126 do
    local ch = string.char(c)
    if not ch:match("[cnostqFrhjkl,123456/]") then
      for mi = 1, 4 do
        set_bkm(buf, nop_modes[mi], ch, "<nop>", nop_opts)
      end
    end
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
