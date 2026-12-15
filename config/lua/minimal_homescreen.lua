-- =============================================================================
-- MINIMAL CODE EDITOR - WELCOME HOMESCREEN
-- =============================================================================
local M = {}
if _G._minimal_homescreen_loaded then return M end
_G._minimal_homescreen_loaded = true

local core_utils = require("minimal_core_utils")
local minimal_terminal = require("minimal_terminal")
local ui_state = require("minimal_ui_state")
local minimal_themes = require("minimal_themes")
local minimal_panels = require("minimal_panels")
local minimal_prefs = require("minimal_prefs")

local find_editor_win = core_utils.find_editor_win
local safe_autocmd = core_utils.safe_autocmd

-- Lazy requires to avoid circular dependency (core → chrome → homescreen → pickers/keys → chrome)
local function get_pickers() return require("minimal_pickers") end
local function get_chrome() return require("minimal_chrome") end
local function get_keys() return require("minimal_keys") end

M.Homescreen = {}
local Homescreen = M.Homescreen

Homescreen.buf = nil
Homescreen.active_idx = 1
Homescreen.recent_files = {}
Homescreen.row_action_map = {}
Homescreen.row_recent_map = {}

local banner_lines = {
  "███╗   ███╗██╗███╗   ██╗██╗███╗   ███╗ █████╗ ██╗     ",
  "████╗ ████║██║████╗  ██║██║████╗ ████║██╔══██╗██║     ",
  "██╔████╔██║██║██╔██╗ ██║██║██╔████╔██║███████║██║     ",
  "██║╚██╔╝██║██║██║╚██╗██║██║██║╚██╔╝██║██╔══██║██║     ",
  "██║ ╚═╝ ██║██║██║ ╚████║██║██║ ╚═╝ ██║██║  ██║███████╗",
  "╚═╝     ╚═╝╚═╝╚═╝  ╚═══╝╚═╝╚═╝     ╚═╝╚═╝  ╚═╝╚══════╝",
}

local home_actions = {
  { key = "n", label = "New File", hint = "Ctrl+N", action = function() M.homescreen_new_file() end },
  { key = "F", label = "Fast Open", hint = "Ctrl+Shift+N", action = function() local ok, f = pcall(require, "minimal_features"); if ok and f and f.open_fast_open then f.open_fast_open() end end },
  { key = "o", label = "Open Folder", hint = "Ctrl+K Ctrl+O", action = function() get_pickers().open_folder_picker() end },
  { key = "s", label = "Search Project", hint = "Ctrl+Shift+F", action = function() minimal_panels.open_project_search() end },
  { key = "t", label = "Themes & Display", hint = "Ctrl+K Ctrl+T", action = function() minimal_themes.open_theme_picker() end },
  { key = ",", label = "Settings", hint = "Ctrl+,", action = function() require('minimal_settings').open() end },
  { key = "q", label = "Quit Editor", hint = "Ctrl+Q", action = function() get_keys().quit_minimal() end },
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
  if vim.bo[vim.api.nvim_get_current_buf()].modifiable then pcall(vim.cmd, "startinsert") end
end

local _recent_cache = nil
local _recent_cache_at = 0
safe_autocmd({ "BufWritePost", "BufReadPost" }, {
  callback = function() _recent_cache = nil end,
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
    if #recent >= 3 then break end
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
      if vim.bo[vim.api.nvim_get_current_buf()].modifiable then pcall(vim.cmd, "startinsert") end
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
      if vim.bo[vim.api.nvim_get_current_buf()].modifiable then pcall(vim.cmd, "startinsert") end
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
  -- find_editor_win() skips the homescreen window itself, so once the
  -- homescreen is displayed it returns nil and render silently no-ops,
  -- leaving a blank dashboard. Fall back to the window showing our buf
  -- (mirrors main bundle, whose _G.find_editor_win is satisfied by the
  -- pre-homescreen editor window).
  if not ed or not vim.api.nvim_win_is_valid(ed) then
    if Homescreen.buf and vim.api.nvim_buf_is_valid(Homescreen.buf) then
      for _, w in ipairs(vim.api.nvim_list_wins()) do
        if vim.api.nvim_win_is_valid(w) and vim.api.nvim_win_get_buf(w) == Homescreen.buf then ed = w break end
      end
    end
  end
  if not ed or not vim.api.nvim_win_is_valid(ed) then return end
  if not Homescreen.buf or not vim.api.nvim_buf_is_valid(Homescreen.buf) then return end

  local win_w = vim.api.nvim_win_get_width(ed)
  local win_h = vim.api.nvim_win_get_height(ed)

  local all_recent = Homescreen.get_recent_files()

  local content_lines = {}
  local hl_spans = {}
  local action_row_map = {}
  local recent_row_map = {}

  -- Banner (omit only on ultra-short windows so actions never overflow/scroll)
  if win_h >= 19 then
    local banner_width = 54
    local banner_pad = math.max(0, math.floor((win_w - banner_width) / 2))
    local b_pad_str = string.rep(" ", banner_pad)

    for _, bl in ipairs(banner_lines) do
      table.insert(content_lines, b_pad_str .. bl)
      table.insert(hl_spans, { #content_lines, banner_pad, -1, "MinimalHomeBanner" })
    end

    -- Tagline at the right bottom of the app logo
    local tagline = "crafted by indiedev"
    local tagline_pad = math.max(0, banner_pad + banner_width - #tagline)
    local tagline_str = string.rep(" ", tagline_pad) .. tagline
    table.insert(content_lines, tagline_str)
    table.insert(hl_spans, { #content_lines, tagline_pad, -1, "MinimalHomeTagline" })
    table.insert(content_lines, "")
  end

  -- Fit recent files cleanly inside available height so homescreen never overflows
  -- Stats lines: focus (work time + current task) and screen (edits/runs/longest).
  local stat_lines = {}
  do
    local ok_wf, feat = pcall(require, "minimal_features")
    local st = nil
    if ok_wf and feat and feat.daily_stats then
      local ok_s, s = pcall(feat.daily_stats)
      if ok_s then st = s end
    end
    local ok_ch, ch = pcall(require, "minimal_chrome")
    local fs = (ok_ch and ch and ch._focus_state) or nil
    local focus_txt = nil
    if fs and fs.active then
      local pomo = fs.pomo or {}
      local task = (fs.task and vim.trim(fs.task) ~= "") and vim.trim(fs.task) or nil
      local left = nil
      if pomo.running and pomo.phase == "work" then
        local rem = pomo.remaining or 0
        if pomo.ends_at and pomo.ends_at > 0 then rem = math.max(0, pomo.ends_at - os.time()) end
        left = string.format("%d:%02d left", math.floor(rem / 60), rem % 60)
      elseif pomo.phase == "work" then
        left = "paused"
      end
      if task and left then focus_txt = "Focus: " .. task .. " (" .. left .. ")"
      elseif task then focus_txt = "Focus: " .. task
      elseif left then focus_txt = "Focus: " .. left end
    end
    if focus_txt then table.insert(stat_lines, focus_txt) end
    if st then
      table.insert(stat_lines, "Work today: " .. (st.work or "0m"))
      table.insert(stat_lines, "Edits: " .. (st.edits or 0) .. "  ·  Runs: " .. (st.runs or 0) .. "  ·  Longest focus: " .. (st.longest_focus or "0m"))
    end
    do
      local cwd_short = vim.fn.fnamemodify(vim.fn.getcwd(), ":~")
      local n_files = 0
      local ok_b, bufs = pcall(core_utils.get_listed_editor_bufs)
      if ok_b and bufs then n_files = #bufs end
      table.insert(stat_lines, "Folder: " .. cwd_short .. "  ·  Open files: " .. n_files)
    end
  end
  local stat_count = #stat_lines
  local shown_recent = {}
  local remaining_for_recent = win_h - (#content_lines + #home_actions + (stat_count > 0 and (stat_count + 1) or 0))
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

  -- Stats lines above Recent Files. No row action, no selection.
  if stat_count > 0 then
    table.insert(content_lines, "")
    for _, sl in ipairs(stat_lines) do
      local wt = box_pad_str .. "  " .. sl
      table.insert(content_lines, wt)
      table.insert(hl_spans, { #content_lines, box_pad + 2, #wt, "MinimalHomeHeader" })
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
    if Homescreen.on_click() == false then homescreen_mouse_fallback() end
  end, { buffer = buf, nowait = true })

  vim.keymap.set({ "n", "i", "s", "v" }, "<2-LeftMouse>", function()
    if Homescreen.on_click() == false then homescreen_mouse_fallback() end
  end, { buffer = buf, nowait = true })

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
  vim.keymap.set({ "n", "i", "s", "v" }, "<C-w>", function() M.homescreen_new_file() end, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "<C-b>", function()
    -- From the dashboard, Ctrl+B must land in the editor with the sidebar
    -- toggled (not focus the editor first and then miss the toggle).
    local ed = find_editor_win()
    if ed and vim.api.nvim_win_is_valid(ed) then vim.api.nvim_set_current_win(ed) end
    local k = get_keys()
    if k.toggle_tree then k.toggle_tree() end
  end, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "<C-`>", function()
    local ed = find_editor_win()
    if ed and vim.api.nvim_win_is_valid(ed) then vim.api.nvim_set_current_win(ed) end
    minimal_terminal.toggle_terminal()
  end, { buffer = buf, nowait = true })

  -- Action hotkeys (only the actions shown on screen)
  vim.keymap.set({ "n", "i", "s", "v" }, "n", function() M.homescreen_new_file() end, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "o", function() get_pickers().open_folder_picker() end, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "s", function() minimal_panels.open_project_search() end, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "t", function() minimal_themes.open_theme_picker() end, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, ",", function() require('minimal_settings').open() end, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "q", function() get_keys().quit_minimal() end, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "F", function()
    local ok, feat = pcall(require, "minimal_features")
    if ok and feat and feat.open_fast_open then feat.open_fast_open() end
  end, { buffer = buf, nowait = true })

  for i = 1, 3 do
    vim.keymap.set({ "n", "i", "s", "v" }, tostring(i), function()
      local rf = Homescreen.recent_files and Homescreen.recent_files[i]
      if rf and vim.fn.filereadable(rf) == 1 then
        local old_hbuf = Homescreen.buf
        vim.cmd("silent! edit " .. vim.fn.fnameescape(rf))
        if old_hbuf and vim.api.nvim_buf_is_valid(old_hbuf) then
          pcall(vim.api.nvim_buf_delete, old_hbuf, { force = true })
          Homescreen.buf = nil
        end
        if vim.bo[vim.api.nvim_get_current_buf()].modifiable then pcall(vim.cmd, "startinsert") end
      end
    end, { buffer = buf, nowait = true })
  end

  -- Any other printable key does nothing on the home screen.
  -- Only the action keys above, arrows, and mouse clicks act.
  -- A new file opens only with `n`, Ctrl+W, or Enter on "New File".
  for c = 32, 126 do
    local ch = string.char(c)
    if not ch:match("[nostqF,123]") then
      vim.keymap.set({ "n", "i", "s", "v" }, ch, "<nop>", { buffer = buf, nowait = true, silent = true })
    end
  end
  -- Letters with no action (a, c, d, ...) also do nothing.
  for _, ch in ipairs({ "a", "b", "c", "d", "e", "f", "g", "h", "i", "j", "k", "l", "m", "p", "r", "u", "v", "w", "x", "y", "z",
    "A", "B", "C", "D", "E", "G", "H", "I", "J", "K", "L", "M", "N", "O", "P", "Q", "R", "S", "T", "U", "V", "W", "X", "Y", "Z" }) do
    vim.keymap.set({ "n", "i", "s", "v" }, ch, "<nop>", { buffer = buf, nowait = true, silent = true })
  end
end

local _home_refresh_timer = nil
local function _stop_home_refresh()
  if _home_refresh_timer then
    pcall(function() _home_refresh_timer:stop() end)
    pcall(function() _home_refresh_timer:close() end)
    _home_refresh_timer = nil
  end
end
local function _start_home_refresh()
  _stop_home_refresh()
  local uv = vim.uv or vim.loop
  if not uv then return end
  _home_refresh_timer = uv.new_timer()
  _home_refresh_timer:start(30000, 30000, vim.schedule_wrap(function()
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
  end))
end

M.open_homescreen = function()
  if not Homescreen.buf or not vim.api.nvim_buf_is_valid(Homescreen.buf) then
    -- Clear any stale phantom buffer named "minimal" so nvim_buf_set_name never fails with E95.
    for _, b in ipairs(vim.api.nvim_list_bufs()) do
      if vim.api.nvim_buf_is_valid(b) then
        local bname = vim.api.nvim_buf_get_name(b)
        if (bname == "minimal" or vim.fn.fnamemodify(bname, ":t") == "minimal") and vim.fn.filereadable(bname) ~= 1 and not vim.bo[b].modified then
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
        if vim.api.nvim_win_is_valid(w) and vim.api.nvim_win_get_buf(w) == Homescreen.buf then ed = w break end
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
  if ui_state.set_picker_cursor then ui_state.set_picker_cursor("HomescreenCursorHidden") end
  Homescreen.render()
  if not vim.g._minimal_reload_restore then
    local ok_u, uim = pcall(require, "minimal_ui")
    if ok_u and uim and uim.fade_in_window then
      pcall(uim.fade_in_window, ed, 0)
    end
  end
  _start_home_refresh()
end

vim.api.nvim_create_user_command("Minimal", function() M.open_homescreen() end, {})
vim.api.nvim_create_user_command("Home", function() M.open_homescreen() end, {})
vim.keymap.set({ "n", "i", "v", "s" }, "<C-M-h>", function() M.open_homescreen() end, { desc = "Go to Minimal Homescreen" })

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
        lock_homescreen_view(w)
      end
    end
  end,
})

safe_autocmd("BufEnter", {
  callback = function(args)
    local buf = args.buf
    if not buf or not vim.api.nvim_buf_is_valid(buf) then return end
    local ft = vim.bo[buf].filetype
    local bt = vim.bo[buf].buftype
    if ft == "minimal_home" or vim.b[buf].is_homescreen then
      lock_homescreen_view(vim.api.nvim_get_current_win())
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
return M
