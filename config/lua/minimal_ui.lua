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
    return orig_echo(chunks, history, opts)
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

-- Soft fade-in for a floating window: winblend steps down over ~160 ms.
-- No slide, no grow. Skipped when animations are off in Settings.
function M.fade_in_window(win, target)
  if not win or not vim.api.nvim_win_is_valid(win) then
    return
  end
  target = target or 6
  -- Skip fade on reload restore. The editor window is not a float;
  -- animating its blend makes the whole screen flicker and feel choppy.
  if vim.g._minimal_reload_restore then
    pcall(function()
      vim.wo[win].winblend = target
    end)
    return
  end
  if not _animations_on() then
    pcall(function()
      vim.wo[win].winblend = target
    end)
    return
  end
  local uv = vim.uv or vim.loop
  if not uv then
    return
  end
  local steps = { 85, 60, 35, target }
  local i = 1
  pcall(function()
    vim.wo[win].winblend = steps[1]
  end)
  local timer = uv.new_timer()
  if not timer then
    return
  end
  timer:start(
    40,
    40,
    vim.schedule_wrap(function()
      if not vim.api.nvim_win_is_valid(win) then
        pcall(timer.stop, timer)
        pcall(timer.close, timer)
        return
      end
      i = i + 1
      if i > #steps then
        pcall(function()
          vim.wo[win].winblend = target
        end)
        pcall(timer.stop, timer)
        pcall(timer.close, timer)
        return
      end
      pcall(function()
        vim.wo[win].winblend = steps[i]
      end)
    end)
  )
end

--- Refresh 6-stop theme gradient highlights used on floating window titles & focused borders.
function M.apply_float_gradient_hls()
  local cu = require("minimal_core_utils")
  local tg = cu.get_theme_gradient(6)
  local fb_hl = vim.api.nvim_get_hl(0, { name = "FloatBorder", link = false }) or {}
  for i = 1, 6 do
    pcall(vim.api.nvim_set_hl, 0, "MinimalFloatTitle" .. i, { fg = tg.stops[i], bg = fb_hl.bg or "NONE", bold = true })
  end
  pcall(vim.api.nvim_set_hl, 0, "MinimalFloatBorderFocused", { link = "FloatBorder" })
  pcall(vim.api.nvim_set_hl, 0, "FolderPickerSearch", { fg = tg.stops[1], bold = true })
  pcall(vim.api.nvim_set_hl, 0, "KeybindKey", { fg = tg.stops[3], bold = true })
  pcall(vim.api.nvim_set_hl, 0, "KeybindCatHeader", { fg = tg.stops[1], bold = true })
end

--- Convert a plain title string into multi-chunk theme-gradient segments for nvim_open_win.
function M.gradient_title(title_str)
  if type(title_str) ~= "string" or title_str == "" then
    return title_str
  end
  M.apply_float_gradient_hls()
  local nchars = vim.fn.strchars(title_str)
  if nchars <= 1 then
    return { { title_str, "MinimalFloatTitle1" } }
  end
  local seg_n = math.min(6, nchars)
  local chunks = {}
  for si = 1, seg_n do
    local c0 = math.floor((si - 1) * nchars / seg_n)
    local c1 = math.floor(si * nchars / seg_n)
    if c1 > c0 then
      local part = vim.fn.strcharpart(title_str, c0, c1 - c0)
      local g_idx = math.max(1, math.min(6, math.ceil(si * 6 / seg_n)))
      chunks[#chunks + 1] = { part, "MinimalFloatTitle" .. g_idx }
    end
  end
  return chunks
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
  local win_title = (type(opts.title) == "string" and opts.title ~= "") and M.gradient_title(opts.title)
    or (opts.title or "")
  local has_title = (type(opts.title) == "string" and opts.title ~= "")
    or (type(opts.title) == "table" and #opts.title > 0)
  local win = vim.api.nvim_open_win(buf, true, {
    relative = "editor",
    row = row,
    col = col,
    width = width,
    height = height,
    style = "minimal",
    border = opts.border or "rounded",
    title = win_title,
    title_pos = has_title and (opts.title_pos or "center") or nil,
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
  vim.wo[win].winhighlight = "Normal:NormalFloat,FloatBorder:FloatBorder"
  local style_fn = chrome.style_minimal_float_win or _G.style_minimal_float_win
  if style_fn then
    style_fn(win, { winblend = opts.winblend, animate = opts.animate })
  else
    pcall(function()
      vim.wo[win].winblend = opts.winblend ~= nil and opts.winblend or 6
    end)
  end
  if opts.animate ~= false then
    M.fade_in_window(win, opts.winblend ~= nil and opts.winblend or 6)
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
    if win and vim.api.nvim_win_is_valid(win) then
      pcall(vim.api.nvim_win_close, win, true)
    end
    if not opts.skip_focus_restore then
      M.restore_editor_focus(ed)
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
    local disp = sb.get_display_line(" ❯ ", "")
    vim.bo[f.buf].modifiable = true
    vim.api.nvim_buf_set_lines(f.buf, 0, -1, false, { disp })
    vim.bo[f.buf].modifiable = false
    local ns = vim.api.nvim_create_namespace("MinimalUIInput")
    vim.api.nvim_buf_clear_namespace(f.buf, ns, 0, -1)
    pcall(vim.api.nvim_buf_add_highlight, f.buf, ns, "FolderPickerSearch", 0, 0, 5)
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

    local sline = sb.get_display_line(" ❯ ", "Filter...")
    local lines = { sline, "" }
    local spans = {
      { 1, 0, 5, "FolderPickerSearch" },
    }
    if sb.text == "" then
      table.insert(spans, { 1, 5, #sline, "Comment" })
    end
    row_map = {}

    if #filtered == 0 then
      table.insert(lines, "   No matches")
      table.insert(spans, { #lines, 0, -1, "Comment" })
    else
      local last_i = math.min(#filtered, scroll_top + list_slots - 1)
      for i = scroll_top, last_i do
        local is_sel = (i == sel)
        local pfx = is_sel and " ▎ " or "   "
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
  if toast_win and vim.api.nvim_win_is_valid(toast_win) then
    pcall(vim.api.nvim_win_close, toast_win, true)
  end
  toast_win = nil
  if toast_buf and vim.api.nvim_buf_is_valid(toast_buf) then
    pcall(vim.api.nvim_buf_delete, toast_buf, { force = true })
  end
  toast_buf = nil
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
        if style_fn then
          style_fn(w, { winblend = 8 })
        else
          pcall(function()
            vim.wo[w].winblend = 8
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

local function install_gradient_win_hook()
  if vim.g._minimal_gradient_win_hook then
    return
  end
  vim.g._minimal_gradient_win_hook = true
  local orig_open = vim.api.nvim_open_win
  local orig_set_cfg = vim.api.nvim_win_set_config

  vim.api.nvim_open_win = function(buf, enter, cfg)
    if type(cfg) == "table" and cfg.relative == "editor" then
      local is_toast = false
      if buf and vim.api.nvim_buf_is_valid(buf) then
        pcall(function()
          is_toast = (vim.b[buf].is_toast == true)
        end)
      end
      if not is_toast and type(cfg.title) == "string" and cfg.title ~= "" then
        cfg = vim.tbl_extend("force", {}, cfg)
        cfg.title = M.gradient_title(cfg.title)
        cfg.title_pos = cfg.title_pos or "center"
      end
    end
    return orig_open(buf, enter, cfg)
  end

  vim.api.nvim_win_set_config = function(w, cfg)
    if
      w
      and vim.api.nvim_win_is_valid(w)
      and type(cfg) == "table"
      and type(cfg.title) == "string"
      and cfg.title ~= ""
    then
      local is_toast = false
      pcall(function()
        local b = vim.api.nvim_win_get_buf(w)
        is_toast = (b and vim.b[b].is_toast == true)
      end)
      local ok_c, cur_cfg = pcall(vim.api.nvim_win_get_config, w)
      if not is_toast and ok_c and cur_cfg and cur_cfg.relative and cur_cfg.relative ~= "" then
        cfg = vim.tbl_extend("force", {}, cfg)
        cfg.title = M.gradient_title(cfg.title)
        cfg.title_pos = cfg.title_pos or cur_cfg.title_pos or "center"
      end
    end
    return orig_set_cfg(w, cfg)
  end
end

install_gradient_win_hook()

function M.install_vim_ui()
  install_gradient_win_hook()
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
    return orig_echo(chunks, history, opts)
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
end

return M
