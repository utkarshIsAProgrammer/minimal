-- =============================================================================
-- MINIMAL CODE EDITOR - WELCOME HOMESCREEN
-- =============================================================================
local M = {}
if _G._minimal_homescreen_loaded then return M end
_G._minimal_homescreen_loaded = true

local find_editor_win = _G.find_editor_win

_G.Homescreen = {}
local Homescreen = _G.Homescreen
-- Incremental buffer-line patching: renders only rewrite the changed slice
-- instead of the whole buffer (44 full rewrites across pickers/panels).
local _sld_cache = {}
local function set_buf_lines_diff(buf, new_lines)
  if not vim.api.nvim_buf_is_valid(buf) then return end
  local ent = _sld_cache[buf]
  local old = ent and ent.lines or nil
  if old then
    local tick_ok = ent.tick ~= nil and ent.tick == vim.api.nvim_buf_get_changedtick(buf)
    local count_ok = ent.count == vim.api.nvim_buf_line_count(buf)
    local head_ok, tail_ok = true, true
    if tick_ok and count_ok and #old > 0 then
      local cur = vim.api.nvim_buf_get_lines(buf, 0, 1, false)
      head_ok = cur[1] == old[1]
      local tail = vim.api.nvim_buf_get_lines(buf, -2, -1, false)
      tail_ok = tail[1] == old[#old]
    end
    if not (tick_ok and count_ok and head_ok and tail_ok) then old = nil end
  end
  if old then
    local first = 1
    while first <= #new_lines and first <= #old and old[first] == new_lines[first] do
      first = first + 1
    end
    if first > #new_lines and #new_lines == #old then
      return
    end
    local last_old, last_new = #old, #new_lines
    while last_old >= first and last_new >= first and old[last_old] == new_lines[last_new] do
      last_old = last_old - 1
      last_new = last_new - 1
    end
    local slice = {}
    for i = first, last_new do slice[#slice + 1] = new_lines[i] end
    vim.api.nvim_buf_set_lines(buf, first - 1, last_old, false, slice)
  else
    vim.api.nvim_buf_set_lines(buf, 0, -1, false, new_lines)
  end
  _sld_cache[buf] = {
    lines = new_lines,
    tick = vim.api.nvim_buf_get_changedtick(buf),
    count = vim.api.nvim_buf_line_count(buf),
  }
end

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
  { key = "n", label = "New File", hint = "Ctrl+N", action = function() _G.homescreen_new_file() end },
  { key = "e", label = "Open File / Path", hint = "Ctrl+O", action = function() _G.open_file_finder("~", { title = " Open File (Browser) " }) end },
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

local _recent_cache = nil
local _recent_cache_at = 0
_G.safe_autocmd({ "BufWritePost", "BufReadPost" }, {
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
    if #recent >= 5 then break end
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
  set_buf_lines_diff(Homescreen.buf, final_lines)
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

  -- Action hotkeys
  vim.keymap.set({ "n", "i", "s", "v" }, "n", function() _G.homescreen_new_file() end, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "e", function() _G.open_file_finder("~", { title = " Open File (Browser) " }) end, { buffer = buf, nowait = true })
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
    if not ch:match("[nopstfkjqe12345,]") then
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

  -- Invisible gutter exactly matching the editor width (see
  -- minimal_homescreen_statuscolumn): no digits on the dashboard, and
  -- switching homescreen <-> file never shifts content horizontally.
  vim.wo[ed].number = false
  vim.wo[ed].relativenumber = false
  vim.wo[ed].cursorline = false
  vim.wo[ed].signcolumn = "no"
  vim.wo[ed].statuscolumn = "%!v:lua._G.minimal_homescreen_statuscolumn()"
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
  Homescreen.render()
end

vim.api.nvim_create_user_command("Minimal", function() _G.open_homescreen() end, {})
vim.api.nvim_create_user_command("Home", function() _G.open_homescreen() end, {})
vim.keymap.set({ "n", "i", "v", "s" }, "<C-M-h>", function() _G.open_homescreen() end, { desc = "Go to Minimal Homescreen" })

local last_home_w, last_home_h = 0, 0
_G.safe_autocmd({ "VimResized", "WinResized" }, {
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

_G.safe_autocmd("WinScrolled", {
  callback = function()
    if Homescreen.buf and vim.api.nvim_buf_is_valid(Homescreen.buf) then
      local w = vim.api.nvim_get_current_win()
      if w and vim.api.nvim_win_is_valid(w) and vim.api.nvim_win_get_buf(w) == Homescreen.buf then
        lock_homescreen_view(w)
      end
    end
  end,
})

_G.safe_autocmd("BufEnter", {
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
