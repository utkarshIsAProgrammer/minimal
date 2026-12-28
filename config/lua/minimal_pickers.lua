-- =============================================================================
local set_buf_lines_diff = require("minimal_core_utils").set_buf_lines_diff

-- MINIMAL CODE EDITOR - SEARCHBAR, NAVIGATION, COLOR, FOLDER & KEYBIND PICKERS
-- =============================================================================
local M = {}
if _G._minimal_pickers_loaded then return M end
_G._minimal_pickers_loaded = true
local _minimal_pickers_loaded = true

local core_utils = require("minimal_core_utils")
local ui_state = require("minimal_ui_state")
local prefs = require("minimal_prefs")
local folding = require("minimal_folding")

local packadd_safe = core_utils.packadd_safe
local find_editor_win = core_utils.find_editor_win
local get_listed_editor_bufs = core_utils.get_listed_editor_bufs
local safe_autocmd = core_utils.safe_autocmd
local ensure_valid_cwd = core_utils.ensure_valid_cwd
local safe_getcwd = core_utils.safe_getcwd
local resolve_input_path = core_utils.resolve_input_path
local normalize_dir_path = core_utils.normalize_dir_path

-- Lazy requires to avoid circular dependency
local function get_panels() return require("minimal_panels") end
local function get_terminal() return require("minimal_terminal") end
local function get_lsp() return require("minimal_lsp") end
local function get_session() return require("minimal_session") end
local function get_homescreen() return require("minimal_homescreen") end
local function get_markdown() return require("minimal_markdown") end
local function get_keys() return require("minimal_keys") end
local function get_themes() return require("minimal_themes") end

-- Lazy require for minimal_chrome to avoid circular dependency
local function get_chrome()
  return require("minimal_chrome")
end

-- =============================================================================
-- INTERACTIVE SEARCHBAR ENGINE & CURSOR NAVIGATION
-- =============================================================================
-- on_change(text, cursor_only): cursor-only moves (Left/Right/Home/End/word
-- jumps) pass cursor_only=true so heavy callers can skip re-filtering and
-- only re-render the search line.
local function make_searchbar(initial_text, on_change)
  local sb = {
    text = initial_text or "",
    pos = #(initial_text or "") + 1,
  }

  function sb.get_text()
    return sb.text
  end

  function sb.set_text(t)
    sb.text = t or ""
    sb.pos = #sb.text + 1
    if on_change then on_change(sb.text) end
  end

  function sb.get_display_line(prompt, placeholder)
    prompt = prompt or "  Search: "
    placeholder = placeholder or "(type to filter...)"
    local cg = prefs.get_input_cursor_glyph and prefs.get_input_cursor_glyph() or "▏"
    if sb.text == "" then
      return prompt .. cg .. (placeholder ~= "" and (" " .. placeholder) or "")
    else
      local before = sb.text:sub(1, sb.pos - 1)
      local after = sb.text:sub(sb.pos)
      return prompt .. before .. cg .. after
    end
  end

  function sb.insert(ch)
    sb.text = sb.text:sub(1, sb.pos - 1) .. ch .. sb.text:sub(sb.pos)
    sb.pos = sb.pos + #ch
    if on_change then on_change(sb.text) end
  end

  function sb.backspace()
    if sb.pos > 1 then
      sb.text = sb.text:sub(1, sb.pos - 2) .. sb.text:sub(sb.pos)
      sb.pos = sb.pos - 1
      if on_change then on_change(sb.text) end
    end
  end

  function sb.delete_forward()
    if sb.pos <= #sb.text then
      sb.text = sb.text:sub(1, sb.pos - 1) .. sb.text:sub(sb.pos + 1)
      if on_change then on_change(sb.text) end
    end
  end

  function sb.move_left()
    if sb.pos > 1 then
      sb.pos = sb.pos - 1
      if on_change then on_change(sb.text, true) end
    end
  end

  function sb.move_right()
    if sb.pos <= #sb.text then
      sb.pos = sb.pos + 1
      if on_change then on_change(sb.text, true) end
    end
  end

  function sb.move_word_left()
    if sb.pos <= 1 then return end
    local p = sb.pos - 1
    while p > 1 and sb.text:sub(p, p):match("%s") do p = p - 1 end
    while p > 1 and not sb.text:sub(p - 1, p - 1):match("%s") do p = p - 1 end
    sb.pos = p
    if on_change then on_change(sb.text, true) end
  end

  function sb.move_word_right()
    local len = #sb.text
    if sb.pos > len then return end
    local p = sb.pos
    while p <= len and not sb.text:sub(p, p):match("%s") do p = p + 1 end
    while p <= len and sb.text:sub(p, p):match("%s") do p = p + 1 end
    sb.pos = p
    if on_change then on_change(sb.text, true) end
  end

  function sb.delete_word_backward()
    if sb.pos <= 1 then return end
    local p = sb.pos - 1
    while p > 1 and sb.text:sub(p, p):match("%s") do p = p - 1 end
    while p > 1 and not sb.text:sub(p - 1, p - 1):match("%s") do p = p - 1 end
    sb.text = sb.text:sub(1, p - 1) .. sb.text:sub(sb.pos)
    sb.pos = p
    if on_change then on_change(sb.text) end
  end

  function sb.delete_word_forward()
    local len = #sb.text
    if sb.pos > len then return end
    local p = sb.pos
    while p <= len and not sb.text:sub(p, p):match("%s") do p = p + 1 end
    while p <= len and sb.text:sub(p, p):match("%s") do p = p + 1 end
    sb.text = sb.text:sub(1, sb.pos - 1) .. sb.text:sub(p)
    if on_change then on_change(sb.text) end
  end

  function sb.home()
    if sb.pos ~= 1 then
      sb.pos = 1
      if on_change then on_change(sb.text, true) end
    end
  end

  function sb.end_pos()
    local target = #sb.text + 1
    if sb.pos ~= target then
      sb.pos = target
      if on_change then on_change(sb.text, true) end
    end
  end

  function sb.clear()
    sb.text = ""
    sb.pos = 1
    if on_change then on_change(sb.text) end
  end

  return sb
end

local function bind_searchbar_keys(buf, sb, is_active_fn)
  local function active()
    if is_active_fn then return is_active_fn() end
    return true
  end

  -- Printable characters (32 to 126)
  for c = 32, 126 do
    local ch = string.char(c)
    vim.keymap.set({ "n", "i", "s", "v" }, ch, function()
      if active() then
        sb.insert(ch)
      end
    end, { buffer = buf, nowait = true })
  end

  -- Arrow cursor navigation inside search query
  vim.keymap.set({ "n", "i", "s", "v" }, "<Left>", function() if active() then sb.move_left() end end, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "<Right>", function() if active() then sb.move_right() end end, { buffer = buf, nowait = true })

  -- Word jumping (Ctrl+Left / Ctrl+Right and Alt+Left / Alt+Right)
  vim.keymap.set({ "n", "i", "s", "v" }, "<C-Left>", function() if active() then sb.move_word_left() end end, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "<C-Right>", function() if active() then sb.move_word_right() end end, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "<M-Left>", function() if active() then sb.move_word_left() end end, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "<M-Right>", function() if active() then sb.move_word_right() end end, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "<M-b>", function() if active() then sb.move_word_left() end end, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "<M-f>", function() if active() then sb.move_word_right() end end, { buffer = buf, nowait = true })

  -- Home / End
  vim.keymap.set({ "n", "i", "s", "v" }, "<Home>", function() if active() then sb.home() end end, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "<End>", function() if active() then sb.end_pos() end end, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "<C-a>", function() if active() then sb.home() end end, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "<C-e>", function() if active() then sb.end_pos() end end, { buffer = buf, nowait = true })

  -- Backspace / Delete
  vim.keymap.set({ "n", "i", "s", "v" }, "<BS>", function() if active() then sb.backspace() end end, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "<C-h>", function() if active() then sb.backspace() end end, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "<Del>", function() if active() then sb.delete_forward() end end, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "<Delete>", function() if active() then sb.delete_forward() end end, { buffer = buf, nowait = true })

  -- Word deletions (Ctrl+Backspace / Alt+Backspace / Ctrl+W)
  vim.keymap.set({ "n", "i", "s", "v" }, "<C-BS>", function() if active() then sb.delete_word_backward() end end, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "<C-BackSpace>", function() if active() then sb.delete_word_backward() end end, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "<M-BS>", function() if active() then sb.delete_word_backward() end end, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "<M-BackSpace>", function() if active() then sb.delete_word_backward() end end, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "<C-w>", function() if active() then sb.delete_word_backward() end end, { buffer = buf, nowait = true })

  -- Word deletions forward (Ctrl+Delete / Alt+Delete)
  vim.keymap.set({ "n", "i", "s", "v" }, "<C-Del>", function() if active() then sb.delete_word_forward() end end, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "<C-Delete>", function() if active() then sb.delete_word_forward() end end, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "<M-Del>", function() if active() then sb.delete_word_forward() end end, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "<M-Delete>", function() if active() then sb.delete_word_forward() end end, { buffer = buf, nowait = true })

  -- Clear query
  vim.keymap.set({ "n", "i", "s", "v" }, "<C-u>", function() if active() then sb.clear() end end, { buffer = buf, nowait = true })

  -- Block editor mutations so undo / cut / duplicate / insert NEVER corrupt the menu
  local block_keys = { "<C-z>", "<C-y>", "<C-r>", "<C-d>", "<C-x>", "<C-s>", "<S-Del>", "<S-Delete>", "<Insert>" }
  for _, bk in ipairs(block_keys) do
    vim.keymap.set({ "n", "i", "s", "v" }, bk, "<nop>", { buffer = buf, nowait = true })
  end
end

M.make_searchbar = make_searchbar
M.bind_searchbar_keys = bind_searchbar_keys

M.minimal_confirm = function(opts, on_choice)
  return require("minimal_ui").confirm(opts, on_choice)
end
pcall(function()
  require("minimal_ui").install_vim_ui()
end)

-- =============================================================================
-- VIM RELATIVE LINE JUMP & GO TO LINE (Alt+K / Alt+J / Ctrl+G)
-- =============================================================================
M.relative_jump = function(direction)
  local ed = find_editor_win()
  if not ed or not vim.api.nvim_win_is_valid(ed) then return end
  vim.api.nvim_set_current_win(ed)

  local cur_pos = vim.api.nvim_win_get_cursor(ed)
  local cur_row = cur_pos[1]
  local cur_col = cur_pos[2]
  local total_rows = vim.api.nvim_buf_line_count(0)

  local is_up = (direction == "up")
  local title = is_up and " Jump Up " or " Jump Down "

  local buf = vim.api.nvim_create_buf(false, true)
  vim.b[buf].is_picker = true
  vim.bo[buf].buftype = "nofile"
  vim.bo[buf].bufhidden = "wipe"

  local ui = vim.api.nvim_list_uis()[1] or { width = 120, height = 40 }
  local width = 36
  local height = 1
  local row = math.max(1, math.floor(ui.height / 3))
  local col = math.max(1, math.floor((ui.width - width) / 2))

  local win = vim.api.nvim_open_win(buf, true, {
    relative = "editor",
    row = row,
    col = col,
    width = width,
    height = height,
    style = "minimal",
    border = "rounded",
    title = title,
    title_pos = "center",
  })

  vim.cmd("stopinsert")
  vim.wo[win].cursorline = false
  vim.wo[win].winhighlight = "Normal:NormalFloat,FloatBorder:FloatBorder"

  local sb
  local function render()
    local display = sb and sb.get_display_line("  Lines: ", "(enter count...)") or "  Lines: ▏ (enter count...)"
    vim.bo[buf].modifiable = true
    set_buf_lines_diff(buf, { display })
    vim.bo[buf].modifiable = false
  end

  sb = make_searchbar("", render)

  local function close_popup()
    pcall(vim.api.nvim_win_close, win, true)
    if vim.api.nvim_win_is_valid(ed) then
      vim.api.nvim_set_current_win(ed)
    end
    pcall(vim.cmd, "startinsert")
    ui_state.clear_active_menu(close_popup)
  end

  ui_state.register_active_menu(close_popup, win)

  local function confirm_jump()
    local count = tonumber(sb.get_text()) or 1
    close_popup()
    if count and count > 0 then
      local target_row
      if is_up then
        target_row = math.max(1, cur_row - count)
      else
        target_row = math.min(total_rows, cur_row + count)
      end
      local line = (vim.api.nvim_buf_get_lines(0, target_row - 1, target_row, false) or {})[1] or ""
      local col = math.min(cur_col, #line)
      pcall(vim.api.nvim_win_set_cursor, ed, { target_row, col })
    end
  end

  bind_searchbar_keys(buf, sb)

  vim.keymap.set({ "n", "i", "s", "v" }, "<Up>", function()
    local n = tonumber(sb.get_text()) or 0
    sb.set_text(tostring(math.max(1, n + 1)))
  end, { buffer = buf, nowait = true })

  vim.keymap.set({ "n", "i", "s", "v" }, "<Down>", function()
    local n = tonumber(sb.get_text()) or 1
    sb.set_text(tostring(math.max(1, n - 1)))
  end, { buffer = buf, nowait = true })

  safe_autocmd("WinLeave", {
    buffer = buf,
    once = true,
    callback = close_popup,
  })

  vim.keymap.set({ "n", "i", "s", "v" }, "<CR>", confirm_jump, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "<Esc>", close_popup, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "<C-c>", close_popup, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "q", close_popup, { buffer = buf, nowait = true })

  render()
end

M.goto_line = function()
  local ed = find_editor_win()
  if not ed or not vim.api.nvim_win_is_valid(ed) then return end
  vim.api.nvim_set_current_win(ed)

  local cur_pos = vim.api.nvim_win_get_cursor(ed)
  local cur_row = cur_pos[1]
  local cur_col = cur_pos[2]
  local total_rows = vim.api.nvim_buf_line_count(0)

  local buf = vim.api.nvim_create_buf(false, true)
  vim.b[buf].is_picker = true
  vim.bo[buf].buftype = "nofile"
  vim.bo[buf].bufhidden = "wipe"

  local ui = vim.api.nvim_list_uis()[1] or { width = 120, height = 40 }
  local width = 42
  local height = 1
  local row = math.max(1, math.floor(ui.height / 3))
  local col = math.max(1, math.floor((ui.width - width) / 2))

  local win = vim.api.nvim_open_win(buf, true, {
    relative = "editor",
    row = row,
    col = col,
    width = width,
    height = height,
    style = "minimal",
    border = "rounded",
    title = " Go to Line ",
    title_pos = "center",
  })

  vim.cmd("stopinsert")
  vim.wo[win].cursorline = false
  vim.wo[win].winhighlight = "Normal:NormalFloat,FloatBorder:FloatBorder"

  local sb
  local function render()
    local display = sb and sb.get_display_line("  Target: ", "(e.g. 50 or -5 or +10)") or "  Target: ▏ (e.g. 50 or -5 or +10)"
    vim.bo[buf].modifiable = true
    set_buf_lines_diff(buf, { display })
    vim.bo[buf].modifiable = false
  end

  sb = make_searchbar("", render)

  local function close_popup()
    pcall(vim.api.nvim_win_close, win, true)
    if vim.api.nvim_win_is_valid(ed) then
      vim.api.nvim_set_current_win(ed)
    end
    pcall(vim.cmd, "startinsert")
    ui_state.clear_active_menu(close_popup)
  end

  ui_state.register_active_menu(close_popup, win)

  local function confirm_jump()
    local str = vim.trim(sb.get_text())
    close_popup()
    if str == "" then return end

    local target_row = nil
    if str:sub(1, 1) == "+" then
      local delta = tonumber(str:sub(2))
      if delta then target_row = math.min(total_rows, cur_row + delta) end
    elseif str:sub(1, 1) == "-" then
      local delta = tonumber(str:sub(2))
      if delta then target_row = math.max(1, cur_row - delta) end
    elseif str:sub(1, 1) == ":" then
      local num = tonumber(str:sub(2))
      if num then target_row = math.max(1, math.min(total_rows, num)) end
    else
      local num = tonumber(str)
      if num then target_row = math.max(1, math.min(total_rows, num)) end
    end

    if target_row then
      local line = (vim.api.nvim_buf_get_lines(0, target_row - 1, target_row, false) or {})[1] or ""
      local col = math.min(cur_col, #line)
      pcall(vim.api.nvim_win_set_cursor, ed, { target_row, col })
    end
  end

  bind_searchbar_keys(buf, sb)

  safe_autocmd("WinLeave", {
    buffer = buf,
    once = true,
    callback = close_popup,
  })

  vim.keymap.set({ "n", "i", "s", "v" }, "<CR>", confirm_jump, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "<Esc>", close_popup, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "<C-c>", close_popup, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "q", close_popup, { buffer = buf, nowait = true })

  render()
end

-- =============================================================================
-- CODE SPELL CHECKER & QUICK FIX MENU (Ctrl+. / Ctrl+Period)
-- =============================================================================
M.open_quick_fix_spell = function()
  local ed = find_editor_win()
  if not ed or not vim.api.nvim_win_is_valid(ed) then return end
  vim.api.nvim_set_current_win(ed)

   local ed_buf = vim.api.nvim_win_get_buf(ed)
   local cur = vim.api.nvim_win_get_cursor(ed)
   local row, col = cur[1], cur[2]
   local line = vim.api.nvim_get_current_line()
   local cword = vim.fn.expand("<cword>")
   local fresh = core_utils.fresh()

  if not cword or cword == "" then
    local left_part = line:sub(1, col)
    cword = left_part:match("([%w_]+)%s*$") or ""
  end

  local lsp_actions = {}
  local line_diags = vim.diagnostic.get(ed_buf, { lnum = row - 1 })

  local function present()
if cword == "" and #lsp_actions == 0 then
  vim.notify("No word under cursor for spell check", vim.log.levels.INFO)
  return
end

local is_bad = (cword ~= "") and (vim.fn.spellbadword(cword)[1] ~= "") or false
local suggestions = (cword ~= "") and vim.fn.spellsuggest(cword, 6) or {}

local actions = {}
for _, la in ipairs(lsp_actions) do
  table.insert(actions, {
    kind = "lsp_code_action",
    label = string.format("%d. %s", #actions + 1, la.lsp_action.title),
    client = la.client,
    lsp_action = la.lsp_action,
  })
end
-- Optional: Go to Definition (internal implementation) entry
local has_def = false
if fresh and cword ~= "" then
  for _, c in ipairs(vim.lsp.get_clients({ bufnr = ed_buf })) do
    if c.server_capabilities and c.server_capabilities.definitionProvider then
      has_def = true
      break
    end
  end
end
if has_def then
  table.insert(actions, {
    kind = "goto_definition",
    label = string.format("%d. Go to Definition", #actions + 1),
  })
end

for _, s in ipairs(suggestions) do
  table.insert(actions, {
    kind = "replace",
    label = string.format("%d. %s", #actions + 1, s),
    word = s,
  })
end

local top_count = #actions

if cword ~= "" then
  table.insert(actions, {
    kind = "dict_add",
    label = '+ Add "' .. cword .. '" to User Dictionary',
    word = cword,
  })
  table.insert(actions, {
    kind = "dict_ignore",
    label = '- Ignore "' .. cword .. '" for this session',
    word = cword,
  })
end

local buf = vim.api.nvim_create_buf(false, true)
vim.b[buf].is_picker = true
vim.bo[buf].buftype = "nofile"
vim.bo[buf].bufhidden = "wipe"
vim.bo[buf].undolevels = -1

local ui = vim.api.nvim_list_uis()[1] or { width = 120, height = 40 }
local max_label = #cword + 28
for _, a in ipairs(actions) do
  if #a.label > max_label then max_label = #a.label end
end
local width = math.min(math.min(82, ui.width - 6), math.max(46, max_label + 6))
local has_sep = (top_count > 0 and cword ~= "")
local height = #actions + (has_sep and 1 or 0)
local win_row = math.max(1, math.min(row + 1, ui.height - height - 2))
local win_col = math.max(1, math.min(col + 2, ui.width - width - 2))

local title_prefix = (#lsp_actions > 0) and " [Quick Fix] " or (is_bad and " [Misspelled] " or " [Spell / Quick Fix] ")
local win = vim.api.nvim_open_win(buf, true, {
  relative = "editor",
  row = win_row,
  col = win_col,
  width = width,
  height = height,
  style = "minimal",
  border = "rounded",
  title = title_prefix .. (cword ~= "" and (cword .. " ") or ""),
  title_pos = "center",
})

vim.cmd("stopinsert")
vim.wo[win].cursorline = false
vim.wo[win].wrap = false
vim.wo[win].winhighlight = "Normal:NormalFloat,FloatBorder:FloatBorder"

local active_idx = 1
local row_map = {}

local function render()
  local lines = {}
  local sep_row = nil
  row_map = {}
  for i, a in ipairs(actions) do
    if a.kind == "dict_add" and top_count > 0 then
      table.insert(lines, string.rep("─", width))
      sep_row = #lines
    end
    local prefix = (i == active_idx) and " > " or "   "
    table.insert(lines, prefix .. a.label)
    row_map[#lines] = i
  end
  vim.bo[buf].modifiable = true
  set_buf_lines_diff(buf, lines)
  vim.bo[buf].modifiable = false

  local ns_id = vim.api.nvim_create_namespace("quick_fix_hl")
  vim.api.nvim_buf_clear_namespace(buf, ns_id, 0, -1)
  if sep_row then
    pcall(vim.api.nvim_buf_add_highlight, buf, ns_id, "QuickFixSep", sep_row - 1, 0, -1)
  end

  local cursor_row = active_idx
  if has_sep and active_idx > top_count then
    cursor_row = cursor_row + 1
  end
  pcall(vim.api.nvim_win_set_cursor, win, { cursor_row, 1 })
end

  local function close_popup()
    pcall(vim.api.nvim_win_close, win, true)
    if vim.api.nvim_win_is_valid(ed) then
      vim.api.nvim_set_current_win(ed)
    end
    pcall(vim.cmd, "startinsert")
    ui_state.clear_active_menu(close_popup)
  end

  ui_state.register_active_menu(close_popup, win)

render()

local function apply_action(action)
  close_popup()
  if not action then return end

  if action.kind == "lsp_code_action" then
    if get_lsp().apply_lsp_code_action then
      get_lsp().apply_lsp_code_action(action.client, action.lsp_action, ed_buf)
    end
  elseif action.kind == "replace" then
    local cur_pos = vim.api.nvim_win_get_cursor(ed)
    local r, c = cur_pos[1], cur_pos[2]
    local cur_line = vim.api.nvim_get_current_line()

    local idx = c + 1
    local start_idx = idx
    while start_idx > 1 and cur_line:sub(start_idx - 1, start_idx - 1):match("[%w_]") do
      start_idx = start_idx - 1
    end
    local end_idx = idx
    while end_idx <= #cur_line and cur_line:sub(end_idx, end_idx):match("[%w_]") do
      end_idx = end_idx + 1
    end

    if start_idx < end_idx then
      local before = cur_line:sub(1, start_idx - 1)
      local after = cur_line:sub(end_idx)
      local new_line = before .. action.word .. after
      vim.api.nvim_set_current_line(new_line)
      local new_col = #(before .. action.word)
      vim.api.nvim_win_set_cursor(ed, { r, new_col })
    end
  elseif action.kind == "goto_definition" then
    if fresh and fresh.goto_definition then fresh.goto_definition() end
  elseif action.kind == "dict_add" then
    local sfile = vim.fn.stdpath("config") .. "/spell/en.utf-8.add"
    pcall(vim.fn.mkdir, vim.fn.fnamemodify(sfile, ":h"), "p")
    local already_added = false
    local f = io.open(sfile, "r")
    if f then
      for line_word in f:lines() do
        if line_word == action.word then
          already_added = true
          break
        end
      end
      f:close()
    end
    if not already_added then
      vim.cmd("silent! spellgood " .. vim.fn.fnameescape(action.word))
    else
      vim.cmd("silent! mkspell! " .. vim.fn.fnameescape(sfile))
    end
    vim.cmd("redraw!")
    vim.notify('Added "' .. action.word .. '" to user dictionary', vim.log.levels.INFO)
  elseif action.kind == "dict_ignore" then
    vim.cmd("silent! spellrare " .. vim.fn.fnameescape(action.word))
    vim.cmd("redraw!")
  end
end

local function confirm_selected()
  apply_action(actions[active_idx])
end

local function move_up()
  active_idx = active_idx - 1
  if active_idx < 1 then active_idx = #actions end
  render()
end

local function move_down()
  active_idx = active_idx + 1
  if active_idx > #actions then active_idx = 1 end
  render()
end

for i = 1, math.min(9, top_count) do
  vim.keymap.set({ "n", "i", "s", "v" }, tostring(i), function()
    apply_action(actions[i])
  end, { buffer = buf, nowait = true })
end

vim.keymap.set({ "n", "i", "s", "v" }, "<Up>", move_up, { buffer = buf, nowait = true })
vim.keymap.set({ "n", "i", "s", "v" }, "<C-p>", move_up, { buffer = buf, nowait = true })

vim.keymap.set({ "n", "i", "s", "v" }, "<Down>", move_down, { buffer = buf, nowait = true })
vim.keymap.set({ "n", "i", "s", "v" }, "<C-n>", move_down, { buffer = buf, nowait = true })
vim.keymap.set({ "n", "i", "s", "v" }, "<ScrollWheelUp>", move_up, { buffer = buf, nowait = true })
vim.keymap.set({ "n", "i", "s", "v" }, "<ScrollWheelDown>", move_down, { buffer = buf, nowait = true })
vim.keymap.set({ "n", "i", "s", "v" }, "<ScrollWheelLeft>", "<nop>", { buffer = buf, nowait = true })
vim.keymap.set({ "n", "i", "s", "v" }, "<ScrollWheelRight>", "<nop>", { buffer = buf, nowait = true })
vim.keymap.set({ "n", "i", "s", "v" }, "<LeftMouse>", function()
  local ok_m, mp = pcall(vim.fn.getmousepos)
  if ok_m and mp and mp.winid == win then
    if row_map[mp.line] then
      active_idx = row_map[mp.line]
      confirm_selected()
    end
  else
    close_popup()
  end
end, { buffer = buf, nowait = true })

vim.keymap.set({ "n", "i", "s", "v" }, "<CR>", confirm_selected, { buffer = buf, nowait = true })
vim.keymap.set({ "n", "i", "s", "v" }, "<Esc>", close_popup, { buffer = buf, nowait = true })
vim.keymap.set({ "n", "i", "s", "v" }, "<C-c>", close_popup, { buffer = buf, nowait = true })
vim.keymap.set({ "n", "i", "s", "v" }, "q", close_popup, { buffer = buf, nowait = true })

local block_keys = { "<C-z>", "<C-y>", "<C-r>", "<C-d>", "<C-x>", "<C-s>", "<S-Del>", "<S-Delete>", "<Insert>" }
for _, bk in ipairs(block_keys) do
  vim.keymap.set({ "n", "i", "s", "v" }, bk, "<nop>", { buffer = buf, nowait = true })
end

for _, wk in ipairs({ "<C-w>w", "<C-w>h", "<C-w>j", "<C-w>k", "<C-w>l", "<C-w><Up>", "<C-w><Down>", "<C-w><Left>", "<C-w><Right>" }) do
  vim.keymap.set({ "n", "i", "s", "v" }, wk, "<nop>", { buffer = buf, nowait = true })
end

safe_autocmd("WinLeave", {
  buffer = buf,
  once = true,
  callback = close_popup,
})
end


  if #line_diags > 0 then
    local lsp_diags = (vim.lsp.diagnostic and vim.lsp.diagnostic.from)
      and vim.lsp.diagnostic.from(line_diags)
      or {}
    local ca_clients = {}
    for _, client in ipairs(vim.lsp.get_clients({ bufnr = ed_buf })) do
      if client:supports_method("textDocument/codeAction") then
        table.insert(ca_clients, client)
      end
    end


    if #ca_clients == 0 then
      present()
      return
    end

    -- Async code-action fetch (was blocking request_sync per client).
    local pending = #ca_clients
    local presented = false
    local function finish_fetch()
      if presented then return end
      presented = true
      table.sort(lsp_actions, function(a, b)
        if a.is_import ~= b.is_import then return a.is_import end
        return (a.lsp_action.isPreferred == true) and (b.lsp_action.isPreferred ~= true)
      end)
      present()
    end
    vim.defer_fn(finish_fetch, 800)
    for _, client in ipairs(ca_clients) do
      local ca_params = vim.lsp.util.make_range_params(ed, client.offset_encoding or "utf-16")
      ca_params.context = {
        diagnostics = lsp_diags,
        only = { "quickfix", "source.addMissingImports.ts", "source.addMissingImports" },
      }
      client:request("textDocument/codeAction", ca_params, function(err, res)
        if not err and res and type(res.result) == "table" then
          for _, ca in ipairs(res.result) do
            if type(ca) == "table" and not ca.disabled and ca.title and ca.title ~= "" then
              table.insert(lsp_actions, {
                client = client,
                lsp_action = ca,
                is_import = (ca.title:lower():find("import", 1, true) ~= nil) or (ca.kind and ca.kind:find("addMissingImports", 1, true) ~= nil),
              })
            end
          end
        end
        pending = pending - 1
        if pending <= 0 then finish_fetch() end
      end, ed_buf)
    end
    return
  end
  present()
end


M.open_color_picker = function()
  local ok, picker = pcall(require, "color-picker")
  if not ok then
    vim.notify("color-picker.nvim not available", vim.log.levels.WARN)
    return
  end
  pcall(picker.pop, "normal")
end

-- =============================================================================
-- KEYBOARD SHORTCUTS PALETTE (Ctrl+Shift+P) WITH REAL-TIME SEARCHBAR
-- =============================================================================
M.open_keybindings_panel = function()
  local col1_data = {
    { type = "head", text = "EDITING" },
    { cat = "EDITING", key = "Ctrl + S", desc = "Save active file" },
    { cat = "EDITING", key = "Ctrl + Z", desc = "Undo last action" },
    { cat = "EDITING", key = "Ctrl+Shift+Z", desc = "Redo last action" },
    { cat = "EDITING", key = "Ctrl + C", desc = "Copy selection (visual/select mode)" },
    { cat = "EDITING", key = "Ctrl + X", desc = "Cut selection (visual/select mode)" },
    { cat = "EDITING", key = "Ctrl + V", desc = "Paste from clipboard" },
    { cat = "EDITING", key = "Ctrl + A", desc = "Select all text" },
    { cat = "EDITING", key = "Ctrl + /", desc = "Toggle line comment" },
    { cat = "EDITING", key = "Shift + Alt + A", desc = "Toggle block comment" },
    { cat = "EDITING", key = "Alt+F", desc = "Format Document (Prettier/LSP)" },
    { cat = "EDITING", key = "Tab / Ctrl + ]", desc = "Indent line or selection" },
    { cat = "EDITING", key = "Tab (insert mode)", desc = "Expand snippet word (e.g. for, def)" },
    { cat = "EDITING", key = "Shift+Tab / Ctrl + [", desc = "Unindent line or selection" },
    { cat = "EDITING", key = "Ctrl + Enter", desc = "Insert line below" },
    { cat = "EDITING", key = "Ctrl + Shift + Enter", desc = "Insert line above" },
    { cat = "EDITING", key = "Alt+U / Alt+L", desc = "Uppercase / Lowercase" },
    { cat = "EDITING", key = "Ctrl + . / Alt+Enter", desc = "Quick Fix & Code Actions" },
    { cat = "EDITING", key = "Shift + Delete", desc = "Delete entire line" },
    { cat = "EDITING", key = "Ctrl + Backspace / Del", desc = "Delete word backward / forward" },
    { cat = "EDITING", key = "Ctrl + K S", desc = "Surround selection with..." },
    { cat = "EDITING", key = "Alt + C", desc = "Open Color Picker" },
    { type = "head", text = "PALETTES & VIEW" },
    { cat = "PALETTES", key = "Ctrl + Shift + P", desc = "Command Palette (>Cmd @Sym :Ln)" },
    { cat = "PALETTES", key = "Alt + Space / :Pill", desc = "Command Hub (unified command center)" },
    { cat = "PALETTES", key = "Ctrl+Shift+N / Space ff", desc = "Fast Open - type part of a name, open it" },
    { cat = "PALETTES", key = "Ctrl + P", desc = "Keyboard Shortcuts panel" },
    { cat = "PALETTES", key = "Ctrl + O / :OpenPath", desc = "Open file or exact path" },
    { cat = "PALETTES", key = "Ctrl + E", desc = "Recent Files switcher" },
    { cat = "PALETTES", key = "Ctrl + K Ctrl + T", desc = "Color Themes picker" },
    { cat = "PALETTES", key = "Ctrl + K Ctrl + F", desc = "Desktop Fonts picker" },
    { cat = "PALETTES", key = "Ctrl + = / - / 0", desc = "Zoom font size in / out / reset" },
    { cat = "PALETTES", key = "Ctrl + ,", desc = "Open Settings menu" },
    { cat = "PALETTES", key = "Ctrl + Shift + M", desc = "Problems panel ([[ ]] rows, Alt+R refresh, split-open)" },
    { cat = "PALETTES", key = ":CycleInlineDiagnosticStyle", desc = "Cycle inline diagnostic style" },
    { cat = "PALETTES", key = "Ctrl + Shift + G", desc = "Git & Diff panel (Tab diff, s stage, H commits, d split-diff, Esc close)" },
    { cat = "PALETTES", key = "Ctrl + Shift + T", desc = "Todo comments panel" },
    { cat = "PALETTES", key = "Ctrl+K Ctrl+B / C-K b", desc = "Toggle bookmark / Bookmarks" },
    { cat = "PALETTES", key = "F11", desc = "Toggle Zen mode" },
  }

  local col2_data = {
    { type = "head", text = "MULTI-CURSOR & LINES" },
    { cat = "MULTI-CURSOR", key = "Alt + Down / Up", desc = "Move line down / up" },
    { cat = "MULTI-CURSOR", key = "Shift+Alt + Down / Up", desc = "Duplicate line down / up" },
    { cat = "MULTI-CURSOR", key = "Ctrl + D", desc = "Select next occurrence" },
    { cat = "MULTI-CURSOR", key = "Ctrl + Shift + L", desc = "Select all occurrences" },
    { cat = "MULTI-CURSOR", key = "Ctrl + Alt + Down/Up", desc = "Add cursor below / above" },
    { cat = "MULTI-CURSOR", key = "Alt + Click", desc = "Add or remove cursor (Wayland: requires ydotool/wtype)" },
    { cat = "MULTI-CURSOR", key = "Shift + Alt + I", desc = "Insert cursor at line ends" },
    { cat = "MULTI-CURSOR", key = "Ctrl + K Ctrl + D", desc = "Skip match & jump next" },
    { cat = "MULTI-CURSOR", key = "Ctrl + Shift + B", desc = "Column / block selection" },
    { cat = "MULTI-CURSOR", key = "Esc", desc = "Close diff / popup / clear cursors / Vim mode" },
    { type = "head", text = "NAVIGATION & SEARCH" },
    { cat = "NAVIGATION", key = "Ctrl + F", desc = "Find in File" },
    { cat = "NAVIGATION", key = "Ctrl + Shift + F", desc = "Search in Project (split-open, Alt+R replace one, Ctrl+R replace all)" },
    { cat = "NAVIGATION", key = "Ctrl+Click / F12", desc = "Go to Definition" },
    { cat = "NAVIGATION", key = "Shift + F12", desc = "Find All References" },
    { cat = "NAVIGATION", key = "Alt+H", desc = "Hover documentation card" },
    { cat = "NAVIGATION", key = "F2", desc = "Rename symbol" },
    { cat = "NAVIGATION", key = "Ctrl+Shift+R / :MinimalReload", desc = "Smooth reload app" },
    { cat = "NAVIGATION", key = "Ctrl + Shift + O", desc = "Go to Symbol in File (@)" },
    { cat = "NAVIGATION", key = "Space oo / :Outline", desc = "File Outline - functions and headings list" },
    { cat = "NAVIGATION", key = "Alt + -", desc = "Jump back" },
    { cat = "NAVIGATION", key = "Ctrl+PgDn/PgUp / Ctrl+Tab", desc = "Next / Previous file or terminal tab" },
    { cat = "NAVIGATION", key = "Alt + 1 .. 9", desc = "Jump to file tab 1 .. 9" },
    { cat = "NAVIGATION", key = "Ctrl + W / Leader bd", desc = "Close active tab (safe on Homescreen)" },
    { cat = "NAVIGATION", key = "Ctrl + Q", desc = "Quit app" },
    { cat = "NAVIGATION", key = "Leader gd", desc = "Side-by-side Git diff (Esc / q close)" },
    { cat = "NAVIGATION", key = "]d / [d", desc = "Next / Previous Problem" },
    { cat = "NAVIGATION", key = "Ctrl + G / Alt + G", desc = "Go to line / relative jump" },
    { cat = "NAVIGATION", key = "Alt + J / Alt + K", desc = "Jump relative lines down / up" },
    { cat = "NAVIGATION", key = "]h / [h", desc = "Next / Prev Git Hunk" },
    { cat = "NAVIGATION", key = "gp / gs / gr", desc = "Preview / Stage / Reset Git Hunk" },
    { type = "head", text = "SPLITS" },
    { cat = "SPLITS", key = "Leader vs", desc = "Split right" },
    { cat = "SPLITS", key = "Leader hs", desc = "Split below" },
    { cat = "SPLITS", key = "Leader vc", desc = "Close split" },
    { cat = "SPLITS", key = "Leader vo", desc = "Only this split" },
    { cat = "SPLITS", key = "Leader ve", desc = "Equalize splits" },
    { cat = "SPLITS", key = "Leader vH / vJ / vK / vL", desc = "Move split to far edge" },
    { cat = "SPLITS", key = "Ctrl+Alt+Left/Right", desc = "Resize split width" },
    { cat = "SPLITS", key = "Ctrl+W h/j/k/l (Normal)", desc = "Move between splits" },
    { type = "head", text = "FOLDING" },
    { cat = "FOLDING", key = "Ctrl + Shift + [ / ]", desc = "Fold / Unfold block (any mode)" },
    { cat = "FOLDING", key = "za / \\za", desc = "(Normal) Toggle fold at cursor" },
    { cat = "FOLDING", key = "zo / zc (\\zo / \\zc)", desc = "(Normal) Open / Close fold" },
    { cat = "FOLDING", key = "\\zM / \\zR (zM / zR)", desc = "(Normal) Close all / Open all" },
  }

  local col3_data = {
    { type = "head", text = "SIDEBAR & WORKSPACE" },
    { cat = "SIDEBAR", key = "Ctrl + B", desc = "Toggle sidebar explorer" },
    { cat = "SIDEBAR", key = "Ctrl + Shift + E", desc = "Toggle focus: Editor / Sidebar" },
    { cat = "SIDEBAR", key = "Alt + Left / Right", desc = "Resize sidebar width" },
    { cat = "SIDEBAR", key = "Ctrl + K Ctrl + O", desc = "Open folder / switch drives" },
    { cat = "SIDEBAR", key = "/ or f", desc = "(Sidebar) Filter files live" },
    { cat = "SIDEBAR", key = "a", desc = "(Sidebar) New file or folder" },
    { cat = "SIDEBAR", key = "r / d or Del", desc = "(Sidebar) Rename / Delete" },
    { cat = "SIDEBAR", key = "c / x / p", desc = "(Sidebar) Copy / Cut / Paste" },
    { cat = "SIDEBAR", key = "H / R", desc = "(Sidebar) Hidden files / Refresh" },
    { cat = "SIDEBAR", key = "Enter / Double Click", desc = "(Sidebar) Open file / folder" },
    { type = "head", text = "INTEGRATED TERMINAL" },
    { cat = "TERMINAL", key = "Ctrl + `", desc = "Toggle terminal drawer" },
    { cat = "TERMINAL", key = "Alt + N T (or Alt+n+t)", desc = "New terminal tab" },
    { cat = "TERMINAL", key = "Shift + Alt + K", desc = "Kill active terminal tab" },
    { cat = "TERMINAL", key = "Ctrl + PgUp / PgDn", desc = "Switch terminal tab" },
    { cat = "TERMINAL", key = "Alt + Up / Down", desc = "Resize terminal drawer height" },
    { type = "head", text = "REMOTE / SSH" },
    { cat = "REMOTE", key = ":SshConnect <host>", desc = "Open SSH session in terminal drawer" },
    { cat = "REMOTE", key = ":SshAddHost <host>", desc = "Save an SSH host for quick connect" },
    { cat = "REMOTE", key = ":SshHosts", desc = "Pick from saved SSH hosts" },
    { cat = "REMOTE", key = ":SshMount <host:path> <dir>", desc = "Mount remote folder via SSHFS" },
    { cat = "REMOTE", key = ":SshUnmount <dir>", desc = "Unmount an SSHFS folder" },
    { cat = "REMOTE", key = "minimal --tui over SSH", desc = "Run full editor on remote server" },
    { type = "head", text = "FOCUS MODE" },
    { cat = "FOCUS", key = ":FocusMode / Settings", desc = "Turn Focus Mode on or off" },
    { cat = "FOCUS", key = "Alt + T", desc = "Set focus task (type your task)" },
    { cat = "FOCUS", key = "Alt + Shift + T", desc = "Start or pause Pomodoro timer" },
    { cat = "FOCUS", key = "Left-click tomato timer", desc = "Pomodoro: start or pause" },
    { cat = "FOCUS", key = "Right-click tomato timer", desc = "Pomodoro: reset" },
    { cat = "FOCUS", key = "Alt + X", desc = "Mark task done (Focus on) / checkbox (Focus off)" },
    { cat = "FOCUS", key = "Alt + Shift + X", desc = "Delete focus task" },
    { cat = "FOCUS", key = "Alt + Shift + C", desc = "Reset focus timer" },
    { cat = "FOCUS", key = ":FocusTimer", desc = "Start or pause the Pomodoro timer" },
    { cat = "FOCUS", key = ":FocusTimerReset", desc = "Reset the Pomodoro timer" },
    { cat = "FOCUS", key = ":FocusTaskDone", desc = "Mark the focus task done" },
    { cat = "FOCUS", key = ":FocusTaskClear", desc = "Delete the focus task" },
    { cat = "FOCUS", key = "Alt + W", desc = "Stopwatch: start or pause" },
    { cat = "FOCUS", key = "Alt + Shift + W", desc = "Stopwatch: reset" },
    { cat = "FOCUS", key = "Left-click timer icon", desc = "Stopwatch: start or pause" },
    { cat = "FOCUS", key = "Right-click timer icon", desc = "Stopwatch: reset" },
    { type = "head", text = "NEW FEATURES" },
    { cat = "NEW FEATURES", key = "F9 / Space rf / :RunFile", desc = "Run current file in terminal" },
    { cat = "NEW FEATURES", key = "Space rt / :RunTests", desc = "Run tests in terminal" },
    { cat = "NEW FEATURES", key = "Space tn", desc = "Run nearest test with inline pass/fail badge" },
    { cat = "NEW FEATURES", key = "Space kk", desc = "Keybindings Editor (:KeybindingsEditor)" },
    { cat = "NEW FEATURES", key = "Alt+E (in Search/Refs)", desc = "Multi-Buffer live editor (Search / Refs)" },
    { cat = "NEW FEATURES", key = "Space nn / :QuickNotes", desc = "Quick Notes Pad for this project" },
    { cat = "NEW FEATURES", key = "Space ct / :CalmTimer", desc = "Calm Timer start or pause" },
    { cat = "NEW FEATURES", key = ":CalmTimerReset", desc = "Reset Calm Timer" },
    { type = "head", text = "HOMESCREEN" },
    { cat = "HOMESCREEN", key = "n / o / c / s / t", desc = "New file / Folder / Continue session / Search / Themes" },
    { cat = "HOMESCREEN", key = "Arrows / Tab / 1..3", desc = "Move between Actions, Projects & Files on Home" },
    { type = "head", text = "MARKDOWN (.MD)" },
    { cat = "MARKDOWN", key = "Ctrl+K Ctrl+V / Alt + P", desc = "Live Markdown preview (side panel)" },
    { cat = "MARKDOWN", key = "Alt + X", desc = "Toggle checkbox [ ] <-> [x] (when Focus off)" },
    { cat = "MARKDOWN", key = "Alt + O / gx", desc = "Open link under cursor" },
    { cat = "MARKDOWN", key = "Alt + B", desc = "Toggle Bold" },
    { cat = "MARKDOWN", key = "Alt + I", desc = "Toggle Italic" },
    { cat = "MARKDOWN", key = "Alt + E", desc = "Wrap as Code" },
    { cat = "MARKDOWN", key = "Alt + L", desc = "Wrap as Link" },
  }

  local all_items = {}
  for _, it in ipairs(col1_data) do if it.key then table.insert(all_items, it) end end
  for _, it in ipairs(col2_data) do if it.key then table.insert(all_items, it) end end
  for _, it in ipairs(col3_data) do if it.key then table.insert(all_items, it) end end

  local buf = vim.api.nvim_create_buf(false, true)
  vim.b[buf].is_picker = true
  vim.bo[buf].buftype = "nofile"
  vim.bo[buf].bufhidden = "wipe"
  vim.bo[buf].undolevels = -1

  local ui = vim.api.nvim_list_uis()[1] or { width = vim.o.columns or 120, height = vim.o.lines or 40 }
  local width = math.min(92, math.max(68, math.floor(ui.width * 0.78)))
  if width > ui.width - 4 then width = math.max(54, ui.width - 4) end
  local height = math.min(24, math.max(14, ui.height - 6))
  local row = math.max(1, math.floor((ui.height - height) / 3))
  local col = math.max(1, math.floor((ui.width - width) / 2))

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
  vim.o.mouse = "a"  -- mouse is a global option; assigning via vim.wo errors E5108 and aborts the panel
  vim.wo[win].winhighlight = "Normal:MinimalFloatSurface,NormalFloat:MinimalFloatSurface"
  if get_chrome().style_minimal_float_win then get_chrome().style_minimal_float_win(win) else pcall(function() vim.wo[win].winblend = 6 end) end

  local function close_panel()
    pcall(vim.api.nvim_win_close, win, true)
    local ed = find_editor_win()
    if ed and vim.api.nvim_win_is_valid(ed) then
      vim.api.nvim_set_current_win(ed)
    end
    local _cb = vim.api.nvim_get_current_buf()
    if _cb and vim.api.nvim_buf_is_valid(_cb) and vim.bo[_cb].buftype == "" and vim.bo[_cb].modifiable and not vim.b[_cb].is_homescreen and vim.bo[_cb].filetype ~= "minimal_home" then
      pcall(vim.cmd, "startinsert")
    end
    ui_state.clear_active_menu(close_panel)
  end

  ui_state.register_active_menu(close_panel, win)

  -- Collect clean Title Case categories with counts
  local cats = { "All" }
  local cat_seen = { All = true }
  local cat_counts = { All = #all_items }
  for _, it in ipairs(all_items) do
    local c = (it.cat or "General"):gsub("%s*%(.*%)", "")
    c = vim.trim(c)
    if c == "" then c = "General" end
    c = c:sub(1, 1):upper() .. c:sub(2):lower()
    if not cat_seen[c] then
      cat_seen[c] = true
      table.insert(cats, c)
    end
    cat_counts[c] = (cat_counts[c] or 0) + 1
  end
  local cat_idx = 1
  local scroll_top = 1
  local cat_row_map = {}
  local rail_w = 18

  local sb
  local function render()
    if not vim.api.nvim_buf_is_valid(buf) then return end
    local query = sb and sb.get_text() or ""
    local ql = query:lower()
    local is_searching = (ql ~= "")
    local cur_cat = is_searching and "All" or cats[cat_idx]

    local matches = {}
    for _, it in ipairs(all_items) do
      local c = vim.trim((it.cat or "General"):gsub("%s*%(.*%)", ""))
      if c == "" then c = "General" end
      c = c:sub(1, 1):upper() .. c:sub(2):lower()
      local cat_ok = (cur_cat == "All") or (c == cur_cat)
      if cat_ok and (ql == "" or it.key:lower():find(ql, 1, true) or it.desc:lower():find(ql, 1, true) or c:lower():find(ql, 1, true)) then
        table.insert(matches, it)
      end
    end

    local pad_side = 2
    local margin = string.rep(" ", pad_side)
    local inner_w = math.max(40, width - pad_side * 2)
    local right_w = math.max(26, inner_w - rail_w - 1)
    local list_rows = math.max(#cats, height - 5)
    local max_top = math.max(1, #matches - list_rows + 1)
    scroll_top = math.max(1, math.min(max_top, scroll_top))

    local lines = { "" }
    local hl_ops = {}
    cat_row_map = {}

    local ok_u, ui_m = pcall(require, "minimal_ui")
    if ok_u and ui_m and ui_m.apply_float_gradient_hls then ui_m.apply_float_gradient_hls() end

    local count_s = tostring(#matches)
    local search_prompt = "/ "
    local search_txt = sb and sb.get_display_line(search_prompt, "Filter shortcuts...") or (search_prompt .. "▏")
    local h_gap = math.max(2, inner_w - vim.fn.strdisplaywidth(search_txt) - #count_s)
    local h_line = margin .. search_txt .. string.rep(" ", h_gap) .. count_s
    table.insert(lines, h_line)
    table.insert(hl_ops, { group = "FolderPickerSearch", line = 1, s = pad_side, e = pad_side + #search_prompt })
    if not is_searching then
      table.insert(hl_ops, { group = "Comment", line = 1, s = pad_side + #search_prompt, e = pad_side + #search_txt })
    end
    table.insert(hl_ops, { group = "MinimalMenuSection", line = 1, s = #h_line - #count_s, e = #h_line })

    local top_rule = margin .. string.rep("─", inner_w)
    table.insert(lines, top_rule)
    table.insert(hl_ops, { group = "MinimalMenuRule", line = #lines - 1, s = pad_side, e = #top_rule })

    for r = 1, list_rows do
      local lnum = #lines + 1
      local cat = cats[r]
      local left_txt
      local left_spans = {}
      if cat then
        local is_cur_cat = (not is_searching) and (r == cat_idx)
        local c_ptr = "  "
        local cnt_s = tostring(cat_counts[cat] or 0)
        local max_c = rail_w - 4 - #cnt_s - 1
        local c_lbl = cat
        if vim.fn.strdisplaywidth(c_lbl) > max_c then
          c_lbl = vim.fn.strcharpart(c_lbl, 0, math.max(3, max_c - 1)) .. "…"
        end
        local c_gap = math.max(1, rail_w - 1 - vim.fn.strdisplaywidth(c_ptr .. c_lbl) - #cnt_s)
        left_txt = c_ptr .. c_lbl .. string.rep(" ", c_gap) .. cnt_s .. " "
        local b_cnt = #c_ptr + #c_lbl + c_gap
        cat_row_map[lnum] = r
        if is_cur_cat then
          table.insert(left_spans, { 0, #left_txt - 1, "MinimalMenuSelBg" })
          table.insert(left_spans, { 0, #c_ptr, "MinimalMenuSelBar" })
          table.insert(left_spans, { #c_ptr, #c_ptr + #c_lbl, "MinimalMenuSelLabel" })
          table.insert(left_spans, { b_cnt, b_cnt + #cnt_s, "MinimalMenuSelVal" })
        else
          table.insert(left_spans, { #c_ptr, #c_ptr + #c_lbl, "Comment" })
          table.insert(left_spans, { b_cnt, b_cnt + #cnt_s, "MinimalMenuSection" })
        end
      else
        left_txt = string.rep(" ", rail_w)
      end

      local it = matches[scroll_top + r - 1]
      local right_txt
      local right_spans = {}
      if #matches == 0 and r == 2 then
        local empty = "  No matching shortcuts"
        right_txt = empty .. string.rep(" ", math.max(0, right_w - vim.fn.strdisplaywidth(empty)))
        table.insert(right_spans, { 2, #empty, "Comment" })
      elseif it then
        local key_col_w = 22
        local key_str = it.key or ""
        if vim.fn.strdisplaywidth(key_str) > key_col_w - 1 then
          key_str = vim.fn.strcharpart(key_str, 0, key_col_w - 2) .. "…"
        end
        local desc_max = math.max(10, right_w - key_col_w - 4)
        local desc_str = it.desc or ""
        if vim.fn.strdisplaywidth(desc_str) > desc_max then
          desc_str = vim.fn.strcharpart(desc_str, 0, desc_max - 1) .. "…"
        end
        local k_gap = math.max(1, key_col_w - vim.fn.strdisplaywidth(key_str))
        right_txt = "  " .. key_str .. string.rep(" ", k_gap) .. desc_str .. string.rep(" ", math.max(1, right_w - 2 - vim.fn.strdisplaywidth(key_str) - k_gap - vim.fn.strdisplaywidth(desc_str)))
        table.insert(right_spans, { 2, 2 + #key_str, "KeybindKey" })
        table.insert(right_spans, { 2 + #key_str + k_gap, 2 + #key_str + k_gap + #desc_str, "KeybindDesc" })
      else
        right_txt = string.rep(" ", right_w)
      end

      local div_ch = " "
      table.insert(lines, margin .. left_txt .. div_ch .. right_txt)
      local l_idx = #lines - 1
      for _, ls in ipairs(left_spans) do
        table.insert(hl_ops, { group = ls[3], line = l_idx, s = pad_side + ls[1], e = pad_side + ls[2] })
      end
      local div_b0 = pad_side + #left_txt
      local base_r = div_b0 + #div_ch
      for _, rs in ipairs(right_spans) do
        table.insert(hl_ops, { group = rs[3], line = l_idx, s = base_r + rs[1], e = base_r + rs[2] })
      end
    end

    table.insert(lines, "")

    vim.bo[buf].modifiable = true
    set_buf_lines_diff(buf, lines)
    vim.bo[buf].modifiable = false

    local ns_id = vim.api.nvim_create_namespace("keybinds_panel_hl")
    vim.api.nvim_buf_clear_namespace(buf, ns_id, 0, -1)
    for _, op in ipairs(hl_ops) do
      pcall(vim.api.nvim_buf_add_highlight, buf, ns_id, op.group, op.line, op.s, op.e)
    end
  end

  sb = make_searchbar("", function()
    scroll_top = 1
    render()
  end)

  bind_searchbar_keys(buf, sb)

  render()

  local function move_up()
    scroll_top = math.max(1, scroll_top - 1)
    render()
  end

  local function move_down()
    scroll_top = scroll_top + 1
    render()
  end

  local function switch_cat(delta)
    if sb and sb.text ~= "" then
      sb.text = ""
      sb.pos = 1
    end
    cat_idx = ((cat_idx - 1 + delta) % #cats) + 1
    scroll_top = 1
    render()
  end

  safe_autocmd("WinLeave", {
    buffer = buf,
    once = true,
    callback = close_panel,
  })

  vim.keymap.set({ "n", "i", "s", "v" }, "<Esc>", close_panel, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "<C-c>", close_panel, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "<CR>", close_panel, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "<Tab>", function() switch_cat(1) end, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "<S-Tab>", function() switch_cat(-1) end, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "<Up>", move_up, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "<C-p>", move_up, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "<Down>", move_down, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "<C-n>", move_down, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "<ScrollWheelUp>", move_up, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "<ScrollWheelDown>", move_down, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "<LeftMouse>", function()
    local ok_m, mp = pcall(vim.fn.getmousepos)
    if ok_m and mp and mp.winid == win then
      local c = cat_row_map[mp.line]
      if c and (mp.column or 1) - 1 < (2 + rail_w) then
        if sb and sb.text ~= "" then sb.text = ""; sb.pos = 1 end
        cat_idx = c
        scroll_top = 1
        render()
      end
    else
      close_panel()
    end
  end, { buffer = buf, nowait = true })
end


M.open_workspace_folder = function(target_dir)
  if not target_dir or target_dir == "" then return end
  target_dir = (normalize_dir_path and normalize_dir_path(target_dir)) or vim.fn.fnamemodify(target_dir, ":p"):gsub("/+$", "")
  if vim.fn.isdirectory(target_dir) ~= 1 then
    vim.notify("Not a valid directory: " .. target_dir, vim.log.levels.WARN)
    return
  end

  -- Autosave modified buffers and persist previous workspace state before switching folder
  get_terminal().autosave_all_modified()
  local sess_pre = package.loaded["minimal_session"] or require("minimal_session")
  if sess_pre and sess_pre.mark_restored then sess_pre.mark_restored() end
  if sess_pre and sess_pre.save_session then pcall(sess_pre.save_session) end
  vim.g.explicit_workspace_opened = true

  -- Change Neovim working directory
  pcall(vim.cmd.cd, target_dir)

  -- Gather old editor buffers to clean up
  local old_bufs = get_listed_editor_bufs()

  -- Restore saved workspace session if this project already has saved files
  local ws_info = sess_pre and sess_pre.has_restorable_session and sess_pre.has_restorable_session(target_dir) or nil
  local restored_ws = false
  if ws_info and ws_info.ok and #ws_info.files > 0 then
    local ed0 = find_editor_win()
    if ed0 and vim.api.nvim_win_is_valid(ed0) then
      vim.api.nvim_set_current_win(ed0)
    end
    for _, fp in ipairs(ws_info.files) do
      pcall(vim.cmd, "silent! badd " .. vim.fn.fnameescape(fp))
    end
    local act = (ws_info.active_file and vim.fn.filereadable(ws_info.active_file) == 1) and ws_info.active_file or ws_info.files[1]
    if act then
      vim.cmd("silent! edit " .. vim.fn.fnameescape(act))
      if type(ws_info.cursor) == "table" and tonumber(ws_info.cursor[1]) then
        pcall(vim.api.nvim_win_set_cursor, 0, { math.max(1, tonumber(ws_info.cursor[1]) or 1), math.max(0, tonumber(ws_info.cursor[2]) or 0) })
      end
      restored_ws = true
    end
  end

  -- Fallback: find project entry file or first regular file in new workspace
  local candidates = {
    "index.html",
    "main.py",
    "app.py",
    "index.js",
    "index.ts",
    "App.tsx",
    "App.jsx",
    "src/index.html",
    "src/main.py",
    "src/app.py",
    "src/App.tsx",
    "src/App.jsx",
    "src/index.js",
    "src/index.ts",
    "package.json",
    "README.md",
    "Cargo.toml",
    "go.mod",
    "Makefile",
  }

  local file_to_open = nil
  for _, cand in ipairs(candidates) do
    local full = target_dir .. "/" .. cand
    if vim.fn.filereadable(full) == 1 then
      file_to_open = full
      break
    end
  end

  if not file_to_open then
    local ok_scan, handle = pcall(vim.uv.fs_scandir, target_dir)
    if ok_scan and handle then
      local first_files = {}
      while true do
        local name, t = vim.uv.fs_scandir_next(handle)
        if not name then break end
        if t == "file" and not name:match("^%.") then
          table.insert(first_files, name)
        end
      end
      table.sort(first_files, core_utils.minimal_natural_name_less)
      if #first_files > 0 then
        file_to_open = target_dir .. "/" .. first_files[1]
      end
    end
  end

  local ed = find_editor_win()
  if not ed or not vim.api.nvim_win_is_valid(ed) then
    vim.cmd("aboveleft split")
    ed = vim.api.nvim_get_current_win()
  else
    vim.api.nvim_set_current_win(ed)
  end

  if not restored_ws then
    if file_to_open then
      vim.cmd("silent! edit " .. vim.fn.fnameescape(file_to_open))
      pcall(vim.cmd, "startinsert")
    else
      if get_homescreen().open_homescreen then
        get_homescreen().open_homescreen()
      else
        vim.cmd("enew")
        pcall(vim.cmd, "startinsert")
      end
    end
  end

  local new_buf = vim.api.nvim_get_current_buf()

  -- Close old editor buffers
  local prev_suppress = vim.g._minimal_suppress_close_empty
  vim.g._minimal_suppress_close_empty = true
  for _, b in ipairs(old_bufs) do
    if vim.api.nvim_buf_is_valid(b) and b ~= new_buf then
      pcall(vim.cmd, "silent! bdelete! " .. b)
    end
  end
  vim.g._minimal_suppress_close_empty = prev_suppress

  -- Update nvim-tree explorer root
  local ok_t, t_api = pcall(require, "nvim-tree.api")
  if ok_t then
    pcall(t_api.tree.change_root, target_dir)
    pcall(t_api.tree.open, { focus = false })
    pcall(t_api.tree.reload)
  end

  -- Focus editor window and resume insert mode (only if landing on an editable buffer)
  ed = find_editor_win()
  if ed and vim.api.nvim_win_is_valid(ed) then
    vim.api.nvim_set_current_win(ed)
  end
  local cur_b = vim.api.nvim_get_current_buf()
  if cur_b and vim.api.nvim_buf_is_valid(cur_b)
    and vim.bo[cur_b].modifiable
    and not vim.bo[cur_b].readonly
    and vim.bo[cur_b].buftype == ""
    and vim.bo[cur_b].filetype ~= "minimal_home"
    and not vim.b[cur_b].is_homescreen then
    pcall(vim.cmd, "startinsert")
  end

  -- Persist session immediately
  local sess = require("minimal_session")
  if sess.save_session then pcall(sess.save_session) end
end

M.open_folder_picker = function()
  if ensure_valid_cwd then ensure_valid_cwd() end
  local current_dir = (safe_getcwd and safe_getcwd()) or vim.fn.getcwd()
  local show_hidden = false
  local search_active = true
  local selected_idx = 1
  local scroll_top = 1

  local buf = vim.api.nvim_create_buf(false, true)
  vim.b[buf].is_picker = true
  vim.bo[buf].buftype = "nofile"
  vim.bo[buf].bufhidden = "wipe"
  vim.bo[buf].undolevels = -1

  local ui = vim.api.nvim_list_uis()[1] or { width = vim.o.columns or 120, height = vim.o.lines or 40 }
  local width = math.min(56, math.max(40, ui.width - 6))
  local max_height = math.min(14, math.max(7, math.floor(ui.height * 0.42)))
  max_height = math.min(max_height, math.max(5, ui.height - 4))
  local init_height = math.min(max_height, 8)
  local row = math.max(1, math.floor((ui.height - max_height) / 3))
  local col = math.max(1, math.floor((ui.width - width) / 2))

  local win = vim.api.nvim_open_win(buf, true, {
    relative = "editor",
    row = row,
    col = col,
    width = width,
    height = init_height,
    style = "minimal",
    border = "rounded",
    title = " Folder ",
    title_pos = "center",
    zindex = 55,
  })

  vim.cmd("stopinsert")
  vim.wo[win].cursorline = false
  vim.wo[win].wrap = false
  vim.wo[win].scrolloff = 0
  vim.wo[win].sidescrolloff = 0
  vim.wo[win].winhighlight = "Normal:NormalFloat,FloatBorder:FloatBorder"
  if get_chrome().style_minimal_float_win then get_chrome().style_minimal_float_win(win) else pcall(function() vim.wo[win].winblend = 6 end) end

  local function close_picker()
    pcall(vim.api.nvim_win_close, win, true)
    local ed = find_editor_win()
    if ed and vim.api.nvim_win_is_valid(ed) then
      vim.api.nvim_set_current_win(ed)
      local eb = vim.api.nvim_win_get_buf(ed)
      if vim.bo[eb].filetype ~= "minimal_home" and not vim.b[eb].is_homescreen then
        pcall(vim.cmd, "startinsert")
      end
    end
    ui_state.clear_active_menu(close_picker)
  end

  ui_state.register_active_menu(close_picker, win)
  ui_state.set_picker_cursor("FolderCursorHidden")

  local items = {}
  local empty_message = nil
  local visible_slots = init_height - 2
  local ns_id = vim.api.nvim_create_namespace("folder_picker_hl")
  local tree_cache = {}
  local skip_dirs = {
    [".git"] = true,
    ["node_modules"] = true,
    ["__pycache__"] = true,
    [".venv"] = true,
    [".cache"] = true,
    [".cargo"] = true,
    [".rustup"] = true,
    [".npm"] = true,
    [".mozilla"] = true,
    ["Trash"] = true,
  }

  local function truncate_left(str, max_len)
    local len = vim.fn.strchars(str)
    if len <= max_len then return str end
    if max_len <= 3 then return vim.fn.strcharpart(str, len - max_len, max_len) end
    return "..." .. vim.fn.strcharpart(str, len - (max_len - 3), max_len - 3)
  end

  local function truncate_right(str, max_len)
    local len = vim.fn.strchars(str)
    if len <= max_len then return str end
    if max_len <= 3 then return vim.fn.strcharpart(str, 0, max_len) end
    return vim.fn.strcharpart(str, 0, max_len - 3) .. "..."
  end

  local is_win_os = (vim.fn.has("win32") == 1)
  local DRIVES_VIEW = "__DRIVES__"

  local function list_pc_roots()
    local roots = {}
    if is_win_os then
      for b = string.byte("A"), string.byte("Z") do
        local ch = string.char(b)
        local dpath = ch .. ":/"
        if vim.fn.isdirectory(dpath) == 1 then
          table.insert(roots, { path = dpath, name = ch .. ":\\" })
        end
      end
    else
      table.insert(roots, { path = "/", name = "/ (Computer Root)" })
      local home = vim.fn.expand("~")
      if vim.fn.isdirectory(home) == 1 then
        table.insert(roots, { path = home, name = "~ (Home)" })
      end
      for _, extra in ipairs({ "/mnt", "/media", "/Volumes", "/run/media", "/tmp" }) do
        if vim.fn.isdirectory(extra) == 1 then
          table.insert(roots, { path = extra, name = extra })
        end
      end
    end
    return roots
  end

  local function is_fs_root(dir)
    if not dir or dir == "" or dir == DRIVES_VIEW or dir == "/" then return true end
    return dir:match("^[A-Za-z]:[/\\]?$") ~= nil
  end

  local function join_path(base, name)
    if not base or base == "" or base == "/" then return "/" .. name end
    if base:sub(-1) == "/" or base:sub(-1) == "\\" then
      return base .. name
    end
    return base .. "/" .. name
  end

  local imm_cache = {}
  local function scan_immediate()
    if current_dir == DRIVES_VIEW then return {} end
    local imm_key = current_dir .. "|" .. tostring(show_hidden)
    if imm_cache[imm_key] then return imm_cache[imm_key] end
    local dirs = {}
    local ok_scan, handle = pcall(vim.uv.fs_scandir, current_dir)
    if ok_scan and handle then
      while true do
        local name, t = vim.uv.fs_scandir_next(handle)
        if not name then break end
        if show_hidden or not name:match("^%.") then
          local is_d = (t == "directory")
          if t == "link" then
            local full = join_path(current_dir, name)
            is_d = (vim.fn.isdirectory(full) == 1)
          end
          if is_d then
            table.insert(dirs, name)
          end
        end
    end
  end
  table.sort(dirs, core_utils.minimal_natural_name_less)
  if #imm_cache > 64 then imm_cache = {} end
  imm_cache[imm_key] = dirs
  return dirs
end

  local function get_recursive_dirs()
    local cache_key = current_dir .. "|" .. tostring(show_hidden)
    if tree_cache[cache_key] then
      return tree_cache[cache_key]
    end

    local results = {}
    local queue = { { path = current_dir, rel = "", depth = 0 } }
    local visited = 0
    local max_visits = 1500
    local max_depth = 3

    local q_head = 1
    while q_head <= #queue and visited < max_visits do
      local cur = queue[q_head]
      q_head = q_head + 1
      if cur.depth < max_depth then
        local ok_scan, handle = pcall(vim.uv.fs_scandir, cur.path)
        if ok_scan and handle then
          while visited < max_visits do
            local name, t = vim.uv.fs_scandir_next(handle)
            if not name then break end
            if not skip_dirs[name] and (show_hidden or not name:match("^%.")) then
              local full = join_path(cur.path, name)
              local is_d = (t == "directory")
              if t == "link" then
                is_d = (vim.fn.isdirectory(full) == 1)
              end
              if is_d then
                visited = visited + 1
                local rel_path = (cur.rel == "" and name or (cur.rel .. "/" .. name))
                table.insert(results, {
                  name = name,
                  rel = rel_path,
                  path = full,
                  depth = cur.depth + 1,
                })
                if cur.depth + 1 < max_depth then
                  table.insert(queue, { path = full, rel = rel_path, depth = cur.depth + 1 })
                end
              end
            end
          end
        end
      end
    end

    tree_cache[cache_key] = results
    return results
  end

  local sb = nil

  local _draw_view_cfg_sig = nil
  local function draw_view()
    if not vim.api.nvim_buf_is_valid(buf) or not vim.api.nvim_win_is_valid(win) then return end

    local search_line
    if search_active and sb then
      search_line = sb.get_display_line("  / ", "Filter folders...")
    else
      search_line = "  / Press / to filter"
    end
    local lines = {
      search_line,
      "",
    }

    local list_rows = #items > 0 and #items or 1
    local cur_height = math.min(max_height, math.max(5, 2 + list_rows))
    visible_slots = math.max(1, cur_height - 2)

    if #items > 0 then
      if selected_idx > #items then selected_idx = #items end
      if selected_idx < 1 then selected_idx = 1 end
      if selected_idx < scroll_top then
        scroll_top = selected_idx
      elseif selected_idx >= scroll_top + visible_slots then
        scroll_top = selected_idx - visible_slots + 1
      end
      local max_scroll = math.max(1, #items - visible_slots + 1)
      if scroll_top > max_scroll then scroll_top = max_scroll end
      if scroll_top < 1 then scroll_top = 1 end

      local end_idx = math.min(#items, scroll_top + visible_slots - 1)
      for i = scroll_top, end_idx do
        local item = items[i]
        table.insert(lines, item.label)
        item.line = #lines
      end
    else
      scroll_top = 1
      table.insert(lines, empty_message or "   (No subdirectories)")
    end

    local display_cwd = (current_dir == DRIVES_VIEW) and "This PC (All Drives)" or vim.fn.fnamemodify(current_dir, ":~")
    local hidden_tag = show_hidden and " ·hidden" or ""
    local max_title_cwd = math.max(12, width - 12 - #hidden_tag)
    local title_str = string.format(" %s%s ", truncate_left(display_cwd, max_title_cwd), hidden_tag)

    local cfg_sig = row .. "," .. col .. "," .. width .. "," .. cur_height .. "," .. title_str
    if _draw_view_cfg_sig ~= cfg_sig then
      _draw_view_cfg_sig = cfg_sig
      pcall(vim.api.nvim_win_set_config, win, {
        relative = "editor",
        row = row,
        col = col,
        width = width,
        height = cur_height,
        title = title_str,
        title_pos = "center",
      })
    end

    vim.bo[buf].modifiable = true
    set_buf_lines_diff(buf, lines)
    vim.bo[buf].modifiable = false

    vim.api.nvim_buf_clear_namespace(buf, ns_id, 0, -1)
    pcall(vim.api.nvim_buf_add_highlight, buf, ns_id, "FolderPickerSearch", 0, 0, 4)
    if not search_active then
      pcall(vim.api.nvim_buf_add_highlight, buf, ns_id, "FolderPickerMuted", 0, 4, -1)
    end

    if #items > 0 then
      local end_idx = math.min(#items, scroll_top + visible_slots - 1)
      for i = scroll_top, end_idx do
        local item = items[i]
        local r = item.line - 1
        if item.type == "open_current" or item.type == "drives_root" then
          pcall(vim.api.nvim_buf_add_highlight, buf, ns_id, "FolderPickerAction", r, 0, -1)
        elseif item.type == "dir" then
          pcall(vim.api.nvim_buf_add_highlight, buf, ns_id, "FolderPickerDir", r, 0, 7)
        elseif item.type == "parent" then
          pcall(vim.api.nvim_buf_add_highlight, buf, ns_id, "FolderPickerMuted", r, 0, -1)
        end
      end

      local sel = items[selected_idx]
      if sel and sel.line then
        pcall(vim.api.nvim_buf_set_extmark, buf, ns_id, sel.line - 1, 0, {
          line_hl_group = "FolderPickerSelected",
          priority = 200,
        })
      end
    end

    pcall(vim.api.nvim_win_call, win, function()
      vim.fn.winrestview({ topline = 1, leftcol = 0, lnum = 1, col = 0 })
    end)
  end

  local function render(target_idx)
    if not vim.api.nvim_buf_is_valid(buf) then return end
    items = {}
    empty_message = nil
    local query = (search_active and sb) and vim.trim(sb.get_text()) or ""
    local display_cwd = (current_dir == DRIVES_VIEW) and "All Drives / Roots" or vim.fn.fnamemodify(current_dir, ":~")
    local max_item_text = math.max(20, width - 10)

    if query == "" then
      if current_dir == DRIVES_VIEW then
        for _, r in ipairs(list_pc_roots()) do
          table.insert(items, {
            type = "dir",
            path = r.path,
            name = r.name,
            label = "   󰋊  " .. truncate_right(r.name, max_item_text),
          })
        end
        if is_win_os then
          local home = vim.fn.expand("~")
          if vim.fn.isdirectory(home) == 1 then
            table.insert(items, {
              type = "dir",
              path = normalize_dir_path and normalize_dir_path(home) or home,
              name = "Home",
              label = "   󰉋  Home (" .. truncate_left(home, math.max(12, max_item_text - 8)) .. ")",
            })
          end
        end
      else
        local cwd_short = truncate_left(display_cwd, math.max(12, width - 18))
        table.insert(items, {
          type = "open_current",
          path = current_dir,
          label = "   󰉋  Open: " .. cwd_short,
        })

        if not is_fs_root(current_dir) then
          local parent_dir = vim.fn.fnamemodify(current_dir, ":h")
          if parent_dir ~= current_dir then
            table.insert(items, {
              type = "parent",
              path = parent_dir,
              label = "   󰁝  ..",
            })
          end
        elseif is_win_os then
          table.insert(items, {
            type = "parent",
            path = DRIVES_VIEW,
            label = "   󰋊  .. (All Drives)",
          })
        end

        table.insert(items, {
          type = "drives_root",
          path = DRIVES_VIEW,
          label = is_win_os and "   󰋊  Switch Drive (C:, D:, E:...)" or "   󰋊  Browse Computer / Mounts",
        })

        local subdirs = scan_immediate()
        for _, dname in ipairs(subdirs) do
          local full = join_path(current_dir, dname)
          table.insert(items, {
            type = "dir",
            path = full,
            name = dname,
            label = "   󰉋  " .. truncate_right(dname .. "/", max_item_text),
          })
        end

        if #subdirs == 0 and #items == 0 then
          empty_message = "   (No subdirectories)"
        end
      end
    else
      -- Allow typing/pasting any explicit path / drive / URI / exact file path directly
      local looks_like_path = query:match("^/") or query:match("^~") or query:match("^[A-Za-z]:")
        or query:match("^%.") or query:match('^["\']') or query:match("^file://") or query:match("^\\\\")
      if looks_like_path then
        local norm_q = resolve_input_path and resolve_input_path(query) or vim.fn.fnamemodify(vim.fn.expand(query), ":p")
        if norm_q ~= "" and vim.fn.filereadable(norm_q) == 1 then
          table.insert(items, {
            type = "open_file",
            path = norm_q,
            name = norm_q,
            label = "   󰈔  Open file: " .. truncate_left(norm_q, math.max(12, max_item_text - 11)),
          })
          local pdir = normalize_dir_path and normalize_dir_path(vim.fn.fnamemodify(norm_q, ":h")) or vim.fn.fnamemodify(norm_q, ":h")
          if pdir ~= "" and vim.fn.isdirectory(pdir) == 1 then
            table.insert(items, {
              type = "dir",
              path = pdir,
              name = pdir,
              label = "   󰉋  Open parent folder: " .. truncate_left(pdir, math.max(12, max_item_text - 20)),
            })
          end
        elseif norm_q ~= "" and vim.fn.isdirectory(norm_q) == 1 then
          table.insert(items, {
            type = "dir",
            path = norm_q,
            name = norm_q,
            label = "   󰉋  Go to: " .. truncate_left(norm_q, math.max(12, max_item_text - 8)),
          })
          -- List subdirectories under the typed exact path for rapid drill-down across drives/mounts
          if query:sub(-1) == "/" or query:sub(-1) == "\\" or norm_q == "/" or norm_q:match("^[A-Za-z]:/?$") then
            local ok_s, handle = pcall(vim.uv.fs_scandir, norm_q)
            if ok_s and handle then
              local kids = {}
              while true do
                local dname, t = vim.uv.fs_scandir_next(handle)
                if not dname then break end
                if (show_hidden or not dname:match("^%.")) then
                  local full_k = join_path(norm_q, dname)
                  if t == "directory" or (t == "link" and vim.fn.isdirectory(full_k) == 1) then
                    table.insert(kids, { name = dname, path = full_k })
                  end
                end
              end
              table.sort(kids, function(a, b) return core_utils.minimal_natural_name_less(a.name, b.name) end)
              for idx, k in ipairs(kids) do
                if idx > 25 then break end
                table.insert(items, {
                  type = "dir",
                  path = k.path,
                  name = k.name,
                  label = "   󰉋  " .. truncate_left(k.path .. "/", max_item_text),
                })
              end
            end
          end
        else
          -- Suggest matching subdirectories of the typed parent prefix (e.g. /mnt/u or D:\Pro)
          local pdir = vim.fn.fnamemodify(norm_q, ":h")
          local tail_low = vim.fn.fnamemodify(norm_q, ":t"):lower()
          if pdir and pdir ~= "" and tail_low ~= "" and vim.fn.isdirectory(pdir) == 1 then
            local ok_s, handle = pcall(vim.uv.fs_scandir, pdir)
            if ok_s and handle then
              local kids = {}
              while true do
                local dname, t = vim.uv.fs_scandir_next(handle)
                if not dname then break end
                if dname:lower():find(tail_low, 1, true) then
                  local full_k = join_path(pdir, dname)
                  if t == "directory" or (t == "link" and vim.fn.isdirectory(full_k) == 1) then
                    table.insert(kids, { name = dname, path = full_k })
                  end
                end
              end
              table.sort(kids, function(a, b) return core_utils.minimal_natural_name_less(a.name, b.name) end)
              for idx, k in ipairs(kids) do
                if idx > 25 then break end
                table.insert(items, {
                  type = "dir",
                  path = k.path,
                  name = k.name,
                  label = "   󰉋  " .. truncate_left(k.path .. "/", max_item_text),
                })
              end
            end
          end
        end
      end

      local q_low = query:lower()
      if current_dir == DRIVES_VIEW then
        for _, r in ipairs(list_pc_roots()) do
          if r.name:lower():find(q_low, 1, true) or r.path:lower():find(q_low, 1, true) then
            table.insert(items, {
              type = "dir",
              path = r.path,
              name = r.name,
              label = "   󰋊  " .. truncate_right(r.name, max_item_text),
            })
          end
        end
      else
        local matches = {}
        local all_dirs = get_recursive_dirs()
        for _, d in ipairs(all_dirs) do
          local n_low = d.name:lower()
          local r_low = d.rel:lower()
          local score = nil
          if n_low == q_low then
            score = 1
          elseif n_low:sub(1, #q_low) == q_low then
            score = 2
          elseif n_low:find(q_low, 1, true) then
            score = 3
          elseif r_low:find(q_low, 1, true) then
            score = 4
          end
          if score then
            table.insert(matches, {
              name = d.name,
              rel = d.rel,
              path = d.path,
              depth = d.depth,
              score = score,
            })
          end
        end

        table.sort(matches, function(a, b)
          if a.score ~= b.score then return a.score < b.score end
          if a.depth ~= b.depth then return a.depth < b.depth end
          return core_utils.minimal_natural_name_less(a.rel, b.rel)
        end)

        local max_show = 40
        for i, m in ipairs(matches) do
          if i > max_show then break end
          table.insert(items, {
            type = "dir",
            path = m.path,
            name = m.name,
            rel = m.rel,
            label = "   󰉋  " .. truncate_left(m.rel .. "/", max_item_text),
          })
        end
      end

      if #items == 0 then
        empty_message = '   No matching folders found for "' .. truncate_right(query, math.max(10, width - 36)) .. '"'
      end
    end

    selected_idx = target_idx or 1
    scroll_top = 1
    draw_view()
  end

  local function on_confirm()
    local item = items[selected_idx]
    if not item then return end

    if item.type == "open_file" and item.path then
      local target = item.path
      close_picker()
      local ed = find_editor_win()
      if not ed or not vim.api.nvim_win_is_valid(ed) then
        vim.cmd("rightbelow vsplit")
        ed = vim.api.nvim_get_current_win()
      else
        vim.api.nvim_set_current_win(ed)
      end
      pcall(vim.cmd, "silent! edit " .. vim.fn.fnameescape(target))
      pcall(vim.cmd, "startinsert")
    elseif item.type == "open_current" or item.type == "dir" then
      local target = item.path
      close_picker()
      M.open_workspace_folder(target)
    elseif item.type == "parent" or item.type == "drives_root" then
      current_dir = item.path
      if sb then sb.clear() end
      render(1)
    end
  end

  local function on_open_immediate()
    local item = items[selected_idx]
    if item and item.type == "open_file" and item.path then
      return on_confirm()
    end
    if item and (item.type == "drives_root" or item.path == DRIVES_VIEW) then
      current_dir = DRIVES_VIEW
      if sb then sb.clear() end
      render(1)
      return
    end
    local target = current_dir
    if item and item.path then
      target = item.path
    end
    if target == DRIVES_VIEW then return end
    close_picker()
    M.open_workspace_folder(target)
  end

  local function on_browse_inside()
    local item = items[selected_idx]
    if not item then return end
    if item.type == "dir" or item.type == "parent" or item.type == "drives_root" then
      current_dir = item.path
      if sb then sb.clear() end
      render(1)
    elseif item.type == "open_current" then
      local target = item.path
      close_picker()
      M.open_workspace_folder(target)
    end
  end

  local function on_go_parent()
    if current_dir == DRIVES_VIEW then return end
    if not is_fs_root(current_dir) then
      local parent = vim.fn.fnamemodify(current_dir, ":h")
      if parent ~= current_dir then
        current_dir = parent
        if sb then sb.clear() end
        render(1)
      end
    elseif is_win_os then
      current_dir = DRIVES_VIEW
      if sb then sb.clear() end
      render(1)
    end
  end

  local function on_toggle_hidden()
    show_hidden = not show_hidden
    render(selected_idx)
  end

  local function move_up()
    if #items == 0 then return end
    selected_idx = selected_idx - 1
    if selected_idx < 1 then selected_idx = #items end
    draw_view()
  end

  local function move_down()
    if #items == 0 then return end
    selected_idx = selected_idx + 1
    if selected_idx > #items then selected_idx = 1 end
    draw_view()
  end

  local function page_up()
    if #items == 0 then return end
    selected_idx = math.max(1, selected_idx - visible_slots)
    draw_view()
  end

  local function page_down()
    if #items == 0 then return end
    selected_idx = math.min(#items, selected_idx + visible_slots)
    draw_view()
  end

  local function on_mouse_click()
    local pos = vim.fn.getmousepos()
    if pos and pos.winid == win and pos.line then
      local end_idx = math.min(#items, scroll_top + visible_slots - 1)
      for i = scroll_top, end_idx do
        if items[i] and items[i].line == pos.line then
          selected_idx = i
          draw_view()
          return
        end
      end
    end
  end

  sb = make_searchbar("", function()
    render(1)
  end)

  bind_searchbar_keys(buf, sb)

  vim.keymap.set({ "n", "i", "s", "v" }, "<Up>", move_up, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "<C-p>", move_up, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "<Down>", move_down, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "<C-n>", move_down, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "<PageUp>", page_up, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "<PageDown>", page_down, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "<ScrollWheelUp>", move_up, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "<ScrollWheelDown>", move_down, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "<ScrollWheelLeft>", "<nop>", { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "<ScrollWheelRight>", "<nop>", { buffer = buf, nowait = true })

  vim.keymap.set({ "n", "i", "s", "v" }, "<Left>", function()
    if sb.pos > 1 then
      sb.move_left()
    else
      on_go_parent()
    end
  end, { buffer = buf, nowait = true })

  vim.keymap.set({ "n", "i", "s", "v" }, "<Right>", function()
    if sb.pos <= #sb.text then
      sb.move_right()
    else
      on_browse_inside()
    end
  end, { buffer = buf, nowait = true })

  vim.keymap.set({ "n", "i", "s", "v" }, "<BS>", function()
    if #sb.text > 0 then
      sb.backspace()
    else
      on_go_parent()
    end
  end, { buffer = buf, nowait = true })

  vim.keymap.set({ "n", "i", "s", "v" }, "<Tab>", on_browse_inside, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "<S-Tab>", on_go_parent, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "<M-.>", on_toggle_hidden, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "<CR>", on_confirm, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "<C-CR>", on_open_immediate, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "<Esc>", close_picker, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "<C-c>", close_picker, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "<LeftMouse>", on_mouse_click, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "<2-LeftMouse>", function()
    on_mouse_click()
    on_confirm()
  end, { buffer = buf, nowait = true })

  safe_autocmd("WinLeave", {
    buffer = buf,
    once = true,
    callback = close_picker,
  })

  render(1)
end


-- =============================================================================
-- MINIMAL HOMESCREEN & WELCOME DASHBOARD (named "minimal")
-- =============================================================================
M.create_new_folder = function()
  vim.ui.input({
    prompt = "Create New Folder (name or path): ",
    default = "",
    completion = "dir",
    }, function(input)
      if input and input:match("%S") then
        local trimmed = vim.trim(input)
        local full_path = trimmed
        if not full_path:match("^/") and not full_path:match("^~") and not full_path:match("^[A-Za-z]:[/\\]") and not full_path:match("^[/\\][/\\]") then
          full_path = ((safe_getcwd and safe_getcwd()) or vim.fn.getcwd()) .. "/" .. full_path
        end
        local expanded = vim.fn.expand(full_path)
        local ok, err = pcall(vim.fn.mkdir, expanded, "p")
        if ok and vim.fn.isdirectory(expanded) == 1 then
          vim.notify("Folder created: " .. vim.fn.fnamemodify(expanded, ":~"), vim.log.levels.INFO)
          M.open_workspace_folder(expanded)
        else
          vim.notify("Failed to create folder: " .. tostring(err or input), vim.log.levels.ERROR)
        end
      end
    end)
end



-- Main parity globals (main assigns these in minimal_pickers.lua:257-258)
_G.make_searchbar = M.make_searchbar
_G.bind_searchbar_keys = M.bind_searchbar_keys

return M
