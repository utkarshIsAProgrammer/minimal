-- =============================================================================
-- MINIMAL CODE EDITOR - WELCOME HOMESCREEN
-- =============================================================================
local M = {}
if _G._minimal_homescreen_loaded then return M end
_G._minimal_homescreen_loaded = true

local find_editor_win = _G.find_editor_win

_G.Homescreen = {}
local Homescreen = _G.Homescreen
Homescreen.buf = nil
Homescreen.active_idx = 1
Homescreen.recent_files = {}
Homescreen.row_action_map = {}
Homescreen.row_recent_map = {}

-- 8px-tall half-block pixel font for the animated pixelated MINIMAL logo (packed into 4 rows)
local function pack_pixel_glyph(bit_rows)
  local packed = {}
  local w = #bit_rows[1]
  for r = 1, #bit_rows, 2 do
    local top_row = bit_rows[r]
    local bot_row = bit_rows[r + 1] or string.rep("0", w)
    local chars = {}
    for c = 1, w do
      local t = top_row:sub(c, c) == "1"
      local b = bot_row:sub(c, c) == "1"
      if t and b then
        table.insert(chars, "█")
      elseif t then
        table.insert(chars, "▀")
      elseif b then
        table.insert(chars, "▄")
      else
        table.insert(chars, " ")
      end
    end
    table.insert(packed, table.concat(chars))
  end
  return packed, w
end

local pixel_letter_defs = {
  {
    "1100011",
    "1110111",
    "1111111",
    "1101011",
    "1100011",
    "1100011",
    "1100011",
    "1100011",
  },
  {
    "1111",
    "1111",
    "0110",
    "0110",
    "0110",
    "0110",
    "1111",
    "1111",
  },
  {
    "1100011",
    "1110011",
    "1111011",
    "1101111",
    "1100111",
    "1100011",
    "1100011",
    "1100011",
  },
  {
    "1111",
    "1111",
    "0110",
    "0110",
    "0110",
    "0110",
    "1111",
    "1111",
  },
  {
    "1100011",
    "1110111",
    "1111111",
    "1101011",
    "1100011",
    "1100011",
    "1100011",
    "1100011",
  },
  {
    "011110",
    "111111",
    "110011",
    "111111",
    "111111",
    "110011",
    "110011",
    "110011",
  },
  {
    "11000",
    "11000",
    "11000",
    "11000",
    "11000",
    "11000",
    "11111",
    "11111",
  },
}

local pixel_glyphs = {}
local total_logo_cols = 0
for idx, raw_rows in ipairs(pixel_letter_defs) do
  local rows, w = pack_pixel_glyph(raw_rows)
  local start_col = total_logo_cols
  table.insert(pixel_glyphs, { rows = rows, w = w, start_col = start_col })
  total_logo_cols = total_logo_cols + w + (idx < #pixel_letter_defs and 2 or 0)
end

local full_tagline = "crafted by indiedev"
local anim_timer = nil
local anim_letters = #pixel_glyphs
local anim_tagline_chars = #full_tagline
local anim_shimmer_idx = 0
local anim_cursor_on = true
local anim_tick_count = 0

local function stop_homescreen_anim()
  if anim_timer then
    pcall(function() anim_timer:stop(); anim_timer:close() end)
    anim_timer = nil
  end
end

local function is_homescreen_anim_enabled()
  local p = _G.minimal_prefs or _G.minimal_default_prefs or {}
  if p.reducedMotion == true or p.screenReaderMode == true or p.smoothMotion == false then
    return false
  end
  if (p.smoothMotionStrength or "flowing") == "instant" then
    return false
  end
  return #vim.api.nvim_list_uis() > 0
end

local function is_homescreen_visible()
  if not Homescreen.buf or not vim.api.nvim_buf_is_valid(Homescreen.buf) then
    return false
  end
  for _, w in ipairs(vim.api.nvim_list_wins()) do
    if vim.api.nvim_win_is_valid(w) and vim.api.nvim_win_get_buf(w) == Homescreen.buf then
      return true
    end
  end
  return false
end

local function ensure_home_pixel_highlights()
  local h = vim.api.nvim_get_hl(0, { name = "MinimalHomeCursor", link = false })
  if h and h.fg then return end
  local is_light = (vim.o.background == "light")
  vim.api.nvim_set_hl(0, "MinimalHomeBannerAccent", { fg = is_light and "#6a3aa8" or "#e5c07b", bold = true })
  vim.api.nvim_set_hl(0, "MinimalHomeCursor", { fg = is_light and "#6a3aa8" or "#e5c07b", bold = true })
  vim.api.nvim_set_hl(0, "MinimalHomeStats", { fg = is_light and "#1e5bb8" or "#61afef", bold = true })
end

local function start_homescreen_anim()
  stop_homescreen_anim()
  if not is_homescreen_anim_enabled() then
    anim_letters = #pixel_glyphs
    anim_tagline_chars = #full_tagline
    anim_shimmer_idx = 0
    anim_cursor_on = true
    return
  end

  anim_letters = 1
  anim_tagline_chars = 0
  anim_shimmer_idx = 0
  anim_cursor_on = true
  anim_tick_count = 0

  anim_timer = vim.uv.new_timer()
  anim_timer:start(55, 55, vim.schedule_wrap(function()
    if not is_homescreen_visible() then
      stop_homescreen_anim()
      return
    end
    anim_tick_count = anim_tick_count + 1
    if anim_letters < #pixel_glyphs then
      anim_letters = anim_letters + 1
    elseif anim_tagline_chars < #full_tagline then
      anim_tagline_chars = math.min(#full_tagline, anim_tagline_chars + 4)
    else
      -- Calm ambient phase: blink pixel cursor + gentle periodic shimmer sweep across MINIMAL
      local phase = anim_tick_count % 44
      anim_cursor_on = (phase % 16) < 10
      if phase >= 1 and phase <= 14 then
        anim_shimmer_idx = math.ceil(phase / 2)
      else
        anim_shimmer_idx = 0
      end
      if (phase % 2) ~= 0 and anim_shimmer_idx == 0 and (phase % 16) ~= 0 and (phase % 16) ~= 10 then
        return
      end
    end
    Homescreen.render()
  end))
end

local home_actions = {
  { key = "n", label = "New File", hint = "Ctrl+N", action = function() _G.homescreen_new_file() end },
  { key = "e", label = "Open File / Path", hint = "Ctrl+O", action = function() _G.open_file_finder("", { title = " Open File or Exact Path " }) end },
  { key = "p", label = "Command Palette", hint = "Ctrl+Shift+P", action = function() _G.open_file_finder() end },
  { key = "o", label = "Open Folder", hint = "Ctrl+K Ctrl+O", action = function() _G.open_folder_picker() end },
  { key = "s", label = "Search Project", hint = "Ctrl+Shift+F", action = function() _G.open_project_search() end },
  { key = "b", label = "Toggle Explorer", hint = "Ctrl+B", action = function() _G.toggle_tree() end },
  { key = "j", label = "Toggle Terminal", hint = "Ctrl+`", action = function() _G.toggle_terminal() end },
  { key = "t", label = "Themes & Display", hint = "Ctrl+K Ctrl+T", action = function() _G.open_theme_picker() end },
  { key = "k", label = "Keyboard Shortcuts", hint = "Ctrl+P", action = function() if _G.open_keybindings_panel then _G.open_keybindings_panel() end end },
  { key = ",", label = "Settings", hint = "Ctrl+,", action = function() _G.open_settings_menu() end },
  { key = "q", label = "Quit Editor", hint = "Ctrl+Q", action = function() _G.quit_minimal() end },
}

_G.homescreen_new_file = function(initial_char)
  local ed = find_editor_win()
  if ed and vim.api.nvim_win_is_valid(ed) then
    vim.api.nvim_set_current_win(ed)
  end
  local old_hbuf = Homescreen.buf
  stop_homescreen_anim()
  vim.cmd("enew")
  if old_hbuf and vim.api.nvim_buf_is_valid(old_hbuf) then
    pcall(vim.api.nvim_buf_delete, old_hbuf, { force = true })
    Homescreen.buf = nil
  end
  if initial_char and initial_char ~= "" then
    vim.api.nvim_set_current_line(initial_char)
    vim.api.nvim_win_set_cursor(0, { 1, #initial_char })
  end
  vim.cmd("startinsert")
end

function Homescreen.get_recent_files()
  local recent = {}
  local seen = {}
  for _, f in ipairs(vim.v.oldfiles or {}) do
    if #recent >= 5 then break end
    if f and f ~= "" and vim.fn.filereadable(f) == 1 and not seen[f] then
      if not f:match("COMMIT_EDITMSG") and not f:match("^/tmp") and not f:match("%.git/") then
        seen[f] = true
        table.insert(recent, f)
      end
    end
  end
  return recent
end

function Homescreen.activate_selection()
  if Homescreen.active_idx <= #home_actions then
    local a = home_actions[Homescreen.active_idx]
    if a and a.action then a.action() end
  else
    local rf_idx = Homescreen.active_idx - #home_actions
    local rf = Homescreen.recent_files and Homescreen.recent_files[rf_idx]
    if rf and vim.fn.filereadable(rf) == 1 then
      local old_hbuf = Homescreen.buf
      vim.cmd("silent! edit " .. vim.fn.fnameescape(rf))
      if old_hbuf and vim.api.nvim_buf_is_valid(old_hbuf) then
        pcall(vim.api.nvim_buf_delete, old_hbuf, { force = true })
        Homescreen.buf = nil
      end
      vim.cmd("startinsert")
    end
  end
end

function Homescreen.on_click()
  local mouse = vim.fn.getmousepos()
  if mouse and mouse.winid and mouse.winid > 0 and mouse.winid ~= vim.api.nvim_get_current_win() then
    return false
  end
  if mouse and mouse.line then
    local act = Homescreen.row_action_map and Homescreen.row_action_map[mouse.line]
    if act and act.action then
      act.action()
      return true
    end
    local rf = Homescreen.row_recent_map and Homescreen.row_recent_map[mouse.line]
    if rf and vim.fn.filereadable(rf) == 1 then
      local old_hbuf = Homescreen.buf
      vim.cmd("silent! edit " .. vim.fn.fnameescape(rf))
      if old_hbuf and vim.api.nvim_buf_is_valid(old_hbuf) then
        pcall(vim.api.nvim_buf_delete, old_hbuf, { force = true })
        Homescreen.buf = nil
      end
      vim.cmd("startinsert")
      return true
    end
  end
  return true
end

local function lock_homescreen_view(win)
  if not win or not vim.api.nvim_win_is_valid(win) then return end
  vim.wo[win].scrolloff = 0
  vim.wo[win].sidescrolloff = 0
  vim.wo[win].foldenable = false
  vim.wo[win].foldcolumn = "0"
  if vim.wo[win].foldmethod ~= "manual" then
    vim.wo[win].foldmethod = "manual"
  end
  vim.wo[win].list = false
  pcall(vim.api.nvim_win_call, win, function()
    local view = vim.fn.winsaveview()
    if view.topline ~= 1 or view.leftcol ~= 0 or view.lnum ~= 1 or view.col ~= 0 then
      vim.fn.winrestview({ topline = 1, leftcol = 0, lnum = 1, col = 0 })
    end
  end)
end

function Homescreen.render()
  local ed = find_editor_win()
  if not ed or not vim.api.nvim_win_is_valid(ed) then return end
  if not Homescreen.buf or not vim.api.nvim_buf_is_valid(Homescreen.buf) then return end

  local win_w = vim.api.nvim_win_get_width(ed)
  local win_h = vim.api.nvim_win_get_height(ed)

  ensure_home_pixel_highlights()
  local all_recent = Homescreen.get_recent_files()

  local content_lines = {}
  local hl_spans = {}
  local action_row_map = {}
  local recent_row_map = {}

  -- Animated Pixelated MINIMAL Typing Logo + LazyVim-style Plugin/Boot Telemetry
  local banner_width = total_logo_cols
  local banner_pad = math.max(0, math.floor((win_w - banner_width) / 2))
  if win_h >= 19 then
    local b_pad_str = string.rep(" ", banner_pad)
    local is_typing_logo = (anim_letters < #pixel_glyphs)
    local shown_letters = math.max(1, math.min(#pixel_glyphs, anim_letters))

    for row = 1, 4 do
      local parts = { b_pad_str }
      local letter_spans = {}
      local cur_byte = banner_pad
      for i = 1, shown_letters do
        local g = pixel_glyphs[i]
        local seg = g.rows[row]
        table.insert(parts, seg)
        local seg_bytes = #seg
        local hl = (i == anim_shimmer_idx) and "MinimalHomeBannerAccent" or "MinimalHomeBanner"
        table.insert(letter_spans, { cur_byte, cur_byte + seg_bytes, hl })
        cur_byte = cur_byte + seg_bytes
        if i < shown_letters then
          table.insert(parts, "  ")
          cur_byte = cur_byte + 2
        end
      end
      local cursor_start, cursor_end
      if is_typing_logo then
        local cglyph = (row == 2 or row == 3) and " █" or " ▌"
        table.insert(parts, cglyph)
        cursor_start = cur_byte + 1
        cursor_end = cur_byte + #cglyph
      end
      table.insert(content_lines, table.concat(parts))
      local line_row = #content_lines
      for _, sp in ipairs(letter_spans) do
        table.insert(hl_spans, { line_row, sp[1], sp[2], sp[3] })
      end
      if cursor_start then
        table.insert(hl_spans, { line_row, cursor_start, cursor_end, "MinimalHomeCursor" })
      end
    end

    -- Tagline typed cleanly beneath the pixel logo with blinking pixel cursor
    local shown_tag = full_tagline:sub(1, math.max(0, anim_tagline_chars))
    local cursor_suffix = (not is_typing_logo and anim_cursor_on) and " ▌" or "  "
    local tagline_full = shown_tag .. cursor_suffix
    local tagline_pad = math.max(0, banner_pad + banner_width - #full_tagline - 2)
    local tagline_str = string.rep(" ", tagline_pad) .. tagline_full
    table.insert(content_lines, tagline_str)
    local t_row = #content_lines
    if #shown_tag > 0 then
      table.insert(hl_spans, { t_row, tagline_pad, tagline_pad + #shown_tag, "MinimalHomeTagline" })
    end
    if not is_typing_logo and anim_cursor_on then
      local c_start = tagline_pad + #shown_tag + 1
      table.insert(hl_spans, { t_row, c_start, #tagline_str, "MinimalHomeCursor" })
    end

    -- LazyVim-style live plugin & boot timing badge
    if win_h >= 21 then
      local rstats = (_G.get_minimal_runtime_stats and _G.get_minimal_runtime_stats()) or { loaded = 0, total = 0, boot_ms = 0 }
      local boot_val = (rstats.boot_ms and rstats.boot_ms > 0) and string.format("%.1fms", rstats.boot_ms) or "<25ms"
      local p1 = "⚡ Minimal loaded "
      local p2 = string.format("%d/%d", rstats.loaded, rstats.total)
      local p3 = " plugins in "
      local p4 = boot_val
      local full_stats = p1 .. p2 .. p3 .. p4
      local stats_vis = vim.fn.strdisplaywidth(full_stats)
      local stats_pad = math.max(0, math.floor((win_w - stats_vis) / 2))
      table.insert(content_lines, string.rep(" ", stats_pad) .. full_stats)
      local s_row = #content_lines
      local c0 = stats_pad
      table.insert(hl_spans, { s_row, c0, c0 + #p1, "MinimalHomeStats" })
      c0 = c0 + #p1
      table.insert(hl_spans, { s_row, c0, c0 + #p2, "MinimalHomeKey" })
      c0 = c0 + #p2
      table.insert(hl_spans, { s_row, c0, c0 + #p3, "MinimalHomeHint" })
      c0 = c0 + #p3
      table.insert(hl_spans, { s_row, c0, c0 + #p4, "MinimalHomeKey" })
    end
    table.insert(content_lines, "")
  end

  -- Fit recent files cleanly inside available height so homescreen never overflows
  local shown_recent = {}
  local remaining_for_recent = win_h - (#content_lines + #home_actions)
  if #all_recent > 0 and remaining_for_recent >= 3 then
    local max_recent = math.min(#all_recent, remaining_for_recent - 2)
    for i = 1, max_recent do
      table.insert(shown_recent, all_recent[i])
    end
  end
  Homescreen.recent_files = shown_recent

  local total_selectable = #home_actions + #shown_recent
  if Homescreen.active_idx > total_selectable then Homescreen.active_idx = total_selectable end
  if Homescreen.active_idx < 1 then Homescreen.active_idx = 1 end

  -- Actions block
  local box_width = 50
  local box_pad = math.max(1, math.floor((win_w - box_width) / 2))
  local box_pad_str = string.rep(" ", box_pad)

  for i, a in ipairs(home_actions) do
    local is_sel = (Homescreen.active_idx == i)
    local pointer = is_sel and " ❯ " or "   "
    local key_part = "[" .. a.key .. "] "
    local label_part = a.label
    local hint_part = a.hint ~= "" and (" (" .. a.hint .. ")") or ""
    local row_str = box_pad_str .. pointer .. key_part .. label_part .. hint_part

    table.insert(content_lines, row_str)
    local l_idx = #content_lines
    action_row_map[l_idx] = a

    local cur_col = box_pad
    if is_sel then
      table.insert(hl_spans, { l_idx, cur_col, cur_col + 3, "MinimalHomeArrow" })
    end
    cur_col = cur_col + 3
    table.insert(hl_spans, { l_idx, cur_col, cur_col + #key_part, "MinimalHomeKey" })
    cur_col = cur_col + #key_part
    table.insert(hl_spans, { l_idx, cur_col, cur_col + #label_part, "MinimalHomeDesc" })
    if hint_part ~= "" then
      table.insert(hl_spans, { l_idx, cur_col + #label_part, #row_str, "MinimalHomeHint" })
    end
  end

  -- Recent Files block
  if #shown_recent > 0 then
    table.insert(content_lines, "")
    local header_text = box_pad_str .. "  Recent Files:"
    table.insert(content_lines, header_text)
    table.insert(hl_spans, { #content_lines, box_pad + 2, #header_text, "MinimalHomeHeader" })

    local dev_ok, dev = pcall(require, "nvim-web-devicons")
    for idx, fpath in ipairs(shown_recent) do
      local item_idx = #home_actions + idx
      local is_sel = (Homescreen.active_idx == item_idx)
      local pointer = is_sel and " ❯ " or "   "
      local num_str = "[" .. idx .. "] "
      local fname = vim.fn.fnamemodify(fpath, ":t")
      local fdir = vim.fn.fnamemodify(fpath, ":~:.:h")
      if fdir == "." then fdir = "" else fdir = " (" .. fdir .. ")" end
      local ext = vim.fn.fnamemodify(fname, ":e")
      local icon = (dev_ok and dev.get_icon(fname, ext, { default = true })) or ""
      local display_name = icon .. "  " .. fname .. fdir
      if #display_name > 42 then
        display_name = display_name:sub(1, 39) .. "..."
      end
      local row_str = box_pad_str .. pointer .. num_str .. display_name

      table.insert(content_lines, row_str)
      local l_idx = #content_lines
      recent_row_map[l_idx] = fpath

      local cur_col = box_pad
      if is_sel then
        table.insert(hl_spans, { l_idx, cur_col, cur_col + 3, "MinimalHomeArrow" })
      end
      cur_col = cur_col + 3
      table.insert(hl_spans, { l_idx, cur_col, cur_col + #num_str, "MinimalHomeKey" })
      cur_col = cur_col + #num_str
      table.insert(hl_spans, { l_idx, cur_col, #row_str, "MinimalHomeRecent" })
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
  for r, act in pairs(action_row_map) do
    Homescreen.row_action_map[r + top_padding] = act
  end
  for r, rf in pairs(recent_row_map) do
    Homescreen.row_recent_map[r + top_padding] = rf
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

  lock_homescreen_view(ed)
end

function Homescreen.setup_keymaps(buf)
  local function move_up()
    local total_items = #home_actions + #(Homescreen.recent_files or {})
    Homescreen.active_idx = Homescreen.active_idx - 1
    if Homescreen.active_idx < 1 then Homescreen.active_idx = total_items end
    Homescreen.render()
  end

  local function move_down()
    local total_items = #home_actions + #(Homescreen.recent_files or {})
    Homescreen.active_idx = Homescreen.active_idx + 1
    if Homescreen.active_idx > total_items then Homescreen.active_idx = 1 end
    Homescreen.render()
  end

  -- Disable all scrolling & drag-scrolling on Homescreen
  local no_scroll_keys = {
    "<ScrollWheelUp>", "<ScrollWheelDown>", "<ScrollWheelLeft>", "<ScrollWheelRight>",
    "<S-ScrollWheelUp>", "<S-ScrollWheelDown>", "<C-ScrollWheelUp>", "<C-ScrollWheelDown>",
    "<M-ScrollWheelUp>", "<M-ScrollWheelDown>",
    "<LeftDrag>", "<RightDrag>", "<MiddleDrag>", "<MiddleMouse>", "<RightMouse>",
    "<PageUp>", "<PageDown>", "<kPageUp>", "<kPageDown>",
    "<C-Up>", "<C-Down>", "<C-y>", "<C-e>", "<C-u>", "<C-d>", "<C-f>",
    "<S-Up>", "<S-Down>", "<S-Left>", "<S-Right>",
    "<C-Home>", "<C-End>", "<Home>", "<End>", "<Left>", "<Right>",
  }
  for _, k in ipairs(no_scroll_keys) do
    vim.keymap.set({ "n", "i", "s", "v", "x" }, k, "<nop>", { buffer = buf, nowait = true, silent = true })
  end

  vim.keymap.set({ "n", "i", "s", "v" }, "<Up>", move_up, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "<C-p>", move_up, { buffer = buf, nowait = true })

  vim.keymap.set({ "n", "i", "s", "v" }, "<Down>", move_down, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "<C-n>", move_down, { buffer = buf, nowait = true })

  vim.keymap.set({ "n", "i", "s", "v" }, "<CR>", function()
    Homescreen.activate_selection()
  end, { buffer = buf, nowait = true })

  vim.keymap.set({ "n", "i", "s", "v" }, "<LeftMouse>", function()
    if Homescreen.on_click() == false then
      return "<LeftMouse>"
    end
    return ""
  end, { buffer = buf, expr = true, nowait = true })

  vim.keymap.set({ "n", "i", "s", "v" }, "<2-LeftMouse>", function()
    if Homescreen.on_click() == false then
      return "<2-LeftMouse>"
    end
    return ""
  end, { buffer = buf, expr = true, nowait = true })

  -- Action hotkeys
  vim.keymap.set({ "n", "i", "s", "v" }, "n", function() _G.homescreen_new_file() end, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "e", function() _G.open_file_finder("", { title = " Open File or Exact Path " }) end, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "o", function() _G.open_folder_picker() end, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "p", function() _G.open_file_finder() end, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "s", function() _G.open_project_search() end, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "b", function() _G.toggle_tree() end, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "t", function() _G.open_theme_picker() end, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "f", function() _G.open_font_picker() end, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "k", function() if _G.open_keybindings_panel then _G.open_keybindings_panel() end end, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "j", function() _G.toggle_terminal() end, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, ",", function() _G.open_settings_menu() end, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "q", function() _G.quit_minimal() end, { buffer = buf, nowait = true })

  for i = 1, 5 do
    vim.keymap.set({ "n", "i", "s", "v" }, tostring(i), function()
      local rf = Homescreen.recent_files and Homescreen.recent_files[i]
      if rf and vim.fn.filereadable(rf) == 1 then
        local old_hbuf = Homescreen.buf
        vim.cmd("silent! edit " .. vim.fn.fnameescape(rf))
        if old_hbuf and vim.api.nvim_buf_is_valid(old_hbuf) then
          pcall(vim.api.nvim_buf_delete, old_hbuf, { force = true })
          Homescreen.buf = nil
        end
        vim.cmd("startinsert")
      end
    end, { buffer = buf, nowait = true })
  end

  -- Fallback: any other printable key starts editing in a new file
  for c = 32, 126 do
    local ch = string.char(c)
    if not ch:match("[nopstfkjq12345,]") then
      vim.keymap.set({ "n", "i", "s", "v" }, ch, function()
        _G.homescreen_new_file(ch)
      end, { buffer = buf, nowait = true })
    end
  end
end

_G.open_homescreen = function()
  if not Homescreen.buf or not vim.api.nvim_buf_is_valid(Homescreen.buf) then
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

  vim.wo[ed].number = false
  vim.wo[ed].relativenumber = false
  vim.wo[ed].cursorline = false
  vim.wo[ed].signcolumn = "no"
  vim.wo[ed].wrap = false
  vim.wo[ed].spell = false
  vim.wo[ed].list = false
  vim.wo[ed].foldenable = false
  vim.wo[ed].foldcolumn = "0"
  vim.wo[ed].foldmethod = "manual"
  vim.wo[ed].scrolloff = 0
  vim.wo[ed].sidescrolloff = 0

  vim.cmd("stopinsert")
  if _G.set_picker_cursor then _G.set_picker_cursor("HomescreenCursorHidden") end
  start_homescreen_anim()
  Homescreen.render()
end

vim.api.nvim_create_user_command("Minimal", function() _G.open_homescreen() end, {})
vim.api.nvim_create_user_command("Home", function() _G.open_homescreen() end, {})
vim.keymap.set({ "n", "i", "v", "s" }, "<C-M-h>", function() _G.open_homescreen() end, { desc = "Go to Minimal Homescreen" })

local last_home_w, last_home_h = 0, 0
vim.api.nvim_create_autocmd({ "VimResized", "WinResized" }, {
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

vim.api.nvim_create_autocmd("WinScrolled", {
  callback = function()
    if Homescreen.buf and vim.api.nvim_buf_is_valid(Homescreen.buf) then
      for _, w in ipairs(vim.api.nvim_list_wins()) do
        if vim.api.nvim_win_is_valid(w) and vim.api.nvim_win_get_buf(w) == Homescreen.buf then
          lock_homescreen_view(w)
        end
      end
    end
  end,
})

vim.api.nvim_create_autocmd("BufEnter", {
  callback = function(args)
    local buf = args.buf
    if not buf or not vim.api.nvim_buf_is_valid(buf) then return end
    local ft = vim.bo[buf].filetype
    local bt = vim.bo[buf].buftype
    if ft == "minimal_home" or vim.b[buf].is_homescreen then
      lock_homescreen_view(vim.api.nvim_get_current_win())
    elseif bt == "" and ft ~= "NvimTree" and ft ~= "color-picker" and not vim.b[buf].is_picker then
      stop_homescreen_anim()
      local win = vim.api.nvim_get_current_win()
      if win and vim.api.nvim_win_is_valid(win) and vim.api.nvim_win_get_config(win).relative == "" then
        if _G.sync_window_editor_options then
          _G.sync_window_editor_options(win)
        else
          local p = _G.minimal_prefs or {}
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


M.open = _G.open_homescreen
return M
