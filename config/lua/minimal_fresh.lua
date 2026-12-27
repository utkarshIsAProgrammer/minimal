-- =============================================================================
-- Minimal Fresh Features Module (Loaded lazily / on-demand for 0-bloat cold boot)
-- Brings Fresh editor workflows into Minimal:
--   1. Unified Quick Open, Command Palette, Symbols (@) & Go-to-Line (:) [Ctrl+P / Ctrl+Shift+P]
--   2. Live In-File Find & Replace Bar [Ctrl+F / Ctrl+H]
--   3. LSP Navigation: Go to Definition [F12], References [Shift+F12], Symbols [Ctrl+Shift+O], Back [Alt+-]
--   4. Block/Column Selection [Alt+Shift+Arrows], Case Conversion [Alt+U / Alt+L], Sort & Trim
--   5. Split Panes [Ctrl+], Git Hunk & Diff Actions, and Live Settings Toggles
-- =============================================================================

local M = {}

local core_utils = require("minimal_core_utils")
local minimal_prefs = require("minimal_prefs")
local function lazy_mod(name)
  return setmetatable({}, {
    __index = function(_, k)
      return require(name)[k]
    end,
    __newindex = function(_, k, v)
      require(name)[k] = v
    end,
  })
end
local minimal_chrome = lazy_mod("minimal_chrome")
local minimal_homescreen = lazy_mod("minimal_homescreen")
local minimal_ui_state = lazy_mod("minimal_ui_state")
local minimal_pickers = lazy_mod("minimal_pickers")
local minimal_diagnostics = lazy_mod("minimal_diagnostics")
local function get_keys() return require("minimal_keys") end
local minimal_lsp = lazy_mod("minimal_lsp")
local minimal_core = lazy_mod("minimal_core")
local minimal_panels = lazy_mod("minimal_panels")
local minimal_terminal = lazy_mod("minimal_terminal")
local minimal_session = lazy_mod("minimal_session")
local minimal_markdown = lazy_mod("minimal_markdown")

local find_editor_win = core_utils.find_editor_win
local safe_getcwd = core_utils.safe_getcwd
local get_listed_editor_bufs = core_utils.get_listed_editor_bufs
local safe_autocmd = core_utils.safe_autocmd

local function is_editable_buf(buf)
  if not buf or not vim.api.nvim_buf_is_valid(buf) then return false end
  local bt = vim.bo[buf].buftype
  local ft = vim.bo[buf].filetype
  return bt == ""
    and ft ~= "NvimTree"
    and ft ~= "minimal_home"
    and not vim.b[buf].is_picker
    and not vim.b[buf].is_homescreen
    and vim.bo[buf].modifiable
    and not vim.bo[buf].readonly
end

local function restore_editor_focus(ed)
  if _G.active_menu_close_fn ~= nil then
    return
  end
  local win = (ed and vim.api.nvim_win_is_valid(ed)) and ed or (find_editor_win and find_editor_win())
  if win and vim.api.nvim_win_is_valid(win) then
    pcall(vim.api.nvim_set_current_win, win)
    local b = vim.api.nvim_win_get_buf(win)
    local ft = vim.bo[b].filetype
    local bt = vim.bo[b].buftype
    if bt == "" and ft ~= "NvimTree" and ft ~= "minimal_home" and not vim.b[b].is_homescreen and not vim.b[b].is_picker then
      if
        vim.bo[b].modifiable
        and not vim.bo[b].readonly
        and not vim.wo[win].diff
        and not _G.vim_mode_active -- Vim mode: keep Normal mode, never auto-Insert
      then
        pcall(vim.cmd, "startinsert")
      end
    end
  end
end

-- Current pane if it is a real editor window, else the first editor window.
-- Split-aware targeting: with >1 split, file opens/splits must act on the
-- pane the user is in, not always the first pane (find_editor_win).
local function preferred_editor_win()
  local cur = vim.api.nvim_get_current_win()
  if cur and vim.api.nvim_win_is_valid(cur) and vim.api.nvim_win_get_config(cur).relative == "" then
    local b = vim.api.nvim_win_get_buf(cur)
    if vim.api.nvim_buf_is_valid(b) and vim.bo[b].buftype == "" then
      local ft = vim.bo[b].filetype
      if ft ~= "NvimTree" and ft ~= "minimal_home" and not vim.b[b].is_homescreen and not vim.b[b].is_picker then
        return cur
      end
    end
  end
  return find_editor_win and find_editor_win() or nil
end

local function open_file_in_editor(path, lnum, col0, target_win)
  if not path or path == "" then return end
  local p = minimal_prefs.prefs or minimal_prefs.defaults or {}
  local ed = nil
  if target_win and vim.api.nvim_win_is_valid(target_win) and vim.api.nvim_win_get_config(target_win).relative == "" then
    ed = target_win
  elseif p.reuseWindow ~= false then
    for _, w in ipairs(vim.api.nvim_list_wins()) do
      if vim.api.nvim_win_is_valid(w) then
        local cfg = vim.api.nvim_win_get_config(w)
        if cfg.relative == "" then
          local b = vim.api.nvim_win_get_buf(w)
          if vim.api.nvim_buf_is_valid(b) and vim.bo[b].buftype == "" and vim.api.nvim_buf_get_name(b) == "" and not vim.bo[b].modified then
            local ft = vim.bo[b].filetype
            if ft ~= "NvimTree" and ft ~= "minimal_home" then
              ed = w
              break
            end
          end
        end
      end
    end
  end
  if not ed then
    ed = preferred_editor_win()
  end
  if not ed or not vim.api.nvim_win_is_valid(ed) then
    pcall(vim.cmd, "rightbelow vsplit")
    ed = vim.api.nvim_get_current_win()
  else
    pcall(vim.api.nvim_set_current_win, ed)
  end

  local ok_edit, err = pcall(vim.cmd, "silent! edit " .. vim.fn.fnameescape(path))
  if not ok_edit then
    vim.notify("Could not open file: " .. tostring(err), vim.log.levels.WARN)
    return
  end

  if minimal_homescreen.Homescreen and minimal_homescreen.Homescreen.buf and vim.api.nvim_buf_is_valid(minimal_homescreen.Homescreen.buf) then
    if minimal_homescreen.Homescreen.buf ~= vim.api.nvim_get_current_buf() then
      pcall(vim.api.nvim_buf_delete, minimal_homescreen.Homescreen.buf, { force = true })
      minimal_homescreen.Homescreen.buf = nil
    end
  end

  if lnum then
    local total = vim.api.nvim_buf_line_count(0)
    local r = math.max(1, math.min(total, tonumber(lnum) or 1))
    local line = vim.api.nvim_buf_get_lines(0, r - 1, r, false)[1] or ""
    local c = math.max(0, math.min(#line, tonumber(col0) or 0))
    pcall(vim.api.nvim_win_set_cursor, 0, { r, c })
    pcall(vim.cmd, "normal! zz")
  end

  restore_editor_focus(ed)
end

-- =============================================================================
-- 1. Live Settings Toggles (persisted via minimal_prefs.prefs)
-- =============================================================================
function M.toggle_pref(key, label, on_apply)
  minimal_prefs.prefs = minimal_prefs.prefs or {}
  minimal_prefs.prefs[key] = not minimal_prefs.prefs[key]
  if key == "relativenumber" then
    minimal_prefs.prefs.lineNumbers = minimal_prefs.prefs[key] and "relative" or "on"
  end
  if minimal_prefs.save then minimal_prefs.save() end
  if on_apply then pcall(on_apply, minimal_prefs.prefs[key]) end
  if minimal_core.apply_minimal_prefs then pcall(minimal_core.apply_minimal_prefs) end
  vim.notify(string.format("%s: %s", label, minimal_prefs.prefs[key] and "ON" or "OFF"), vim.log.levels.INFO)
end

function M.toggle_spell_check()
  local buf = vim.api.nvim_get_current_buf()
  local win = vim.api.nvim_get_current_win()
  if vim.bo[buf].buftype ~= "" or vim.bo[buf].filetype == "NvimTree" then
    M.toggle_pref("spellCheck", "Spell Check")
    return
  end
  local new_val = not vim.wo[win].spell
  vim.b[buf].spell_override = new_val
  vim.wo[win].spell = new_val
  vim.notify("Spell Check (this file): " .. (new_val and "ON" or "OFF"), vim.log.levels.INFO)
end

function M.toggle_relative_numbers()
  M.toggle_pref("relativenumber", "Relative Line Numbers", function(val)
    for _, w in ipairs(vim.api.nvim_list_wins()) do
      if vim.api.nvim_win_is_valid(w) then
        local b = vim.api.nvim_win_get_buf(w)
        if vim.bo[b].buftype == "" and vim.bo[b].filetype ~= "NvimTree" and vim.bo[b].filetype ~= "minimal_home" and not vim.b[b].is_picker then
          vim.wo[w].relativenumber = val
        end
      end
    end
  end)
end

function M.toggle_breadcrumbs()
  M.toggle_pref("breadcrumbs", "Breadcrumbs Bar", function()
    if _G.update_window_winbar then
      for _, w in ipairs(vim.api.nvim_list_wins()) do
        if vim.api.nvim_win_is_valid(w) then
          _G.update_window_winbar(w)
        end
      end
    end
  end)
end

function M.toggle_indent_guides()
  local order = { "off", "mono", "rainbow" }
  local p = _G.minimal_prefs or _G.minimal_default_prefs or {}
  local cur = p.indentGuides or "off"
  local nxt = "off"
  for i, v in ipairs(order) do
    if v == cur then
      nxt = order[(i % #order) + 1]
      break
    end
  end
  if prefs.prefs == nil then prefs.prefs = vim.deepcopy(prefs.defaults or {}) end
  prefs.prefs.indentGuides = nxt
  if prefs.save then pcall(prefs.save) end
  schedule_apply({ indentGuides = true }, true)
  local ok, ibl = pcall(require, "ibl")
  if ok and ibl.update then
    pcall(ibl.update, { enabled = (nxt ~= "off") })
  end
  vim.notify("Indent Guides: " .. nxt, vim.log.levels.INFO)
end

function M.toggle_inline_diagnostics()
  M.toggle_pref("inline_diagnostics", "Inline Diagnostics", function()
    if minimal_diagnostics.apply_minimal_diagnostic_config then
      minimal_diagnostics.apply_minimal_diagnostic_config()
    end
  end)
end

function M.cycle_inline_diagnostic_style()
  local order = {
    { value = "inline", label = "Inline (End of Line)" },
    { value = "current_line", label = "Arrows (Current Line)" },
    { value = "virtual_lines", label = "Arrows & Multiline" },
  }
  minimal_prefs.prefs = minimal_prefs.prefs or {}
  local cur = minimal_prefs.prefs.inlineDiagnosticStyle or "inline"
  local next_idx = 1
  for i, item in ipairs(order) do
    if item.value == cur then
      next_idx = (i % #order) + 1
      break
    end
  end
  local chosen = order[next_idx]
  minimal_prefs.prefs.inlineDiagnosticStyle = chosen.value
  minimal_prefs.prefs.inline_diagnostics = true
  if minimal_prefs.save then minimal_prefs.save() end
  if minimal_diagnostics.apply_minimal_diagnostic_config then
    minimal_diagnostics.apply_minimal_diagnostic_config()
  end
  vim.notify("Inline Diagnostic Style: " .. chosen.label, vim.log.levels.INFO)
end

function M.toggle_word_wrap()
  M.toggle_pref("wrap", "Word Wrap", function(val)
    for _, w in ipairs(vim.api.nvim_list_wins()) do
      if vim.api.nvim_win_is_valid(w) then
        local b = vim.api.nvim_win_get_buf(w)
        if vim.bo[b].buftype == "" and vim.bo[b].filetype ~= "NvimTree" and vim.bo[b].filetype ~= "minimal_home" then
          vim.wo[w].wrap = val
        end
      end
    end
  end)
end

-- =============================================================================
-- 2. LSP Navigation & Symbols (F12, Shift+F12, Ctrl+Shift+O, Alt+-)
-- =============================================================================
function M.goto_definition()
  local buf = vim.api.nvim_get_current_buf()
  local bname = vim.api.nvim_buf_get_name(buf)
  if (vim.bo[buf].buftype ~= "" and not bname:match("^jdt://")) or vim.bo[buf].filetype == "NvimTree" then
    return
  end
  local clients = vim.lsp.get_clients({ bufnr = buf })
  local has_def, has_type, has_decl = false, false, false
  for _, c in ipairs(clients) do
    local caps = c.server_capabilities or {}
    if caps.definitionProvider then has_def = true end
    if caps.typeDefinitionProvider then has_type = true end
    if caps.declarationProvider then has_decl = true end
  end
  if not (has_def or has_type or has_decl) then
    vim.notify("No definition yet: " .. (vim.bo[buf].filetype ~= "" and vim.bo[buf].filetype or "this file"), vim.log.levels.INFO)
    return
  end

  local function handle_items(items)
    if not items or #items == 0 then return false end
    -- Deduplicate identical target locations
    local unique = {}
    local seen = {}
    for _, it in ipairs(items) do
      local key = string.format("%s:%s:%s", tostring(it.filename or ""), tostring(it.lnum or 1), tostring(it.col or 1))
      if not seen[key] then
        seen[key] = true
        table.insert(unique, it)
      end
    end
    if #unique == 1 then
      local first = unique[1]
      if first.filename then
        vim.cmd("normal! m'")
        open_file_in_editor(first.filename, first.lnum, (first.col or 1) - 1)
        return true
      end
      return false
    end
    vim.cmd("normal! m'")
    M.show_location_picker("Go to Definition", unique)
    return true
  end

  local function try_fallback_decl()
    if has_decl and vim.lsp.buf.declaration then
      vim.lsp.buf.declaration({
        on_list = function(opts)
          if not handle_items(opts and opts.items) then
            vim.notify("No definition found at cursor", vim.log.levels.INFO)
          end
        end,
      })
    else
      vim.notify("No definition found at cursor", vim.log.levels.INFO)
    end
  end

  local function try_fallback_type()
    if has_type and vim.lsp.buf.type_definition then
      vim.lsp.buf.type_definition({
        on_list = function(opts)
          if not handle_items(opts and opts.items) then
            try_fallback_decl()
          end
        end,
      })
    else
      try_fallback_decl()
    end
  end

  if has_def then
    vim.lsp.buf.definition({
      on_list = function(opts)
        if not handle_items(opts and opts.items) then
          try_fallback_type()
        end
      end,
    })
  else
    try_fallback_type()
  end
end

function M.show_location_picker(title, items)
  if not items or #items == 0 then
    vim.notify(title .. ": nothing found", vim.log.levels.INFO)
    return
  end

  local cwd = (safe_getcwd and safe_getcwd()) or vim.fn.getcwd()
  local entries = {}
  for _, it in ipairs(items) do
    local path = it.filename or (it.bufnr and vim.api.nvim_buf_get_name(it.bufnr)) or ""
    local rel = path
    if cwd ~= "" and path:sub(1, #cwd) == cwd then
      rel = path:sub(#cwd + 2)
    end
    local lnum = tonumber(it.lnum) or 1
    local col = tonumber(it.col) or 1
    local text = vim.trim(it.text or "")
    table.insert(entries, {
      path = path,
      lnum = lnum,
      col0 = math.max(0, col - 1),
      display = string.format(" %s:%d  │  %s", rel, lnum, text),
    })
  end

  local ed = find_editor_win and find_editor_win() or vim.api.nvim_get_current_win()
  local buf = vim.api.nvim_create_buf(false, true)
  vim.b[buf].is_picker = true
  vim.bo[buf].buftype = "nofile"
  vim.bo[buf].bufhidden = "wipe"

  local ui = vim.api.nvim_list_uis()[1] or { width = 120, height = 40 }
  local width = math.min(72, math.max(42, ui.width - 6))
  local height = math.min(14, math.max(3, #entries))
  local row = math.max(1, math.floor((ui.height - height) / 3))
  local col = math.max(1, math.floor((ui.width - width) / 2))

  local g_title = " " .. title .. " "
  local win = vim.api.nvim_open_win(buf, true, {
    relative = "editor",
    row = row,
    col = col,
    width = width,
    height = height,
    style = "minimal",
    border = "none",
    zindex = 55,
  })
  vim.cmd("stopinsert")
  vim.wo[win].cursorline = false
  vim.wo[win].wrap = false
  vim.wo[win].winhighlight = "Normal:MinimalFloatSurface,NormalFloat:MinimalFloatSurface"
  if minimal_chrome.style_minimal_float_win then minimal_chrome.style_minimal_float_win(win) else pcall(function() vim.wo[win].winblend = 6 end) end

  local function close_fn()
    minimal_ui_state.clear_active_menu(close_fn)
    if minimal_ui_state.restore_picker_cursor then pcall(minimal_ui_state.restore_picker_cursor) end
    if win and vim.api.nvim_win_is_valid(win) then
      pcall(vim.api.nvim_win_close, win, true)
    end
    restore_editor_focus(ed)
  end
  minimal_ui_state.register_active_menu(close_fn, win)

  local idx = 1
  local max_h = height
  local row_map = {}
  local function render()
    if not vim.api.nvim_buf_is_valid(buf) then return end
    local start_i = math.max(1, idx - max_h + 1)
    local end_i = math.min(#entries, start_i + max_h - 1)
    local lines = {}
    row_map = {}
    for i = start_i, end_i do
      local pfx = (i == idx) and " ❯" or "  "
      local line = pfx .. entries[i].display
      if #line > width - 1 then line = line:sub(1, width - 4) .. "..." end
      table.insert(lines, line)
      row_map[#lines] = i
    end
    vim.bo[buf].modifiable = true
    vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
    vim.bo[buf].modifiable = false
    local ns = vim.api.nvim_create_namespace("MinimalLocPicker")
    vim.api.nvim_buf_clear_namespace(buf, ns, 0, -1)
    local sel_row = idx - start_i
    if sel_row >= 0 and sel_row < #lines then
      vim.api.nvim_buf_add_highlight(buf, ns, "FolderPickerSelected", sel_row, 0, -1)
    end
  end

  local function accept()
    local target = entries[idx]
    close_fn()
    if target and target.path ~= "" then
      vim.cmd("normal! m'")
      open_file_in_editor(target.path, target.lnum, target.col0)
    end
  end

  local function move(delta)
    idx = ((idx - 1 + delta) % #entries) + 1
    render()
  end

  render()
  vim.keymap.set({ "n", "i", "s", "v" }, "<Down>", function() move(1) end, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "<C-n>", function() move(1) end, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "<Up>", function() move(-1) end, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "<C-p>", function() move(-1) end, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "<ScrollWheelDown>", function() move(1) end, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "<ScrollWheelUp>", function() move(-1) end, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "<ScrollWheelLeft>", "<nop>", { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "<ScrollWheelRight>", "<nop>", { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "<LeftMouse>", function()
    local ok_m, mp = pcall(vim.fn.getmousepos)
    if ok_m and mp and mp.winid == win then
      if row_map[mp.line] then
        idx = row_map[mp.line]
        accept()
      end
    else
      close_fn()
    end
  end, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "<C-e>", function()
    local snap = vim.deepcopy(entries)
    close_fn()
    local p_ok, panels_mod = pcall(require, "minimal_panels")
    if p_ok and panels_mod and panels_mod.open_multi_buffer then
      vim.schedule(function() panels_mod.open_multi_buffer("Multi-Buffer: " .. (title or "Locations"), snap) end)
    end
  end, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "<M-e>", function()
    local snap = vim.deepcopy(entries)
    close_fn()
    local p_ok, panels_mod = pcall(require, "minimal_panels")
    if p_ok and panels_mod and panels_mod.open_multi_buffer then
      vim.schedule(function() panels_mod.open_multi_buffer("Multi-Buffer: " .. (title or "Locations"), snap) end)
    end
  end, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "<CR>", accept, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "<Esc>", close_fn, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "<C-c>", close_fn, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "q", close_fn, { buffer = buf, nowait = true })
  safe_autocmd("WinLeave", { buffer = buf, once = true, callback = close_fn })
end

function M.find_references()
  local buf = vim.api.nvim_get_current_buf()
  if vim.bo[buf].buftype ~= "" or vim.bo[buf].filetype == "NvimTree" then return end
  local clients = vim.lsp.get_clients({ bufnr = buf })
  local has_ref = false
  for _, c in ipairs(clients) do
    if c.server_capabilities and c.server_capabilities.referencesProvider then
      has_ref = true
      break
    end
  end
  if not has_ref then
    vim.notify("No LSP References available for this file", vim.log.levels.INFO)
    return
  end
  vim.lsp.buf.references(nil, {
    on_list = function(opts)
      M.show_location_picker("References", opts and opts.items or {})
    end,
  })
end

function M.jump_back()
  local ed = find_editor_win and find_editor_win() or nil
  if ed and vim.api.nvim_win_is_valid(ed) then
    vim.api.nvim_set_current_win(ed)
  end
  pcall(vim.cmd, "normal! \15") -- <C-o> jump back in jumplist
  restore_editor_focus(ed)
end

-- =============================================================================
-- 3. Document Symbols Collector (LSP + Tree-sitter fallback)
-- =============================================================================
local lsp_symbol_kinds = {
  [5] = "Class", [6] = "Method", [9] = "Constructor", [10] = "Enum",
  [11] = "Interface", [12] = "Function", [13] = "Variable", [14] = "Constant",
  [23] = "Struct",
}

local function flatten_document_symbols(syms, prefix, results)
  for _, s in ipairs(syms) do
    local r = (s.selectionRange or s.range or (s.location and s.location.range))
    local lnum = (r and r.start and (r.start.line + 1)) or 1
    local col0 = (r and r.start and r.start.character) or 0
    local kind = lsp_symbol_kinds[s.kind] or "Symbol"
    local label = prefix ~= "" and (prefix .. "." .. (s.name or "")) or (s.name or "")
    table.insert(results, { name = label, kind = kind, lnum = lnum, col0 = col0 })
    if type(s.children) == "table" and #s.children > 0 then
      flatten_document_symbols(s.children, label, results)
    end
  end
end

local function collect_symbols_fallback(buf)
  local results = {}
  -- Fallback: fast regex/Tree-sitter scan for common defs
  local lines = vim.api.nvim_buf_get_lines(buf, 0, math.min(2000, vim.api.nvim_buf_line_count(buf)), false)
  for idx, l in ipairs(lines) do
    local name = l:match("^%s*export%s+async%s+function%s+([%w_]+)")
      or l:match("^%s*export%s+function%s+([%w_]+)")
      or l:match("^%s*async%s+function%s+([%w_]+)")
      or l:match("^%s*function%s+([%w_%.]+)")
      or l:match("^%s*local%s+function%s+([%w_]+)")
      or l:match("^%s*def%s+([%w_]+)")
      or l:match("^%s*async%s+def%s+([%w_]+)")
      or l:match("^%s*func%s+%(?[^%)]*%)?%s*([%w_]+)")
      or l:match("^%s*pub%s+fn%s+([%w_]+)")
      or l:match("^%s*fn%s+([%w_]+)")
      or l:match("^%s*class%s+([%w_]+)")
      or l:match("^%s*export%s+class%s+([%w_]+)")
      or l:match("^%s*interface%s+([%w_]+)")
      or l:match("^%s*type%s+([%w_]+)")
      or l:match("^%s*struct%s+([%w_]+)")
      or l:match("^%s*(#+)%s+(.+)$")
    if name then
      if l:match("^%s*#+%s+") then
        local hashes, htxt = l:match("^%s*(#+)%s+(.+)$")
        if htxt then
          table.insert(results, { name = hashes .. " " .. htxt, kind = "Heading", lnum = idx, col0 = 0 })
        end
      else
        table.insert(results, { name = name, kind = "Symbol", lnum = idx, col0 = 0 })
      end
    end
  end
  return results
end


-- Non-blocking variant: falls back to regex symbols immediately via cb when
-- no LSP client answers (or answers empty).
local function collect_document_symbols_async(buf, cb)
  local client = nil
  for _, c in ipairs(vim.lsp.get_clients({ bufnr = buf })) do
    if c:supports_method("textDocument/documentSymbol") then client = c break end
  end
  if not client then
    cb(collect_symbols_fallback(buf))
    return
  end
  local params = { textDocument = vim.lsp.util.make_text_document_params(buf) }
  local done = false
  local function finish(syms)
    if done then return end
    done = true
    if type(syms) == "table" and #syms > 0 then
      local results = {}
      flatten_document_symbols(syms, "", results)
      cb(results)
    else
      cb(collect_symbols_fallback(buf))
    end
  end
  client:request("textDocument/documentSymbol", params, function(err, res)
    vim.schedule(function()
      if err or not res then finish(nil) else finish(res.result) end
    end)
  end, buf)
  vim.defer_fn(function() finish(nil) end, 900)
end

-- =============================================================================
-- 4. Split Panes, Case Conversion, Sort & Trim, Block Selection, Git Hunks
-- =============================================================================
function M.switch_window(dir)
  pcall(vim.cmd, "wincmd " .. dir)
  local cur_win = vim.api.nvim_get_current_win()
  local b = vim.api.nvim_win_get_buf(cur_win)
  if vim.bo[b].buftype == "terminal" or (vim.bo[b].buftype == "" and vim.bo[b].filetype ~= "NvimTree" and vim.bo[b].filetype ~= "minimal_home") then
    pcall(vim.cmd, "startinsert")
  end
end

function M.convert_case(to_upper)
  local buf = vim.api.nvim_get_current_buf()
  if not is_editable_buf(buf) then return end
  local m = vim.fn.mode()
  vim.o.undolevels = vim.o.undolevels

  if m:match("[vVsS\22\19]") then
    if m == "s" or m == "S" or m == "\19" then
      vim.api.nvim_feedkeys(vim.api.nvim_replace_termcodes("<C-g>", true, false, true), "nx", false)
    end
    local vpos = vim.fn.getpos("v")
    local cpos = vim.fn.getpos(".")
    local line_count = vim.api.nvim_buf_line_count(buf)
    local s_row = math.max(0, math.min(line_count - 1, vpos[2] - 1))
    local s_col = math.max(0, vpos[3] - 1)
    local e_row = math.max(0, math.min(line_count - 1, cpos[2] - 1))
    local e_col = math.max(0, cpos[3] - 1)
    if s_row > e_row or (s_row == e_row and s_col > e_col) then
      s_row, e_row = e_row, s_row
      s_col, e_col = e_col, s_col
    end
    local end_line = vim.api.nvim_buf_get_lines(buf, e_row, e_row + 1, false)[1] or ""
    if m == "V" or m == "S" then
      s_col = 0
      e_col = #end_line
    elseif vim.o.selection ~= "exclusive" and e_col < #end_line then
      local ch = vim.fn.strcharpart(end_line:sub(e_col + 1), 0, 1)
      e_col = math.min(#end_line, e_col + math.max(1, #ch))
    end
    vim.api.nvim_feedkeys(vim.api.nvim_replace_termcodes("<C-\\><C-n>", true, false, true), "nx", false)
    local ok_t, text_lines = pcall(vim.api.nvim_buf_get_text, buf, s_row, s_col, e_row, e_col, {})
    if ok_t and type(text_lines) == "table" and #text_lines > 0 then
      for i, tl in ipairs(text_lines) do
        text_lines[i] = to_upper and tl:upper() or tl:lower()
      end
      pcall(vim.api.nvim_buf_set_text, buf, s_row, s_col, e_row, e_col, text_lines)
    end
    pcall(vim.cmd, "startinsert")
  else
    local cur = vim.api.nvim_win_get_cursor(0)
    local row, col0 = cur[1], cur[2]
    local line = vim.api.nvim_buf_get_lines(buf, row - 1, row, false)[1] or ""
    if #line == 0 then return end
    local idx = math.min(#line, col0 + 1)
    if not line:sub(idx, idx):match("[%w_]") and col0 >= 1 and line:sub(col0, col0):match("[%w_]") then
      idx = col0
    end
    if not line:sub(idx, idx):match("[%w_]") then return end
    local s, e = idx, idx
    while s > 1 and line:sub(s - 1, s - 1):match("[%w_]") do s = s - 1 end
    while e < #line and line:sub(e + 1, e + 1):match("[%w_]") do e = e + 1 end
    local word = line:sub(s, e)
    local repl = to_upper and word:upper() or word:lower()
    pcall(vim.api.nvim_buf_set_text, buf, row - 1, s - 1, row - 1, e, { repl })
    pcall(vim.api.nvim_win_set_cursor, 0, { row, col0 })
  end
end

function M.sort_lines()
  local buf = vim.api.nvim_get_current_buf()
  if not is_editable_buf(buf) then return end
  vim.o.undolevels = vim.o.undolevels
  local m = vim.fn.mode()
  local r1, r2 = 1, vim.api.nvim_buf_line_count(buf)
  if m:match("[vVsS\22\19]") then
    local v1 = vim.fn.getpos("v")[2]
    local v2 = vim.fn.getcurpos()[2]
    r1 = math.min(v1, v2)
    r2 = math.max(v1, v2)
    vim.api.nvim_feedkeys(vim.api.nvim_replace_termcodes("<C-\\><C-n>", true, false, true), "nx", false)
  end
  local lines = vim.api.nvim_buf_get_lines(buf, r1 - 1, r2, false)
  table.sort(lines, function(a, b) return a:lower() < b:lower() end)
  vim.api.nvim_buf_set_lines(buf, r1 - 1, r2, false, lines)
  restore_editor_focus()
  vim.notify("Sorted lines " .. r1 .. "–" .. r2, vim.log.levels.INFO)
end

function M.trim_trailing_whitespace()
  local buf = vim.api.nvim_get_current_buf()
  if not is_editable_buf(buf) then return end
  vim.o.undolevels = vim.o.undolevels
  local lines = vim.api.nvim_buf_get_lines(buf, 0, -1, false)
  local changed = 0
  for i, l in ipairs(lines) do
    local trimmed = l:gsub("%s+$", "")
    if trimmed ~= l then
      lines[i] = trimmed
      changed = changed + 1
    end
  end
  if changed > 0 then
    local cur = vim.api.nvim_win_get_cursor(0)
    vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
    local new_l = lines[cur[1]] or ""
    pcall(vim.api.nvim_win_set_cursor, 0, { cur[1], math.min(cur[2], #new_l) })
  end
  vim.notify("Trimmed trailing whitespace on " .. changed .. " line(s)", vim.log.levels.INFO)
end

function M.block_select(dir)
  local buf = vim.api.nvim_get_current_buf()
  if not is_editable_buf(buf) then return "" end
  local m = vim.fn.mode()
  local motion = ({ up = "k", down = "j", left = "h", right = "l" })[dir] or "j"
  if m == "i" then
    return "<C-\\><C-n><C-v>" .. motion
  elseif m == "n" then
    return "<C-v>" .. motion
  elseif m == "s" or m == "S" or m == "\19" then
    return "<C-g><C-v>" .. motion
  elseif m == "v" or m == "V" then
    return "<C-v>" .. motion
  end
  return motion
end

function M.git_action(act)
  local ok_gs, gs = pcall(require, "gitsigns")
  if not ok_gs then
    vim.notify("Git signs not loaded", vim.log.levels.INFO)
    return
  end
  if act == "preview" then pcall(gs.preview_hunk)
  elseif act == "stage" then pcall(gs.stage_hunk)
  elseif act == "reset" then pcall(gs.reset_hunk)
  elseif act == "blame" then pcall(gs.toggle_current_line_blame)
  elseif act == "next" then pcall(gs.nav_hunk, "next")
  elseif act == "prev" then pcall(gs.nav_hunk, "prev")
  elseif act == "diff" then pcall(gs.diffthis)
  end
end

-- =============================================================================
-- 5. Live In-File Find & Replace Bar (Ctrl+F / Ctrl+H)
-- =============================================================================
local find_hl_ns = vim.api.nvim_create_namespace("MinimalLiveFind")

function M.open_find_replace(show_replace)
  local ed = find_editor_win and find_editor_win() or vim.api.nvim_get_current_win()
  if not ed or not vim.api.nvim_win_is_valid(ed) then return end
  local target_buf = vim.api.nvim_win_get_buf(ed)
  if vim.bo[target_buf].filetype == "NvimTree" or vim.bo[target_buf].buftype == "terminal" or vim.bo[target_buf].filetype == "minimal_home" or vim.b[target_buf].is_picker then
    return
  end
  vim.api.nvim_set_current_win(ed)

  -- Pre-populate with selection if active
  local init_query = ""
  local m = vim.fn.mode()
  if m:match("[vVsS\22\19]") then
    local vpos = vim.fn.getpos("v")
    local cpos = vim.fn.getpos(".")
    if vpos[2] == cpos[2] then
      local s_c = math.min(vpos[3], cpos[3]) - 1
      local e_c = math.max(vpos[3], cpos[3])
      local line = vim.api.nvim_buf_get_lines(target_buf, vpos[2] - 1, vpos[2], false)[1] or ""
      if e_c > s_c then
        init_query = line:sub(s_c + 1, e_c)
      end
    end
    vim.api.nvim_feedkeys(vim.api.nvim_replace_termcodes("<C-\\><C-n>", true, false, true), "nx", false)
  end

  local case_sensitive = false
  local use_regex = false
  local replace_visible = (show_replace == true)
  local active_field = "find" -- "find" | "replace"
  local matches = {}
  local cur_match_idx = 0

  local fbuf = vim.api.nvim_create_buf(false, true)
  vim.b[fbuf].is_picker = true
  vim.bo[fbuf].buftype = "nofile"
  vim.bo[fbuf].bufhidden = "wipe"

  local ed_w = vim.api.nvim_win_get_width(ed)
  local width = math.min(46, math.max(30, ed_w - 4))
  local ed_pos = vim.api.nvim_win_get_position(ed)
  local row = ed_pos[1] + 1
  local col = ed_pos[2] + math.max(1, ed_w - width - 2)

  local fwin = vim.api.nvim_open_win(fbuf, true, {
    relative = "editor",
    row = row,
    col = col,
    width = width,
    height = replace_visible and 2 or 1,
    style = "minimal",
    border = "rounded",
    title = "",
    zindex = 55,
  })
  vim.cmd("stopinsert")
  vim.wo[fwin].cursorline = false
  vim.wo[fwin].wrap = false
  vim.wo[fwin].winhighlight = "Normal:NormalFloat,FloatBorder:FloatBorder"
  if minimal_chrome.style_minimal_float_win then minimal_chrome.style_minimal_float_win(fwin, { animate = false }) else pcall(function() vim.wo[fwin].winblend = 6 end) end

  local sb_find, sb_repl

  local function clear_highlights()
    if vim.api.nvim_buf_is_valid(target_buf) then
      pcall(vim.api.nvim_buf_clear_namespace, target_buf, find_hl_ns, 0, -1)
    end
  end

  local function close_find()
    clear_highlights()
    minimal_ui_state.clear_active_menu(close_find)
    if fwin and vim.api.nvim_win_is_valid(fwin) then
      pcall(vim.api.nvim_win_close, fwin, true)
    end
    restore_editor_focus(ed)
  end
  minimal_ui_state.register_active_menu(close_find, fwin)

  local _fr_lower_cache = { tick = -1, lines = nil, lowered = nil }
  local function compute_matches(jump_nearest)
    matches = {}
    clear_highlights()
    local q = sb_find and sb_find.get_text() or ""
    if q == "" or not vim.api.nvim_buf_is_valid(target_buf) then
      cur_match_idx = 0
      return
    end

    local tick = vim.api.nvim_buf_get_changedtick(target_buf)
    local lines, lowered
    if not use_regex and _fr_lower_cache.tick == tick and _fr_lower_cache.lines then
      lines = _fr_lower_cache.lines
      lowered = _fr_lower_cache.lowered
    else
      lines = vim.api.nvim_buf_get_lines(target_buf, 0, -1, false)
      if not use_regex and not case_sensitive then
        lowered = {}
        for i, ln in ipairs(lines) do lowered[i] = ln:lower() end
      end
      _fr_lower_cache = { tick = tick, lines = lines, lowered = lowered }
    end
    local q_cmp = case_sensitive and q or q:lower()
    local compiled_re = nil
    if use_regex then
      local prefix = case_sensitive and "\\C" or "\\c"
      local ok_re, re = pcall(vim.regex, prefix .. q)
      if ok_re and re then
        compiled_re = re
      else
        cur_match_idx = 0
        return
      end
    end

    for l_idx, line in ipairs(lines) do
      if compiled_re then
        local pos = 0
        while pos <= #line do
          local s, e = compiled_re:match_str(line:sub(pos + 1))
          if not s or not e or e <= s then break end
          table.insert(matches, { lnum = l_idx, s = pos + s, e = pos + e })
          pos = pos + e
        end
      else
        local hay = case_sensitive and line or (lowered and lowered[l_idx] or line:lower())
        local pos = 1
        while pos <= #hay do
          local s, e = hay:find(q_cmp, pos, true)
          if not s then break end
          table.insert(matches, { lnum = l_idx, s = s - 1, e = e })
          pos = e + 1
        end
      end
      if #matches >= 2000 then break end
    end

    -- Highlight only matches in the editor viewport (+margin); the match
    -- list itself stays complete for counting/navigation.
    local _vtop, _vbot = 1, #lines
    if ed and vim.api.nvim_win_is_valid(ed) then
      local _vis = vim.api.nvim_win_call(ed, function()
        return { vim.fn.line("w0"), vim.fn.line("w$") }
      end)
      if _vis and _vis[1] and _vis[2] then
        _vtop = math.max(1, _vis[1] - 5)
        _vbot = math.min(#lines, _vis[2] + 5)
      end
    end
    for _, m_it in ipairs(matches) do
      if m_it.lnum >= _vtop and m_it.lnum <= _vbot then
        pcall(vim.api.nvim_buf_add_highlight, target_buf, find_hl_ns, "Search", m_it.lnum - 1, m_it.s, m_it.e)
      end
    end

    if #matches == 0 then
      cur_match_idx = 0
      return
    end

    if jump_nearest and vim.api.nvim_win_is_valid(ed) then
      local cur = vim.api.nvim_win_get_cursor(ed)
      local picked = 1
      for i, m_it in ipairs(matches) do
        if m_it.lnum > cur[1] or (m_it.lnum == cur[1] and m_it.s >= cur[2]) then
          picked = i
          break
        end
      end
      cur_match_idx = picked
    elseif cur_match_idx < 1 or cur_match_idx > #matches then
      cur_match_idx = 1
    end

    local active_m = matches[cur_match_idx]
    if active_m and vim.api.nvim_win_is_valid(ed) then
      pcall(vim.api.nvim_buf_add_highlight, target_buf, find_hl_ns, "IncSearch", active_m.lnum - 1, active_m.s, active_m.e)
      pcall(vim.api.nvim_win_set_cursor, ed, { active_m.lnum, active_m.s })
    end
  end

  local function render()
    if not vim.api.nvim_buf_is_valid(fbuf) or not vim.api.nvim_win_is_valid(fwin) then return end
    local count_str = (#matches > 0) and string.format("%d/%d", cur_match_idx, #matches) or (sb_find.get_text() ~= "" and "0/0" or "")
    local mode_tags = {}
    if case_sensitive then table.insert(mode_tags, "Aa") end
    if use_regex then table.insert(mode_tags, ".*") end
    if count_str ~= "" then table.insert(mode_tags, count_str) end
    local right_meta = (#mode_tags > 0) and (" " .. table.concat(mode_tags, " ")) or ""
    local find_prompt = (active_field == "find") and " / " or "   "
    local find_line = sb_find.get_display_line(find_prompt, "Find...")
    local max_left = math.max(12, width - vim.fn.strdisplaywidth(right_meta) - 2)
    if vim.fn.strdisplaywidth(find_line) > max_left then
      find_line = vim.fn.strcharpart(find_line, 0, max_left - 2) .. ".."
    end
    local f_gap = math.max(1, width - vim.fn.strdisplaywidth(find_line) - vim.fn.strdisplaywidth(right_meta) - 1)
    local top_row = find_line .. string.rep(" ", f_gap) .. right_meta
    local lines = { top_row }
    if replace_visible then
      local repl_prompt = (active_field == "replace") and " / " or "   "
      table.insert(lines, sb_repl.get_display_line(repl_prompt, "Replace..."))
    end

    pcall(vim.api.nvim_win_set_config, fwin, {
      relative = "editor",
      row = row,
      col = col,
      width = width,
      height = #lines,
    })
    vim.bo[fbuf].modifiable = true
    vim.api.nvim_buf_set_lines(fbuf, 0, -1, false, lines)
    vim.bo[fbuf].modifiable = false

    local ns = vim.api.nvim_create_namespace("FindBarUI")
    vim.api.nvim_buf_clear_namespace(fbuf, ns, 0, -1)
    pcall(vim.api.nvim_buf_add_highlight, fbuf, ns, "FolderPickerSearch", 0, 0, #find_prompt)
    if right_meta ~= "" then
      pcall(vim.api.nvim_buf_add_highlight, fbuf, ns, "Comment", 0, #top_row - #right_meta, #top_row)
    end
    if replace_visible then
      pcall(vim.api.nvim_buf_add_highlight, fbuf, ns, "FolderPickerSearch", 1, 0, 3)
    end
  end

  sb_find = minimal_pickers.make_searchbar(init_query, function(_, cursor_only)
    if not cursor_only then compute_matches(true) end
    render()
  end)
  sb_repl = minimal_pickers.make_searchbar("", function()
    render()
  end)

  local sb_proxy = {}
  for _, method in ipairs({
    "insert", "backspace", "delete_forward",
    "move_left", "move_right", "move_word_left", "move_word_right",
    "delete_word_backward", "delete_word_forward", "home", "end_pos", "clear",
  }) do
    sb_proxy[method] = function(...)
      local target_sb = (active_field == "replace") and sb_repl or sb_find
      if target_sb and target_sb[method] then
        return target_sb[method](...)
      end
    end
  end
  minimal_pickers.bind_searchbar_keys(fbuf, sb_proxy)

  local function step_match(delta)
    if #matches == 0 then return end
    cur_match_idx = ((cur_match_idx - 1 + delta) % #matches) + 1
    compute_matches(false)
    render()
  end

  local function replace_current()
    if not is_editable_buf(target_buf) or #matches == 0 or cur_match_idx < 1 then return end
    local m_it = matches[cur_match_idx]
    local repl = sb_repl.get_text()
    vim.o.undolevels = vim.o.undolevels
    pcall(vim.api.nvim_buf_set_text, target_buf, m_it.lnum - 1, m_it.s, m_it.lnum - 1, m_it.e, { repl })
    compute_matches(true)
    render()
  end

  local function replace_all()
    if not is_editable_buf(target_buf) then return end
    local q = sb_find.get_text()
    if q == "" or #matches == 0 then return end
    local repl = sb_repl.get_text()
    vim.o.undolevels = vim.o.undolevels
    local count = 0
    for i = #matches, 1, -1 do
      local m_it = matches[i]
      local ok_r = pcall(vim.api.nvim_buf_set_text, target_buf, m_it.lnum - 1, m_it.s, m_it.lnum - 1, m_it.e, { repl })
      if ok_r then count = count + 1 end
    end
    compute_matches(false)
    render()
    vim.notify(string.format("Replaced %d occurrence(s)", count), vim.log.levels.INFO)
  end

  vim.keymap.set({ "n", "i", "s", "v" }, "<CR>", function()
    if active_field == "replace" then
      replace_current()
    else
      step_match(1)
    end
  end, { buffer = fbuf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "<Down>", function() step_match(1) end, { buffer = fbuf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "<F3>", function() step_match(1) end, { buffer = fbuf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "<S-CR>", function() step_match(-1) end, { buffer = fbuf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "<Up>", function() step_match(-1) end, { buffer = fbuf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "<S-F3>", function() step_match(-1) end, { buffer = fbuf, nowait = true })

  vim.keymap.set({ "n", "i", "s", "v" }, "<Tab>", function()
    if not replace_visible then
      replace_visible = true
      active_field = "replace"
    else
      active_field = (active_field == "find") and "replace" or "find"
    end
    render()
  end, { buffer = fbuf, nowait = true })

  vim.keymap.set({ "n", "i", "s", "v" }, "<M-c>", function()
    case_sensitive = not case_sensitive
    compute_matches(true)
    render()
  end, { buffer = fbuf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "<M-r>", function()
    use_regex = not use_regex
    compute_matches(true)
    render()
  end, { buffer = fbuf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "<M-a>", replace_all, { buffer = fbuf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "<C-M-CR>", replace_all, { buffer = fbuf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "<Esc>", close_find, { buffer = fbuf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "<C-c>", close_find, { buffer = fbuf, nowait = true })
  safe_autocmd("WinLeave", { buffer = fbuf, once = true, callback = close_find })

  compute_matches(true)
  render()
end

-- =============================================================================
-- 6. Unified Quick Open, Command Palette (>), Symbols (@) & Go to Line (:)
-- =============================================================================
local ignore_scan_dirs = {
  [".git"] = true, ["node_modules"] = true, [".venv"] = true, ["venv"] = true,
  ["__pycache__"] = true, [".cache"] = true, ["target"] = true, ["dist"] = true,
  ["build"] = true, [".next"] = true, [".cargo"] = true, [".rustup"] = true,
}

local _ws_scan_cache = { cwd = nil, at = 0, files = nil }
if core_utils.safe_autocmd then
  core_utils.safe_autocmd({ "DirChanged", "BufWritePost", "BufNewFile" }, {
    callback = function()
      _ws_scan_cache.at = 0
    end,
  })
end

local function scan_workspace_files(cwd)
  local now = (vim.uv or vim.loop).now()
  if _ws_scan_cache.cwd == cwd and _ws_scan_cache.files and (now - _ws_scan_cache.at) < 3500 then
    return _ws_scan_cache.files
  end
  local files = {}
  local seen = {}

  local cwd_norm = vim.fs.normalize(cwd):gsub("/+$", "")
  -- Prioritize currently open & MRU files
  if get_listed_editor_bufs then
    for _, b in ipairs(get_listed_editor_bufs()) do
      local p = vim.api.nvim_buf_get_name(b)
      if p ~= "" and not seen[p] and vim.fn.filereadable(p) == 1 then
        seen[p] = true
        local pn = vim.fs.normalize(p)
        local rel = (pn:sub(1, #cwd_norm + 1) == cwd_norm .. "/") and pn:sub(#cwd_norm + 2) or vim.fn.fnamemodify(p, ":~")
        table.insert(files, { path = p, rel = rel, open = true })
      end
    end
  end

  -- Fast pure-Lua BFS workspace scan (async rg is handled by scan_workspace_files_async)
  local queue = { { path = cwd, rel = "", depth = 0 } }
  local q_idx = 1
  local uv = vim.uv or vim.loop
  while q_idx <= #queue and #files < 1500 do
    local cur = queue[q_idx]
    q_idx = q_idx + 1
    local ok_s, handle = pcall(uv.fs_scandir, cur.path)
    if ok_s and handle then
      while #files < 1500 do
        local name, t = uv.fs_scandir_next(handle)
        if not name then break end
        if not ignore_scan_dirs[name] and name:sub(1, 1) ~= "." then
          local full = cur.path .. "/" .. name
          local rel = cur.rel == "" and name or (cur.rel .. "/" .. name)
          if t == "directory" or (t == "link" and vim.fn.isdirectory(full) == 1) then
            if cur.depth < 6 then
              table.insert(queue, { path = full, rel = rel, depth = cur.depth + 1 })
            end
          elseif t == "file" or (t == "link" and vim.fn.filereadable(full) == 1) then
            if not seen[full] then
              seen[full] = true
              table.insert(files, { path = full, rel = rel })
            end
          end
        end
      end
    end
  end
  return files
end

-- Non-blocking rg scan: cb fires immediately with open/MRU files, then
-- again with the full workspace list when ripgrep finishes.
local function scan_workspace_files_async(cwd, cb)
  local files = {}
  local seen = {}
  local cwd_norm = vim.fs.normalize(cwd):gsub("/+$", "")
  if get_listed_editor_bufs then
    for _, b in ipairs(get_listed_editor_bufs()) do
      local path = vim.api.nvim_buf_get_name(b)
      if path ~= "" and not seen[path] and vim.fn.filereadable(path) == 1 then
        seen[path] = true
        local pn = vim.fs.normalize(path)
        local rel = (pn:sub(1, #cwd_norm + 1) == cwd_norm .. "/") and pn:sub(#cwd_norm + 2) or vim.fn.fnamemodify(path, ":~")
        table.insert(files, { path = path, rel = rel, open = true })
      end
    end
  end
  cb(files)
  if vim.fn.executable("rg") ~= 1 then
    cb(scan_workspace_files(cwd))
    return
  end
  vim.system({
    "rg", "--files", "--hidden",
    "-g", "!.git", "-g", "!node_modules", "-g", "!.venv", "-g", "!__pycache__",
    "-g", "!target", "-g", "!dist", "-g", "!build", "-g", "!.cache",
    cwd,
  }, { text = true }, function(obj)
    local full = {}
    local fseen = {}
    for _, f in ipairs(files) do
      fseen[f.path] = true
      table.insert(full, f)
    end
    if obj.code == 0 and obj.stdout then
      for pth in obj.stdout:gmatch("[^\n]+") do
        if #full >= 2000 then break end
        if pth ~= "" and not fseen[pth] then
          fseen[pth] = true
          local pn = vim.fs.normalize(pth)
          local rel = (pn:sub(1, #cwd_norm + 1) == cwd_norm .. "/") and pn:sub(#cwd_norm + 2) or pn
          table.insert(full, { path = pth, rel = rel })
        end
      end
    end
    vim.schedule(function() cb(full) end)
  end)
end

local function build_command_list()
  local p = minimal_prefs.prefs or {}
  local flag = function(v) return v and "[ON]" or "[OFF]" end
  return {
    { name = "File: New File", hint = "Ctrl+N", run = function() if minimal_homescreen.homescreen_new_file then minimal_homescreen.homescreen_new_file() end end },
    { name = "File: Open File or Exact Path...", hint = "Ctrl+O", run = function() local cu=require("minimal_core_utils"); if cu.open_file_finder then cu.open_file_finder("", { title = " Open File or Exact Path " }) end end },
    { name = "File: Save File (Auto-Import & Format)", hint = "Ctrl+S", run = function() if get_keys().save_file then get_keys().save_file() end end },
    { name = "File: Save As...", hint = "", run = function() local cu = require("minimal_core_utils"); if cu.save_file_as then cu.save_file_as() end end },
    { name = "File: Close Tab", hint = "Ctrl+W", run = function() if minimal_chrome.close_buffer then minimal_chrome.close_buffer() end end },
    { name = "File: Open Workspace Folder", hint = "Ctrl+K Ctrl+O", run = function() if minimal_pickers.open_folder_picker then minimal_pickers.open_folder_picker() end end },
    { name = "File: Recent Files", hint = "Ctrl+E", run = function() if minimal_session.open_recent_files_picker then minimal_session.open_recent_files_picker() end end },
    { name = "Search: Find in File", hint = "Ctrl+F", run = function() M.open_find_replace(false) end },
    { name = "Search: Find and Replace in File", hint = ":FindReplace", run = function() M.open_find_replace(true) end },
    { name = "Search: Search in Project", hint = "Ctrl+Shift+F", run = function() if minimal_panels.open_project_search then minimal_panels.open_project_search() end end },
    { name = "Navigation: Go to Line", hint = "Ctrl+G", run = function() if minimal_pickers.goto_line then minimal_pickers.goto_line() end end },
    { name = "Navigation: Go to Symbol in File", hint = "Ctrl+Shift+O", run = function() M.open_palette("@") end },
    { name = "Navigation: Fast Open", hint = "Ctrl+Shift+N", run = function() local ok, f = pcall(require, "minimal_features"); if ok and f and f.open_fast_open then f.open_fast_open() end end },
    { name = "Navigation: File Outline", hint = "\\oo", run = function() local ok, f = pcall(require, "minimal_features"); if ok and f and f.open_outline then f.open_outline() end end },
    { name = "Editor: Run Current File", hint = "F9", run = function() local ok, f = pcall(require, "minimal_features"); if ok and f and f.run_current_file then f.run_current_file() end end },
    { name = "Editor: Run Tests", hint = "\\rt", run = function() local ok, f = pcall(require, "minimal_features"); if ok and f and f.run_tests then f.run_tests() end end },
    { name = "Editor: Quick Notes Pad", hint = "\\nn", run = function() local ok, f = pcall(require, "minimal_features"); if ok and f and f.toggle_notes then f.toggle_notes() end end },
    { name = "Editor: Calm Timer", hint = "\\ct", run = function() local ok, f = pcall(require, "minimal_features"); if ok and f and f.toggle_calm_timer then f.toggle_calm_timer() end end },
    { name = "Navigation: Go to Definition", hint = "F12", run = function() M.goto_definition() end },
    { name = "Editor: Run Nearest Test", hint = "\\tn", run = function() if get_keys().run_nearest_test then get_keys().run_nearest_test() end end },
    { name = "Editor: Run Nearest Test (inline)", hint = "\\tN", run = function() if get_keys().run_nearest_test_inline then get_keys().run_nearest_test_inline() end end },
    { name = "Editor: Keybindings Editor", hint = "\\kk", run = function() if get_keys().open_keybindings_editor then get_keys().open_keybindings_editor() end end },
    { name = "Snippet: New", hint = "\\sn", run = function() if get_keys().snippet_new then get_keys().snippet_new() end end },
    { name = "Snippet: Picker", hint = "\\sp", run = function() if get_keys().snippet_picker then get_keys().snippet_picker() end end },
    { name = "Snippet: Edit", hint = "\\se", run = function() if get_keys().snippet_edit then get_keys().snippet_edit() end end },
    { name = "Onboarding: Tooling Detection", hint = "\\on", run = function() if get_keys().minimal_onboard then get_keys().minimal_onboard() end end },
    { name = "Minimal: Update Config & Plugins", hint = ":MinimalUpdate", run = function() if minimal_core.run_minimal_update then minimal_core.run_minimal_update() end end },
    { name = "Minimal: Check Health", hint = ":MinimalCheck", run = function() if _G.run_minimal_check then _G.run_minimal_check() end end },
    { name = "Workspace: Add Folder", hint = "\\wa", run = function() if get_keys().workspace_add then get_keys().workspace_add() end end },
    { name = "Workspace: Switch Root", hint = "\\ws", run = function() if get_keys().workspace_switch then get_keys().workspace_switch() end end },
    { name = "Workspace: List Folders", hint = "\\wl", run = function() if get_keys().workspace_list then get_keys().workspace_list() end end },
    { name = "Alt Shortcuts (sacrificed keys + fallbacks)", hint = ":AltShortcuts", run = function() if get_keys().list_alt_shortcuts then get_keys().list_alt_shortcuts() end end },
    { name = "Settings: Open Settings JSON", hint = ":OpenSettingsJson", run = function() if minimal_prefs.open_settings_json then minimal_prefs.open_settings_json() end end },
    { name = "Debug: Status", hint = "", run = function() vim.cmd("DapStatus") end },
    { name = "Debug: Toggle UI", hint = "\\du", run = function() if not _G.dap_available and minimal_chrome.ensure_dap then pcall(minimal_chrome.ensure_dap) end; if _G.dapui then _G.dapui.toggle() end end },
    { name = "Git: Preview Hunk", hint = "gp", run = function() if get_keys().git_preview_hunk then get_keys().git_preview_hunk() end end },
    { name = "Git: Stage Hunk", hint = "gs", run = function() if get_keys().git_stage_hunk then get_keys().git_stage_hunk() end end },
    { name = "Git: Reset Hunk", hint = "gr", run = function() if get_keys().git_reset_hunk then get_keys().git_reset_hunk() end end },
    { name = "Git: Diff This", hint = "", run = function() if get_keys().git_diff_this then get_keys().git_diff_this() end end },
    { name = "Git: Side-by-side Diff", hint = "\\gD", run = function() if get_keys().git_diff_split then get_keys().git_diff_split() end end },
    { name = "Ship Check", hint = "\\sc", run = function() if minimal_panels.open_ship_check then minimal_panels.open_ship_check() end end },
    { name = "Git: Blame Line", hint = "", run = function() if get_keys().git_blame_line then get_keys().git_blame_line() end end },
    { name = "Git: Next Hunk", hint = "]h", run = function() if get_keys().git_next_hunk then get_keys().git_next_hunk() end end },
    { name = "Git: Prev Hunk", hint = "[h", run = function() if get_keys().git_prev_hunk then get_keys().git_prev_hunk() end end },
    { name = "Editor: Toggle Vim Mode", hint = "Alt+;", run = function() if minimal_ui_state.toggle_vim_mode then minimal_ui_state.toggle_vim_mode() end end },
    { name = "Navigation: Find All References", hint = "Shift+F12", run = function() M.find_references() end },
    { name = "Navigation: Jump Back", hint = "Alt+-", run = function() M.jump_back() end },
    { name = "Code: Format Document", hint = "Shift+Alt+F", run = function() if minimal_lsp.format_buffer then minimal_lsp.format_buffer() end end },
    { name = "Code: Quick Fix & Auto-Import", hint = "Ctrl+.", run = function() if minimal_pickers.open_quick_fix_spell then minimal_pickers.open_quick_fix_spell() end end },
    { name = "Code: LSP Code Actions", hint = "Alt+Enter", run = function() if minimal_lsp.show_code_actions then minimal_lsp.show_code_actions() end end },
    { name = "Code: Rename Symbol", hint = "F2", run = function() if minimal_lsp.rename_symbol then minimal_lsp.rename_symbol() end end },
    { name = "Code: Hover Documentation", hint = "Alt+H", run = function() if minimal_lsp.show_hover_doc then minimal_lsp.show_hover_doc() end end },
    { name = "Edit: Transform to Uppercase", hint = "F7", run = function() M.convert_case(true) end },
    { name = "Edit: Transform to Lowercase", hint = "F8", run = function() M.convert_case(false) end },
    { name = "Edit: Sort Lines", hint = "", run = function() M.sort_lines() end },
    { name = "Edit: Trim Trailing Whitespace", hint = "", run = function() M.trim_trailing_whitespace() end },
    { name = "Edit: Select All Occurrences", hint = "Ctrl+Shift+L", run = function() if get_keys().multicursor_select_all then get_keys().multicursor_select_all() end end },
    { name = "View: Problems Panel", hint = "Ctrl+Shift+M", run = function() if minimal_panels.open_problems then minimal_panels.open_problems() end end },
    { name = "View: Split Right", hint = "\\vs", run = function() pcall(vim.cmd, "SplitRight") end },
    { name = "View: Split Below", hint = "\\hs", run = function() pcall(vim.cmd, "SplitBelow") end },
    { name = "View: Close Split", hint = "\\vc", run = function() pcall(vim.cmd, "CloseSplit") end },
    { name = "View: Only This Split", hint = "\\vo", run = function() pcall(vim.cmd, "WindowOnly") end },
    { name = "View: Equalize Splits", hint = "\\ve", run = function() pcall(vim.cmd, "WindowEqualize") end },
    { name = "View: Next Problem", hint = "]d", run = function() local k = require("minimal_keys"); if k.next_diagnostic then k.next_diagnostic() end end },
    { name = "View: Previous Problem", hint = "[d", run = function() local k = require("minimal_keys"); if k.prev_diagnostic then k.prev_diagnostic() end end },
    { name = "View: Todo Panel", hint = "Ctrl+Shift+T", run = function() if minimal_panels.open_todo_panel then minimal_panels.open_todo_panel() end end },
    { name = "Git: Open Git Changes Panel", hint = "Ctrl+Shift+G", run = function() if minimal_panels.open_git_panel then minimal_panels.open_git_panel() end end },
    { name = "Edit: Redo", hint = "Ctrl+Shift+Z", run = function() pcall(vim.cmd, "silent! redo") end },
    { name = "View: Toggle Sidebar Explorer", hint = "Ctrl+B", run = function() local k = require("minimal_keys"); if k.toggle_tree then k.toggle_tree() end end },
    { name = "View: Toggle Terminal Drawer", hint = "Ctrl+`", run = function() if minimal_terminal.toggle_terminal then minimal_terminal.toggle_terminal() end end },
    { name = "View: New Terminal Tab", hint = "Alt+N T", run = function() if minimal_terminal.new_terminal then minimal_terminal.new_terminal() end end },
    { name = "View: Toggle Zen Mode", hint = "F11", run = function() if minimal_chrome.toggle_zen_mode then minimal_chrome.toggle_zen_mode() end end },
    { name = "View: Markdown Live Preview", hint = "Ctrl+K Ctrl+V", run = function() if minimal_markdown.toggle_markdown_preview then minimal_markdown.toggle_markdown_preview() end end },
    { name = "View: Color Theme Picker", hint = "Ctrl+K Ctrl+T", run = function() if minimal_themes.open_theme_picker then minimal_themes.open_theme_picker() end end },
    { name = "View: Font & Display Settings", hint = "Ctrl+K Ctrl+F", run = function() if minimal_themes.open_font_picker then minimal_themes.open_font_picker() end end },
    { name = "Help: Keyboard Shortcuts Reference", hint = "Ctrl+P", run = function() if minimal_pickers.open_keybindings_panel then minimal_pickers.open_keybindings_panel() end end },
    { name = "Help: Language & LSP Status", hint = "", run = function() pcall(vim.cmd, "MinimalLangStatus") end },
    { name = "Help: Developer Stack Status", hint = "", run = function() pcall(vim.cmd, "MinimalDevStack") end },
    { name = "Settings: Open Settings Menu", hint = "Ctrl+,", run = function() if minimal_settings.open then minimal_settings.open() end end },
    { name = "Settings: Reset All Settings to Defaults", hint = "", run = function() if minimal_settings.reset_all then minimal_settings.reset_all() end end },
    { name = "Settings: Toggle Spell Check (This File)", hint = "", run = function() M.toggle_spell_check() end },
    { name = "Settings: Toggle Spell Check " .. flag(p.spellCheck), hint = "", run = function() M.toggle_pref("spellCheck", "Spell Check") end },
    { name = "Settings: Toggle Relative Line Numbers " .. flag(p.relativenumber), hint = "", run = function() M.toggle_relative_numbers() end },
    { name = "Settings: Toggle Breadcrumbs Bar " .. flag(p.breadcrumbs), hint = "", run = function() M.toggle_breadcrumbs() end },
    { name = "Settings: Toggle Sticky Scope Header " .. flag(p.stickyScope), hint = "", run = function() M.toggle_pref("stickyScope", "Sticky Scope Header") end },
    { name = "Settings: Toggle Indent Guides " .. flag((p.indentGuides or "off") ~= "off"), hint = "", run = function() M.toggle_indent_guides() end },
    { name = "Settings: Toggle Inline Diagnostics " .. flag(p.inline_diagnostics ~= false), hint = "", run = function() M.toggle_inline_diagnostics() end },
    { name = "Settings: Cycle Inline Diagnostic Style (" .. (({
      inline = "Inline (End of Line)",
      current_line = "Arrows (Current Line)",
      virtual_lines = "Arrows & Multiline",
    })[p.inlineDiagnosticStyle or "inline"] or "Inline (End of Line)") .. ")", hint = "", run = function() M.cycle_inline_diagnostic_style() end },
    { name = "Settings: Toggle Word Wrap " .. flag(p.wrap ~= false), hint = "", run = function() M.toggle_word_wrap() end },
    { name = "Settings: Toggle Auto-Save " .. flag(minimal_prefs.prefs.autoSave ~= "off"), hint = "", run = function() pcall(vim.cmd, "AutoSaveToggle") end },
    { name = "Settings: Toggle Reload Transition " .. flag(p.reloadAnimation ~= false), hint = "", run = function() M.toggle_pref("reloadAnimation", "Reload Transition") end },
    { name = "Settings: Toggle Panel & Sidebar Accent Glow " .. flag(p.panelTrailVfx ~= false), hint = "", run = function() M.toggle_pref("panelTrailVfx", "Panel & Sidebar Accent Glow") end },
    { name = "App: Reload App", hint = "Ctrl+Shift+R", run = function() if _G._minimal_reload_app then pcall(_G._minimal_reload_app) end end },
    { name = "App: Minimal Homescreen", hint = "Ctrl+Alt+H", run = function() if minimal_homescreen.open_homescreen then minimal_homescreen.open_homescreen() end end },
    { name = "App: Quit Minimal", hint = "Ctrl+Q", run = function() if get_keys().quit_minimal then get_keys().quit_minimal() end end },
  }
end

local function resolve_exact_path_matches(raw, ok_icons, devicons)
  local results = {}
  local q = vim.trim(raw or "")
  if q == "" then return results end
  local is_path_like = q:match("^/")
    or q:match("^~")
    or q:match("^[A-Za-z]:")
    or q:match("^%.")
    or q:match('^["\']')
    or q:match("^file://")
    or q:match("^\\\\")
    or q:find("/", 1, true) ~= nil
    or q:find("\\", 1, true) ~= nil
  if not is_path_like then return results end

  local resolved = core_utils.resolve_input_path and core_utils.resolve_input_path(q) or vim.fn.fnamemodify(q, ":p")
  if not resolved or resolved == "" then return results end

  local function icon_for_name(fname)
    if ok_icons and devicons then
      local ic = devicons.get_icon(fname, vim.fn.fnamemodify(fname, ":e"), { default = true })
      if ic then return ic end
    end
    return ""
  end

  local seen = {}
  if vim.fn.filereadable(resolved) == 1 then
    seen[resolved] = true
    local fname = vim.fn.fnamemodify(resolved, ":t")
    table.insert(results, {
      mode = "file",
      path = resolved,
      display = " " .. icon_for_name(fname) .. "  Open file: " .. resolved,
    })
    return results
  end

  local ends_sep = (q:sub(-1) == "/" or q:sub(-1) == "\\")
  if vim.fn.isdirectory(resolved) == 1 then
    seen[resolved] = true
    table.insert(results, {
      mode = "dir",
      path = resolved,
      display = " 󰉋  Open folder workspace: " .. resolved,
    })
  end

  -- Complete entries inside typed directory (or sibling prefix when typing /dir/part)
  local scan_dir, tail_low
  if vim.fn.isdirectory(resolved) == 1 and (ends_sep or resolved == "/" or resolved:match("^[A-Za-z]:/?$")) then
    scan_dir = resolved
    tail_low = ""
  else
    local parent = vim.fn.fnamemodify(resolved, ":h")
    if parent and parent ~= "" and vim.fn.isdirectory(parent) == 1 then
      scan_dir = parent
      tail_low = vim.fn.fnamemodify(resolved, ":t"):lower()
    end
  end

  if scan_dir then
    local uv = vim.uv or vim.loop
    local ok_s, handle = pcall(uv.fs_scandir, scan_dir)
    if ok_s and handle then
      local entries = {}
      while true do
        local name, t = uv.fs_scandir_next(handle)
        if not name then break end
        if tail_low == "" or name:lower():find(tail_low, 1, true) then
          local full = (scan_dir == "/" and "/" or (scan_dir:gsub("[/\\]+$", "") .. "/")) .. name
          local is_d = (t == "directory") or (t == "link" and vim.fn.isdirectory(full) == 1)
          table.insert(entries, { name = name, path = full, is_dir = is_d })
        end
      end
      table.sort(entries, function(a, b)
        if a.is_dir ~= b.is_dir then return a.is_dir end
        return a.name:lower() < b.name:lower()
      end)
      for i, e in ipairs(entries) do
        if i > 40 then break end
        if not seen[e.path] then
          seen[e.path] = true
          if e.is_dir then
            table.insert(results, { mode = "dir", path = e.path, display = " 󰉋  " .. e.path .. "/" })
          else
            table.insert(results, { mode = "file", path = e.path, display = " " .. icon_for_name(e.name) .. "  " .. e.path })
          end
        end
      end
    end
  end

  -- Allow creating a new file at any non-existent exact path
  if not ends_sep and vim.fn.isdirectory(resolved) ~= 1 and vim.fn.filereadable(resolved) ~= 1 then
    local base = vim.fn.fnamemodify(resolved, ":t")
    if base ~= "" and base ~= "." and base ~= ".." then
      table.insert(results, {
        mode = "create_file",
        path = resolved,
        display = " 󰈔  Create & open file: " .. resolved,
      })
    end
  end

  return results
end

function M.open_palette(initial_text, opts)
  local ed = preferred_editor_win() or vim.api.nvim_get_current_win()
  local ed_buf = (ed and vim.api.nvim_win_is_valid(ed)) and vim.api.nvim_win_get_buf(ed) or vim.api.nvim_get_current_buf()
  local cwd = (safe_getcwd and safe_getcwd()) or vim.fn.getcwd()
  local prefix = initial_text or ""
  local custom_title = opts and opts.title or nil

  local cached_files = nil
  local cached_cmds = nil
  local cached_syms = nil

  local buf = vim.api.nvim_create_buf(false, true)
  vim.b[buf].is_picker = true
  vim.bo[buf].buftype = "nofile"
  vim.bo[buf].bufhidden = "wipe"

  local ui = vim.api.nvim_list_uis()[1] or { width = 120, height = 40 }
  local width = math.min(68, math.max(44, ui.width - 6))
  local height = math.min(16, math.max(7, ui.height - 6))
  local row = math.max(1, math.floor((ui.height - height) / 4))
  local col = math.max(1, math.floor((ui.width - width) / 2))

  local raw_title = custom_title or (prefix == ">" and " Command Palette " or prefix == "@" and " Go to Symbol " or prefix == ":" and " Go to Line " or " Quick Open ")
  local g_title = raw_title
  local win = vim.api.nvim_open_win(buf, true, {
    relative = "editor",
    row = row,
    col = col,
    width = width,
    height = height,
    style = "minimal",
    border = "none",
    zindex = 55,
  })
  vim.cmd("stopinsert")
  vim.wo[win].cursorline = false
  vim.wo[win].wrap = false
  vim.wo[win].winhighlight = "Normal:MinimalFloatSurface,NormalFloat:MinimalFloatSurface"
  if minimal_chrome.style_minimal_float_win then minimal_chrome.style_minimal_float_win(win) else pcall(function() vim.wo[win].winblend = 6 end) end

  local function close_palette()
    minimal_ui_state.clear_active_menu(close_palette)
    if win and vim.api.nvim_win_is_valid(win) then
      pcall(vim.api.nvim_win_close, win, true)
    end
    restore_editor_focus(ed)
  end
  minimal_ui_state.register_active_menu(close_palette, win)

  local items = {}
  local selected_idx = 1
  local max_list_h = math.max(1, height - 4)
  local ok_icons, devicons = pcall(require, "nvim-web-devicons")
  local sb
  local render -- forward-declared: filter_items' async callbacks call render()

  local _cmd_mru = M._cmd_mru or {}
  M._cmd_mru = _cmd_mru
  local function score_query(target_str, query)
    if query == "" then return 0 end
    local ok_f, feat = pcall(require, "minimal_features")
    if ok_f and feat and feat.fuzzy_score then
      return feat.fuzzy_score(target_str, query)
    end
    local pos = target_str:lower():find(query:lower(), 1, true)
    return pos and (1000 - pos) or nil
  end

  local function filter_items()
    local raw = sb.get_text()
    local mode = "file"
    local q = raw
    if raw:sub(1, 1) == ">" then
      mode = "cmd"
      q = vim.trim(raw:sub(2))
    elseif raw:sub(1, 1) == "@" then
      mode = "sym"
      q = vim.trim(raw:sub(2))
    elseif raw:sub(1, 1) == ":" then
      mode = "line"
      q = vim.trim(raw:sub(2))
    elseif raw:sub(1, 1) == "~" then
      mode = "browse"
      q = vim.trim(raw:sub(2))
    else
      q = vim.trim(raw)
    end

    items = {}
    local ql = q:lower()

    if mode == "line" then
      local num = tonumber(q)
      if num then
        table.insert(items, { mode = "line", lnum = num, display = " 󰍉 Jump to line " .. num })
      else
        table.insert(items, { mode = "line", lnum = nil, display = "   Type a line number (e.g. :42)" })
      end
    elseif mode == "cmd" then
      cached_cmds = cached_cmds or build_command_list()
      local scored = {}
      for idx_c, c in ipairs(cached_cmds) do
        local sc = (ql == "") and 0 or (score_query(c.name, q) or (c.hint and c.hint ~= "" and score_query(c.hint, q)))
        if sc then
          local mru = (_cmd_mru[c.name] or 0) * 10
          local hint_str = (c.hint and c.hint ~= "") and ("  [" .. c.hint .. "]") or ""
          scored[#scored + 1] = {
            mode = "cmd",
            cmd_name = c.name,
            run = c.run,
            display = " ❯ " .. c.name .. hint_str,
            _score = sc + mru,
            _ord = idx_c,
          }
        end
      end
      table.sort(scored, function(a, b)
        if a._score ~= b._score then return a._score > b._score end
        return a._ord < b._ord
      end)
      items = scored
    elseif mode == "sym" then
      if not cached_syms then
      cached_syms = collect_symbols_fallback(ed_buf)
      collect_document_symbols_async(ed_buf, function(syms)
        cached_syms = syms
        if vim.api.nvim_buf_is_valid(buf) then
          filter_items()
          render()
        end
      end)
    end
      local scored = {}
      for idx_s, s in ipairs(cached_syms) do
        local sc = (ql == "") and 0 or (score_query(s.name, q) or score_query(s.kind or "", q))
        if sc then
          scored[#scored + 1] = {
            mode = "sym",
            lnum = s.lnum,
            col0 = s.col0,
            display = string.format(" %s  (%s · Ln %d)", s.name, s.kind, s.lnum),
            _score = sc,
            _ord = idx_s,
          }
        end
      end
      if ql ~= "" then
        table.sort(scored, function(a, b)
          if a._score ~= b._score then return a._score > b._score end
          return a._ord < b._ord
        end)
      end
      items = scored
    elseif mode == "browse" then
      local browse_dir = (q ~= "" and q ~= ".") and q or cwd
      browse_dir = vim.fs.normalize(browse_dir)
      local uv = vim.uv or vim.loop
      local ok_s, handle = pcall(uv.fs_scandir, browse_dir)
      if ok_s and handle then
        local dirs = {}
        local files = {}
        while true do
          local name, t = uv.fs_scandir_next(handle)
          if not name then break end
          if name:sub(1, 1) ~= "." then
            local full = browse_dir .. "/" .. name
            if t == "directory" or (t == "link" and vim.fn.isdirectory(full) == 1) then
              table.insert(dirs, { name = name, path = full, is_dir = true })
            elseif t == "file" or (t == "link" and vim.fn.filereadable(full) == 1) then
              table.insert(files, { name = name, path = full, is_dir = false })
            end
          end
        end
        table.sort(dirs, function(a, b) return a.name:lower() < b.name:lower() end)
        table.sort(files, function(a, b) return a.name:lower() < b.name:lower() end)
        if browse_dir ~= "/" then
          table.insert(items, 1, { mode = "browse", path = vim.fn.fnamemodify(browse_dir, ":h"), display = " 󰉋  .. (parent)", is_dir = true })
        end
        for _, d in ipairs(dirs) do
          table.insert(items, { mode = "browse", path = d.path, display = " 󰉋  " .. d.name, is_dir = true })
        end
        for _, f in ipairs(files) do
          local fname = f.name
          local ext = vim.fn.fnamemodify(fname, ":e")
          local icon = ""
          if ok_icons then
            local ic = devicons.get_icon(fname, ext, { default = true })
            if ic then icon = ic end
          end
          table.insert(items, { mode = "browse", path = f.path, display = " " .. icon .. "  " .. f.name, is_dir = false })
        end
      else
        table.insert(items, { mode = "browse", path = nil, display = "   Cannot read directory: " .. browse_dir })
      end
    else
      if q ~= "" then
        for _, p_item in ipairs(resolve_exact_path_matches(raw, ok_icons, devicons)) do
          table.insert(items, p_item)
        end
      end
      if not cached_files then
      local _prefetched = {}
      scan_workspace_files_async(cwd, function(files)
        cached_files = files
        _prefetched = files
        if vim.api.nvim_buf_is_valid(buf) then
          filter_items()
          render()
        end
      end)
      cached_files = _prefetched
    end
      local ok_s, sess = pcall(require, "minimal_session")
      local mru_rank = {}
      if ok_s and sess and type(sess.recent_files_mru) == "table" then
        for ri, rp in ipairs(sess.recent_files_mru) do
          mru_rank[rp] = math.max(1, 35 - ri)
        end
      end
      local scored_files = {}
      for idx_f, f in ipairs(cached_files or {}) do
        local fname = vim.fn.fnamemodify(f.path, ":t")
        local sc = (ql == "") and 0 or (score_query(fname, q) or score_query(f.rel, q))
        if sc then
          local mru_bonus = (f.open and 80 or 0) + (mru_rank[f.path] or 0)
          scored_files[#scored_files + 1] = {
            f = f,
            fname = fname,
            score = sc + mru_bonus,
            ord = idx_f,
          }
        end
      end
      table.sort(scored_files, function(a, b)
        if a.score ~= b.score then return a.score > b.score end
        return a.ord < b.ord
      end)
      for _, entry in ipairs(scored_files) do
        local f = entry.f
        local fname = entry.fname
        local ext = vim.fn.fnamemodify(fname, ":e")
        local icon = ""
        if ok_icons then
          local ic = devicons.get_icon(fname, ext, { default = true })
          if ic then icon = ic end
        end
        local tag = f.open and "  ●" or ((mru_rank[f.path] and mru_rank[f.path] > 0) and "  ↻" or "")
        table.insert(items, { mode = "file", path = f.path, display = " " .. icon .. "  " .. f.rel .. tag })
        if #items >= 200 then break end
      end
    end
    selected_idx = 1
  end

  local row_map = {}
  function render()
    if not vim.api.nvim_buf_is_valid(buf) then return end
    local count_s = tostring(#items)
    local search_prompt = "  / "
    local search_line = sb.get_display_line(search_prompt, "Files, >Commands, @Symbols, :Line")
    local max_s = math.max(16, width - 4 - #count_s)
    if vim.fn.strdisplaywidth(search_line) > max_s then
      search_line = vim.fn.strcharpart(search_line, 0, max_s - 1) .. "…"
    end
    local h_gap = math.max(2, width - 2 - vim.fn.strdisplaywidth(search_line) - #count_s)
    local header_line = search_line .. string.rep(" ", h_gap) .. count_s .. "  "
    local rule_line = "  " .. string.rep("─", math.max(10, width - 4))
    local lines = { "", header_line, rule_line }
    row_map = {}
    if #items == 0 then
      table.insert(lines, "    No matches")
    else
      local start_i = math.max(1, selected_idx - max_list_h + 1)
      local end_i = math.min(#items, start_i + max_list_h - 1)
      for i = start_i, end_i do
        local pfx = "    "
        local raw_d = vim.trim(items[i].display or "")
        -- Strip redundant leading icon glyphs so every row aligns on one clean vertical edge
        raw_d = raw_d:gsub("^❯%s+", ""):gsub("^󰍉%s+", ""):gsub("^[^%w~%./\\%[]+%s+", "")
        local text = pfx .. raw_d
        if vim.fn.strdisplaywidth(text) > width - 3 then
          text = vim.fn.strcharpart(text, 0, width - 4) .. "…"
        end
        local pad_r = math.max(0, width - 1 - vim.fn.strdisplaywidth(text))
        table.insert(lines, text .. string.rep(" ", pad_r))
        row_map[#lines] = i
      end
    end
    table.insert(lines, "")

    vim.bo[buf].modifiable = true
    vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
    vim.bo[buf].modifiable = false

    local ns = vim.api.nvim_create_namespace("MinimalPalette")
    vim.api.nvim_buf_clear_namespace(buf, ns, 0, -1)
    pcall(vim.api.nvim_buf_add_highlight, buf, ns, "FolderPickerSearch", 1, 0, #search_prompt)
    if sb.text == "" then
      pcall(vim.api.nvim_buf_add_highlight, buf, ns, "Comment", 1, #search_prompt, #search_line)
    end
    pcall(vim.api.nvim_buf_add_highlight, buf, ns, "MinimalMenuSection", 1, #header_line - #count_s - 2, #header_line)
    pcall(vim.api.nvim_buf_add_highlight, buf, ns, "MinimalMenuRule", 2, 0, #rule_line)
    if #items > 0 then
      local start_i = math.max(1, selected_idx - max_list_h + 1)
      local active_row = selected_idx - start_i + 3
      if active_row < #lines then
        pcall(vim.api.nvim_buf_add_highlight, buf, ns, "MinimalMenuSelBg", active_row, 1, -1)
        pcall(vim.api.nvim_buf_add_highlight, buf, ns, "MinimalMenuSelLabel", active_row, 4, -1)
      end
    end
  end

  sb = minimal_pickers.make_searchbar(prefix, function(_, cursor_only)
    if not cursor_only then filter_items() end
    render()
  end)
  minimal_pickers.bind_searchbar_keys(buf, sb)

  local function accept()
    local target = items[selected_idx]
    if not target then return end
    if target.mode == "file" and target.path then
      close_palette()
      open_file_in_editor(target.path, nil, nil, ed)
    elseif target.mode == "create_file" and target.path then
      close_palette()
      local pdir = vim.fn.fnamemodify(target.path, ":h")
      if pdir and pdir ~= "" and vim.fn.isdirectory(pdir) == 0 then
        pcall(vim.fn.mkdir, pdir, "p")
      end
      open_file_in_editor(target.path, nil, nil, ed)
    elseif target.mode == "dir" and target.path then
      close_palette()
      if minimal_pickers.open_workspace_folder then
        vim.schedule(function() minimal_pickers.open_workspace_folder(target.path) end)
      end
    elseif target.mode == "cmd" and target.run then
      if target.cmd_name then
        M._cmd_seq = (M._cmd_seq or 0) + 1
        _cmd_mru[target.cmd_name] = M._cmd_seq
      end
      close_palette()
      vim.schedule(function() pcall(target.run) end)
    elseif target.mode == "sym" and target.lnum then
      close_palette()
      if ed and vim.api.nvim_win_is_valid(ed) then
        vim.api.nvim_set_current_win(ed)
        pcall(vim.api.nvim_win_set_cursor, ed, { target.lnum, target.col0 or 0 })
        pcall(vim.cmd, "normal! zz")
      end
      restore_editor_focus(ed)
    elseif target.mode == "line" and target.lnum then
      close_palette()
      if ed and vim.api.nvim_win_is_valid(ed) then
        vim.api.nvim_set_current_win(ed)
        local total = vim.api.nvim_buf_line_count(ed_buf)
        local r = math.max(1, math.min(total, target.lnum))
        pcall(vim.api.nvim_win_set_cursor, ed, { r, 0 })
        pcall(vim.cmd, "normal! zz")
      end
      restore_editor_focus(ed)
    elseif target.mode == "browse" and target.path then
      if target.is_dir then
        -- Navigate into directory
        sb.set_text("~" .. target.path)
        filter_items()
        render()
      else
        -- Open file
        close_palette()
        open_file_in_editor(target.path, nil, nil, ed)
      end
    end
  end

  local function move(delta)
    if #items == 0 then return end
    selected_idx = ((selected_idx - 1 + delta) % #items) + 1
    render()
  end

  filter_items()
  render()

  vim.keymap.set({ "n", "i", "s", "v" }, "<Down>", function() move(1) end, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "<C-n>", function() move(1) end, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "<Tab>", function() move(1) end, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "<Up>", function() move(-1) end, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "<C-p>", function() move(-1) end, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "<S-Tab>", function() move(-1) end, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "<ScrollWheelDown>", function() move(1) end, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "<ScrollWheelUp>", function() move(-1) end, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "<ScrollWheelLeft>", "<nop>", { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "<ScrollWheelRight>", "<nop>", { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "<LeftMouse>", function()
    local ok_m, mp = pcall(vim.fn.getmousepos)
    if ok_m and mp and mp.winid == win then
      if row_map[mp.line] then
        selected_idx = row_map[mp.line]
        accept()
      end
    else
      close_palette()
    end
  end, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "<C-e>", function()
    local snap = vim.deepcopy(entries)
    close_fn()
    local p_ok, panels_mod = pcall(require, "minimal_panels")
    if p_ok and panels_mod and panels_mod.open_multi_buffer then
      vim.schedule(function() panels_mod.open_multi_buffer("Multi-Buffer: " .. (title or "Locations"), snap) end)
    end
  end, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "<M-e>", function()
    local snap = vim.deepcopy(entries)
    close_fn()
    local p_ok, panels_mod = pcall(require, "minimal_panels")
    if p_ok and panels_mod and panels_mod.open_multi_buffer then
      vim.schedule(function() panels_mod.open_multi_buffer("Multi-Buffer: " .. (title or "Locations"), snap) end)
    end
  end, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "<CR>", accept, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "<Esc>", close_palette, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "<C-c>", close_palette, { buffer = buf, nowait = true })
  safe_autocmd("WinLeave", { buffer = buf, once = true, callback = close_palette })
end

-- =============================================================================
-- 7. Clean Floating Save-As Dialog (replaces raw Vim bottom cmdline prompt)
-- =============================================================================
function M.prompt_save_as(bufnr)
  bufnr = (bufnr and bufnr ~= 0) and bufnr or vim.api.nvim_get_current_buf()
  if not vim.api.nvim_buf_is_valid(bufnr) then return end
  local ed = find_editor_win and find_editor_win() or vim.api.nvim_get_current_win()
  local cur_name = vim.api.nvim_buf_get_name(bufnr)
  local default_path = (cur_name ~= "" and cur_name) or (((safe_getcwd and safe_getcwd()) or vim.fn.getcwd()) .. "/")

  local buf = vim.api.nvim_create_buf(false, true)
  vim.b[buf].is_picker = true
  vim.bo[buf].buftype = "nofile"
  vim.bo[buf].bufhidden = "wipe"

  local ui = vim.api.nvim_list_uis()[1] or { width = 120, height = 40 }
  local width = math.min(72, math.max(44, ui.width - 8))
  local win = vim.api.nvim_open_win(buf, true, {
    relative = "editor",
    row = math.max(1, math.floor(ui.height / 3)),
    col = math.max(1, math.floor((ui.width - width) / 2)),
    width = width,
    height = 1,
    style = "minimal",
    border = "rounded",
    title = " Save File As ",
    title_pos = "center",
    zindex = 55,
  })
  vim.cmd("stopinsert")
  vim.wo[win].cursorline = false
  vim.wo[win].wrap = false
  vim.wo[win].winhighlight = "Normal:NormalFloat,FloatBorder:FloatBorder"

  local function close_fn()
    minimal_ui_state.clear_active_menu(close_fn)
    if minimal_ui_state.restore_picker_cursor then pcall(minimal_ui_state.restore_picker_cursor) end
    if win and vim.api.nvim_win_is_valid(win) then
      pcall(vim.api.nvim_win_close, win, true)
    end
    restore_editor_focus(ed)
  end
  minimal_ui_state.register_active_menu(close_fn, win)

  local sb
  local function render()
    if not vim.api.nvim_buf_is_valid(buf) then return end
    local line = sb.get_display_line("  Path: ", "(enter file path)")
    vim.bo[buf].modifiable = true
    vim.api.nvim_buf_set_lines(buf, 0, -1, false, { line })
    vim.bo[buf].modifiable = false
  end

  sb = minimal_pickers.make_searchbar(default_path, render)
  minimal_pickers.bind_searchbar_keys(buf, sb)
  render()

  vim.keymap.set({ "n", "i", "s", "v" }, "<CR>", function()
    local target = vim.trim(sb.get_text())
    close_fn()
    if target == "" or target:sub(-1) == "/" then
      vim.notify("Save cancelled", vim.log.levels.INFO)
      return
    end
    target = vim.fn.fnamemodify(target, ":p")
    local dir = vim.fn.fnamemodify(target, ":h")
    if dir and dir ~= "" and vim.fn.isdirectory(dir) == 0 then
      pcall(vim.fn.mkdir, dir, "p")
    end
    if vim.api.nvim_buf_is_valid(bufnr) then
      pcall(vim.api.nvim_buf_set_name, bufnr, target)
      vim.bo[bufnr].buflisted = true
      vim.api.nvim_buf_call(bufnr, function()
        pcall(vim.cmd, "filetype detect")
      end)
      if get_keys().save_file then
        get_keys().save_file({ bufnr = bufnr })
      end
    end
  end, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "<Esc>", close_fn, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "<C-c>", close_fn, { buffer = buf, nowait = true })
  safe_autocmd("WinLeave", { buffer = buf, once = true, callback = close_fn })
end

return M
