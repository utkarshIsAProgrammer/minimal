-- =============================================================================
-- MINIMAL KEYBOARD SAFETY, KEYBINDINGS EDITOR & GIT HUNK ACTIONS
-- (extracted from minimal_keys; loaded at the end of minimal_keys)
-- =============================================================================
local map = _G._minimal_keymap
local _fallback_autopairs_setup = _G._minimal_fallback_autopairs_setup

-- =============================================================================
-- EXHAUSTIVE KEYBOARD SAFETY FOR 15.6" LAPTOPS (deferred after first paint)
-- =============================================================================
vim.defer_fn(function()
  local function block_if_unmapped(modes, lhs)
    for _, m in ipairs(modes) do
      local existing = vim.fn.maparg(lhs, m, false, true)
      if not existing or next(existing) == nil then
        map(m, lhs, "<nop>", { desc = "Blocked Unassigned Key", silent = true })
      end
    end
  end

  local all_edit_modes = { "i", "s", "n", "v" }
  if _G.minimal_prefs and _G.minimal_prefs.modalVimMode then
    -- In modal Vim mode, don't block keys; let Neovim/Vim handle them.
    all_edit_modes = {}
  end

  -- 1. Block unassigned Ctrl keys so they never output digraphs, registers, or control characters
  --    (Never touch <C-h>=BS/Replace, <C-i>=Tab, <C-m>=CR, <C-[>=Esc/Unindent, <C-p>=QuickOpen, <C-\>=Split)
  local unassigned_ctrl = {
    "<C-l>", "<C-r>", "<C-t>",
    "<C-^>", "<C-@>",
  }
  for _, k in ipairs(unassigned_ctrl) do
    block_if_unmapped(all_edit_modes, k)
  end
  -- Always block register/null-byte Insert/Select prompts so stray Ctrl+R/Ctrl+@ never swallow <Cmd> feedkeys callbacks
  for _, k in ipairs({ "<C-r>", "<C-^>", "<C-@>" }) do
    block_if_unmapped({ "i", "s" }, k)
  end
  block_if_unmapped({ "s", "n", "v" }, "<C-Space>")
  map("i", "<S-Space>", " ", { desc = "Shift+Space Inserts Space", silent = true })
  map("s", "<S-Space>", "<nop>", { desc = "Blocked Shift+Space in Select", silent = true })

  -- 2. Prevent Insert key from ever entering Replace mode (-- REPLACE --)
  map({ "i", "n", "v", "s" }, "<Insert>", "<cmd>startinsert<cr>", { desc = "Prevent Replace Mode" })
  map({ "i", "n", "v", "s" }, "<S-Insert>", '<cmd>startinsert<cr><C-r><C-o>+', { desc = "Paste from Clipboard" })

  -- 3. Block unassigned F-keys (F1-F12 hardware range, plus F13-F24 some
  -- keyboards emit). Anything already mapped (F2 rename, F11 zen) is kept.
  for i = 1, 24 do
    block_if_unmapped(all_edit_modes, "<F" .. i .. ">")
  end
  for i = 1, 12 do
    block_if_unmapped(all_edit_modes, "<S-F" .. i .. ">")
    block_if_unmapped(all_edit_modes, "<C-F" .. i .. ">")
    block_if_unmapped(all_edit_modes, "<M-F" .. i .. ">")
    block_if_unmapped(all_edit_modes, "<C-S-F" .. i .. ">")
  end

  -- 4. NOTE: the exhaustive modifier+letter/digit/symbol <nop> matrix
  -- (~2,000 global maps) was removed. It bloated Neovim's keymap table,
  -- slowed nvim-cmp's InsertEnter map scan, and cluttered the keybinding
  -- editor, while only guarding against exotic stray chords. Unmapped
  -- modified keys now fall through to Neovim defaults (no-op in normal
  -- mode); the genuinely harmful Insert-mode cases (<C-r>, <C-@>, <C-Space>)
  -- remain blocked above.

  -- 5. Standardize 15.6" Laptop Numpad keys (Both NumLock ON and NumLock OFF)
  local numpad_keys = {
    ["<k0>"] = "0", ["<k1>"] = "1", ["<k2>"] = "2", ["<k3>"] = "3", ["<k4>"] = "4",
    ["<k5>"] = "5", ["<k6>"] = "6", ["<k7>"] = "7", ["<k8>"] = "8", ["<k9>"] = "9",
    ["<kPlus>"] = "+", ["<kMinus>"] = "-", ["<kMultiply>"] = "*", ["<kDivide>"] = "/",
    ["<kPoint>"] = ".", ["<kEnter>"] = "<CR>",
  }
  for k, v in pairs(numpad_keys) do
    map({ "i", "c", "s" }, k, v)
    map("n", k, function()
      vim.cmd("startinsert")
      vim.api.nvim_feedkeys(v, "m", false)
    end)
  end

  -- NumLock OFF navigation keys on full 15.6" keypad
  map({ "i", "n", "s" }, "<kHome>", "<Home>")
  map({ "i", "n", "s" }, "<kEnd>", "<End>")
  map({ "i", "n", "s" }, "<kPageUp>", "<PageUp>")
  map({ "i", "n", "s" }, "<kPageDown>", "<PageDown>")
  map({ "i", "n", "s" }, "<kLeft>", "<Left>")
  map({ "i", "n", "s" }, "<kRight>", "<Right>")
  map({ "i", "n", "s" }, "<kUp>", "<Up>")
  map({ "i", "n", "s" }, "<kDown>", "<Down>")
  map({ "i", "n", "v", "s" }, "<kInsert>", "<cmd>startinsert<cr>")
  map({ "i", "n", "s" }, "<kDel>", "<Del>")
  map({ "i", "n", "v", "s" }, "<kOrigin>", "<nop>")

  -- 6. Neutralize stray hardware and laptop media keys
  local stray_hardware_keys = { "<ScrollLock>", "<Pause>", "<Print>", "<Help>", "<Undo>" }
  for _, hk in ipairs(stray_hardware_keys) do
    map({ "i", "n", "v", "s" }, hk, "<nop>")
  end
end, 200)

-- 7. Smooth Scroll Navigation on Ctrl+Up / Ctrl+Down (mode-safe: never inserts ^O or breaks selection)
map("i", "<C-Up>", "<C-o><C-y>", { desc = "Scroll Viewport Up" })
map("i", "<C-Down>", "<C-o><C-e>", { desc = "Scroll Viewport Down" })
map({ "n", "v" }, "<C-Up>", "<C-y>", { desc = "Scroll Viewport Up" })
map({ "n", "v" }, "<C-Down>", "<C-e>", { desc = "Scroll Viewport Down" })
map("s", "<C-Up>", "<C-g><C-y><C-g>", { desc = "Scroll Viewport Up" })
map("s", "<C-Down>", "<C-g><C-e><C-g>", { desc = "Scroll Viewport Down" })


-- Keyboard Shortcuts command aliases (use the curated Shortcuts Panel from minimal_pickers.lua)
vim.api.nvim_create_user_command("Keybindings", function() if _G.open_keybindings_panel then _G.open_keybindings_panel() end end, {})
vim.api.nvim_create_user_command("MinimalKeybinds", function() if _G.open_keybindings_panel then _G.open_keybindings_panel() end end, {})

-- Apply fallback auto-pairs if nvim-autopairs is unavailable
pcall(_fallback_autopairs_setup)


-- =============================================================================
-- KEYBINDINGS EDITOR (view + rebind + persist + conflicts + reset)
-- =============================================================================
local overrides_file = vim.fn.stdpath("state") .. "/keybind_overrides.json"
_G.keybind_overrides = _G.keybind_overrides or {}

local function load_keybind_overrides()
  local f = io.open(overrides_file, "r")
  if not f then _G.keybind_overrides = {} return end
  local content = f:read("*a")
  f:close()
  local ok, data = pcall(vim.fn.json_decode, content)
  if ok and type(data) == "table" then
    _G.keybind_overrides = data
  else
    _G.keybind_overrides = {}
  end
end

local function save_keybind_overrides()
  pcall(vim.fn.mkdir, vim.fn.fnamemodify(overrides_file, ":p:h"), "p")
  local f = io.open(overrides_file, "w")
  if f then
    f:write(vim.fn.json_encode(_G.keybind_overrides))
    f:close()
  end
end

_G.apply_keybind_overrides = function()
  for _, o in ipairs(_G.keybind_overrides or {}) do
    if o.mode and o.new_lhs and o.rhs then
      pcall(vim.keymap.del, o.mode, o.old_lhs)
      pcall(vim.keymap.set, o.mode, o.new_lhs, o.rhs, { desc = o.desc or "User Override", silent = true })
    end
  end
end

_G.open_keybindings_editor = function()
  load_keybind_overrides()
  local modes = { "n", "i", "v", "x", "s", "o", "t", "c" }
  local entries = {}
  local seen = {}
  for _, m in ipairs(modes) do
    for _, km in ipairs(vim.api.nvim_get_keymap(m)) do
      local desc = km.desc or ""
      local lhs = km.lhs or ""
      local rhs = km.rhs or ""
      if desc ~= "" and lhs ~= "" then
        local key = m .. "\0" .. lhs
        if not seen[key] then
          seen[key] = true
          table.insert(entries, { mode = m, lhs = lhs, rhs = rhs, desc = desc })
        end
      end
    end
  end
  table.sort(entries, function(a, b)
    if a.desc ~= b.desc then return a.desc:lower() < b.desc:lower() end
    if a.mode ~= b.mode then return a.mode < b.mode end
    return a.lhs < b.lhs
  end)

  -- build all_items for the shortcuts-style search
  local all_items = {}
  for _, e in ipairs(entries) do
    local overridden = false
    for _, ov in ipairs(_G.keybind_overrides or {}) do
      if ov.mode == e.mode and ov.new_lhs == e.lhs then overridden = true break end
    end
    table.insert(all_items, { key = e.lhs, desc = e.desc, cat = (overridden and "EDITED" or e.mode:upper()), entry = e, overridden = overridden })
  end

  local buf = vim.api.nvim_create_buf(false, true)
  vim.b[buf].is_picker = true
  vim.bo[buf].buftype = "nofile"
  vim.bo[buf].bufhidden = "wipe"
  vim.bo[buf].undolevels = -1

  local ui = vim.api.nvim_list_uis()[1] or { width = vim.o.columns or 120, height = vim.o.lines or 40 }
  local width = math.min(96, math.max(72, ui.width - 6))
  local height = math.min(24, math.max(10, ui.height - 6))
  local row = math.max(1, math.floor((ui.height - height) / 3))
  local col = math.max(1, math.floor((ui.width - width) / 2))

  local win = vim.api.nvim_open_win(buf, true, {
    relative = "editor",
    row = row,
    col = col,
    width = width,
    height = height,
    style = "minimal",
    border = "rounded",
    title = " Keybindings Editor (Enter/Tab=edit, Ctrl+R=reset) ",
    title_pos = "center",
    zindex = 55,
  })

  vim.cmd("stopinsert")
  vim.wo[win].cursorline = true
  vim.wo[win].wrap = false
  vim.wo[win].sidescrolloff = 0
  vim.wo[win].winhighlight = "Normal:NormalFloat,FloatBorder:FloatBorder"
  if _G.style_minimal_float_win then _G.style_minimal_float_win(win) else pcall(function() vim.wo[win].winblend = 6 end) end
  local sel_bg = (vim.o.background == "light") and "#7aaee8" or "#3e4451"
  pcall(vim.api.nvim_set_hl, 0, "KeybindRowSel", { bg = sel_bg })

  local index_map = {}
  local active_idx = 1
  local last_matches = {}
  local function close_panel()
    pcall(vim.api.nvim_win_close, win, true)
    local ed = nil
    for _, w in ipairs(vim.api.nvim_list_wins()) do
      if vim.api.nvim_win_is_valid(w) and w ~= win then ed = w break end
    end
    if ed then vim.api.nvim_set_current_win(ed) end
    vim.cmd("startinsert")
    _G.clear_active_menu(close_panel)
  end
  _G.register_active_menu(close_panel, win)

  local sb
  local function render()
    if not vim.api.nvim_buf_is_valid(buf) then return end
    local query = sb and sb.get_text() or ""
    local ql = query:lower()
    local lines = {}
    local hl_ops = {}

    local search_line = sb and sb.get_display_line(" ❯ ", "Filter keybindings...") or " ❯ ▏"
    table.insert(lines, search_line)
    table.insert(lines, "")
    table.insert(hl_ops, { group = "FolderPickerSearch", line = 0, s = 0, e = 5 })

    local matches = {}
    for _, it in ipairs(all_items) do
      if ql == "" or it.key:lower():find(ql, 1, true) or it.desc:lower():find(ql, 1, true) or (it.cat and it.cat:lower():find(ql, 1, true)) then
        table.insert(matches, it)
      end
    end

    if active_idx == nil or active_idx < 1 then active_idx = 1 end
    last_matches = matches
    if active_idx > #matches and #matches > 0 then active_idx = #matches end
    local active_entry = (#matches > 0) and matches[active_idx] or nil
    if #matches == 0 then
      table.insert(lines, "   No matching keybindings")
    else
      local inner_w = width - 6
      local key_col_w = 24
      for _, it in ipairs(matches) do
        local key_str = it.key
        if #key_str > key_col_w - 1 then key_str = key_str:sub(1, key_col_w - 1) end
        local cat_str = (it.cat or "")
        if #cat_str > 12 then cat_str = cat_str:sub(1, 12) end
        local desc_max = math.max(12, inner_w - key_col_w - #cat_str - 2)
        local desc_str = it.desc
        if #desc_str > desc_max then desc_str = desc_str:sub(1, desc_max - 2) .. ".." end
        local prefix = (it == active_entry) and "▎ " or "  "
        local left = prefix .. key_str .. string.rep(" ", math.max(1, key_col_w - #key_str)) .. desc_str
        local r_gap = math.max(1, width - 4 - #left - #cat_str)
        local row_line = left .. string.rep(" ", r_gap) .. cat_str
        table.insert(lines, row_line)
        local l_idx = #lines - 1
        table.insert(hl_ops, { group = "KeybindKey", line = l_idx, s = 2, e = 2 + #key_str })
        table.insert(hl_ops, { group = "KeybindDesc", line = l_idx, s = 2 + key_col_w, e = #left })
        table.insert(hl_ops, { group = "Comment", line = l_idx, s = #left + r_gap, e = #row_line })
        if it == active_entry then
          table.insert(hl_ops, { group = "KeybindRowSel", line = l_idx, s = 0, e = #row_line })
        end
        index_map[#lines] = it
      end
    end

    vim.bo[buf].modifiable = true
    vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
    vim.bo[buf].modifiable = false

    for _, op in ipairs(hl_ops) do
      pcall(vim.api.nvim_buf_add_highlight, buf, -1, op.group, op.line, op.s, op.e)
    end

    -- keep cursor on the active entry row so the selection highlight follows
    pcall(function()
      for ln = 1, #lines do
        if index_map[ln] == active_entry then
          vim.api.nvim_win_set_cursor(win, { ln, 0 })
          break
        end
      end
    end)
  end

  if _G.make_searchbar then
    sb = _G.make_searchbar("", function() active_idx = 1; render() end)
  end
  if sb and _G.bind_searchbar_keys then
    _G.bind_searchbar_keys(buf, sb)
  end

  local function get_entry()
    local cursor = vim.api.nvim_win_get_cursor(win)
    return index_map[cursor[1]]
  end

  local function rebind_current()
    local it = get_entry()
    if not it then
      -- move cursor to first entry and retry
      for ln = 1, (vim.api.nvim_buf_line_count(buf)) do
        if index_map[ln] then
          pcall(vim.api.nvim_win_set_cursor, win, { ln, 0 })
          it = get_entry()
          break
        end
      end
    end
    if not it then
      vim.notify("Move cursor to a keybind row first.", vim.log.levels.WARN)
      return
    end
    local e = it.entry

    local parent_win = win
    local win_row = (_G.win_inline_float_row and _G.win_inline_float_row(parent_win))
      or math.max(0, vim.api.nvim_win_get_cursor(parent_win)[1] - 2)

    local buf = vim.api.nvim_create_buf(false, true)
    vim.b[buf].is_renaming = true
    vim.bo[buf].buftype = "nofile"
    vim.bo[buf].bufhidden = "wipe"
    vim.bo[buf].swapfile = false
    vim.bo[buf].modifiable = true
    vim.api.nvim_buf_set_lines(buf, 0, -1, false, { e.lhs })

    local width = math.max(24, #e.lhs + 6)
    local prev_guicursor = vim.o.guicursor
    vim.o.guicursor = (_G.get_default_guicursor and _G.get_default_guicursor()) or prev_guicursor
    local float_win = vim.api.nvim_open_win(buf, true, {
      relative = "win",
      win = parent_win,
      row = win_row,
      col = 1,
      width = width,
      height = 1,
      style = "minimal",
      border = "rounded",
      title = " Rebind ",
      title_pos = "center",
      zindex = 100,
    })

    vim.wo[float_win].winhighlight = "Normal:NormalFloat,FloatBorder:FloatBorder"

    local function commit_rebind()
      local text = vim.trim(vim.api.nvim_buf_get_lines(buf, 0, 1, false)[1] or "")
      vim.o.guicursor = prev_guicursor
      pcall(vim.api.nvim_win_close, float_win, true)
      if parent_win and vim.api.nvim_win_is_valid(parent_win) then
        vim.api.nvim_set_current_win(parent_win)
      end
      if text == "" or text == e.lhs then
        render()
        return
      end
      local existing = vim.fn.maparg(text, e.mode)
      if existing ~= "" then
        local choice = vim.fn.confirm("Key '" .. text .. "' is already used. Replace it?", "&Yes\n&No", 2)
        if choice ~= 1 then render(); return end
      end
      table.insert(_G.keybind_overrides, { mode = e.mode, old_lhs = e.lhs, new_lhs = text, rhs = e.rhs, desc = e.desc })
      save_keybind_overrides()
      pcall(vim.keymap.del, e.mode, e.lhs)
      pcall(vim.keymap.set, e.mode, text, e.rhs, { desc = e.desc, silent = true })
      vim.notify("Updated: " .. e.desc .. " -> " .. text, vim.log.levels.INFO)
      render()
    end

    local function cancel_rebind()
      vim.o.guicursor = prev_guicursor
      pcall(vim.api.nvim_win_close, float_win, true)
      if parent_win and vim.api.nvim_win_is_valid(parent_win) then
        vim.api.nvim_set_current_win(parent_win)
      end
    end

    vim.keymap.set({ "i", "n", "s" }, "<CR>", commit_rebind, { buffer = buf, nowait = true })
    vim.keymap.set({ "i", "n", "s" }, "<Esc>", cancel_rebind, { buffer = buf, nowait = true })

    -- Allow Left/Right/Home/End navigation out of Select mode into Insert mode
    vim.keymap.set("s", "<Left>", function()
      vim.cmd("stopinsert")
      vim.api.nvim_win_set_cursor(float_win, { 1, 0 })
      vim.cmd("startinsert")
    end, { buffer = buf, nowait = true })
    vim.keymap.set("s", "<Home>", function()
      vim.cmd("stopinsert")
      vim.api.nvim_win_set_cursor(float_win, { 1, 0 })
      vim.cmd("startinsert")
    end, { buffer = buf, nowait = true })
    vim.keymap.set("s", "<Right>", function()
      vim.cmd("stopinsert")
      local line = vim.api.nvim_buf_get_lines(buf, 0, 1, false)[1] or ""
      vim.api.nvim_win_set_cursor(float_win, { 1, #line })
      vim.cmd("startinsert!")
    end, { buffer = buf, nowait = true })
    vim.keymap.set("s", "<End>", function()
      vim.cmd("stopinsert")
      local line = vim.api.nvim_buf_get_lines(buf, 0, 1, false)[1] or ""
      vim.api.nvim_win_set_cursor(float_win, { 1, #line })
      vim.cmd("startinsert!")
    end, { buffer = buf, nowait = true })

    -- Close on window/buffer leave (like sidebar rename)
    _G.safe_autocmd({ "BufLeave", "WinLeave" }, {
      buffer = buf,
      once = true,
      callback = function()
        vim.o.guicursor = prev_guicursor
        pcall(vim.api.nvim_win_close, float_win, true)
      end,
    })

    -- Auto-select existing keybind in Select mode so typing immediately replaces it
    vim.cmd("startinsert")
    vim.cmd("normal! 0v$" .. vim.api.nvim_replace_termcodes("<C-g>", true, false, true))
  end

  local function reset_current()
    local it = get_entry()
    if not it then return end
    local e = it.entry
    if not it.overridden then
      vim.notify("This keybind is already default.", vim.log.levels.INFO)
      return
    end
    local new_overrides = {}
    for _, ov in ipairs(_G.keybind_overrides or {}) do
      if ov.mode == e.mode and ov.new_lhs == e.lhs then
        pcall(vim.keymap.del, e.mode, ov.new_lhs)
        if ov.old_lhs and ov.old_lhs ~= "" then
          pcall(vim.keymap.set, ov.mode, ov.old_lhs, ov.rhs, { desc = ov.desc or e.desc, silent = true })
        end
      else
        table.insert(new_overrides, ov)
      end
    end
    _G.keybind_overrides = new_overrides
    save_keybind_overrides()
    vim.notify("Reset: " .. e.desc, vim.log.levels.INFO)
    render()
  end

  -- keymaps
  if sb then
    -- searchbar handles its own input; keep Enter/r for actions
  end
  vim.keymap.set({ "n", "i", "s", "v" }, "<Esc>", close_panel, { buffer = buf, nowait = true, silent = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "<C-c>", close_panel, { buffer = buf, nowait = true, silent = true })
  _G._kb_rebind = rebind_current
  _G._kb_reset = reset_current

vim.api.nvim_create_user_command("ImportKeybindings", function() _G.import_keybindings() end, {})
  -- Navigation (theme-selector style)
  local function move_active(delta)
    if #last_matches == 0 then return end
    active_idx = active_idx + delta
    if active_idx < 1 then active_idx = #last_matches end
    if active_idx > #last_matches then active_idx = 1 end
    render()
  end
  vim.keymap.set({ "n", "i", "s", "v" }, "<Up>", function() move_active(-1) end, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "<Down>", function() move_active(1) end, { buffer = buf, nowait = true })

  vim.keymap.set({ "n", "i", "s", "v" }, "<CR>", function() if _G._kb_rebind then _G._kb_rebind() end end, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "<Tab>", function() if _G._kb_rebind then _G._kb_rebind() end end, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "<2-LeftMouse>", "<Cmd>lua _G._kb_rebind()<CR>", { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "<C-r>", "<Cmd>lua _G._kb_reset()<CR>", { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "<C-S-r>", function()
    _G.keybind_overrides = {}
    save_keybind_overrides()
    vim.notify("All keybind overrides cleared. Restart to restore defaults.", vim.log.levels.INFO)
    render()
  end, { buffer = buf, nowait = true, silent = true })

  render()
end
vim.api.nvim_create_user_command("MinimalKeybindsEditor", function() _G.open_keybindings_editor() end, {})
vim.api.nvim_create_user_command("KeybindingsEditor", function() _G.open_keybindings_editor() end, {})



-- =============================================================================
-- GIT HUNK ACTIONS (via gitsigns) - preview/stage/reset/diff/blame
-- =============================================================================
local function gs() local ok, m = pcall(require, "gitsigns"); return ok and m or nil end

_G.git_preview_hunk = function() local m = gs(); if m then pcall(m.preview_hunk) end end
_G.git_stage_hunk = function() local m = gs(); if m then pcall(m.stage_hunk) end end
_G.git_reset_hunk = function() local m = gs(); if m then pcall(m.reset_hunk) end end
_G.git_diff_this = function() local m = gs(); if m then pcall(m.diffthis) end end
_G.git_blame_line = function() local m = gs(); if m then pcall(m.blame_line, { full = true }) end end
_G.git_next_hunk = function() local m = gs(); if m then pcall(m.next_hunk) end end
_G.git_prev_hunk = function() local m = gs(); if m then pcall(m.prev_hunk) end end

for _, cmd in ipairs({ {"GitPreviewHunk", _G.git_preview_hunk}, {"GitStageHunk", _G.git_stage_hunk}, {"GitResetHunk", _G.git_reset_hunk}, {"GitDiffThis", _G.git_diff_this}, {"GitBlameLine", _G.git_blame_line}, {"GitNextHunk", _G.git_next_hunk}, {"GitPrevHunk", _G.git_prev_hunk} }) do
  vim.api.nvim_create_user_command(cmd[1], function() cmd[2]() end, {})
end

-- Keybinds (VS Code-like-ish)
map("n", "]h", function() _G.git_next_hunk() end, { desc = "Next Git Hunk" })
map("n", "[h", function() _G.git_prev_hunk() end, { desc = "Prev Git Hunk" })
map("n", "gp", function() _G.git_preview_hunk() end, { desc = "Preview Git Hunk" })
map("n", "gs", function() _G.git_stage_hunk() end, { desc = "Stage Git Hunk" })
map("n", "gr", function() _G.git_reset_hunk() end, { desc = "Reset Git Hunk" })

-- =============================================================================
-- MARKDOWN BASICS
-- =============================================================================

_G.markdown_toggle_checkbox = function()
  local line = vim.api.nvim_get_current_line()
  local row = vim.api.nvim_win_get_cursor(0)[1]
  if line:match("%[ %]") then
    line = line:gsub("%[ %]", "[x]")
  elseif line:match("%[x%]") then
    line = line:gsub("%[x%]", "[ ]")
  else
    -- Add checkbox at start of line
    line = "- [ ] " .. line:gsub("^%s*[-*+]%s*", "")
  end
  vim.api.nvim_set_current_line(line)
  vim.api.nvim_win_set_cursor(0, { row, 0 })
end

_G.markdown_open_link = function()
  local line = vim.api.nvim_get_current_line()
  local col = vim.api.nvim_win_get_cursor(0)[2]
  -- Find URL under cursor
  local before = line:sub(1, col)
  local after = line:sub(col + 1)
  local url = before:match("(%S+)$") .. after:match("^(%S+)")
  url = url:match("%[(.-)%]") or url:match("%(.-%)") or url:match("https?://%S+")
  if url and url:match("^https?://") then
    vim.fn.system("xdg-open " .. vim.fn.shellescape(url) .. " >/dev/null 2>&1 &")
  else
    vim.notify("No URL under cursor", vim.log.levels.WARN)
  end
end

_G.markdown_toggle_bold = function()
  local mode = vim.fn.mode()
  if mode == "v" or mode == "V" or mode == "\22" then
    vim.api.nvim_feedkeys('c**<C-r>"**', "n", false)
  else
    local line = vim.api.nvim_get_current_line()
    local row, col = unpack(vim.api.nvim_win_get_cursor(0))
    local before = line:sub(1, col)
    local after = line:sub(col + 1)
    vim.api.nvim_set_current_line(before .. "**" .. after)
    vim.api.nvim_win_set_cursor(0, { row, col + 2 })
  end
end

_G.markdown_toggle_italic = function()
  local mode = vim.fn.mode()
  if mode == "v" or mode == "V" or mode == "\22" then
    vim.api.nvim_feedkeys('c*<C-r>"*', "n", false)
  else
    local line = vim.api.nvim_get_current_line()
    local row, col = unpack(vim.api.nvim_win_get_cursor(0))
    local before = line:sub(1, col)
    local after = line:sub(col + 1)
    vim.api.nvim_set_current_line(before .. "*" .. after)
    vim.api.nvim_win_set_cursor(0, { row, col + 1 })
  end
end

_G.markdown_wrap_code = function()
  local mode = vim.fn.mode()
  if mode == "v" or mode == "V" or mode == "\22" then
    vim.api.nvim_feedkeys('c`<C-r>"`', "n", false)
  else
    local line = vim.api.nvim_get_current_line()
    local row, col = unpack(vim.api.nvim_win_get_cursor(0))
    local before = line:sub(1, col)
    local after = line:sub(col + 1)
    vim.api.nvim_set_current_line(before .. "`" .. after)
    vim.api.nvim_win_set_cursor(0, { row, col + 1 })
  end
end

_G.markdown_wrap_link = function()
  local mode = vim.fn.mode()
  if mode == "v" or mode == "V" or mode == "\22" then
    vim.api.nvim_feedkeys('c[<C-r>"]()', "n", false)
    vim.api.nvim_feedkeys("F)i", "n", false)
  else
    local line = vim.api.nvim_get_current_line()
    local row, col = unpack(vim.api.nvim_win_get_cursor(0))
    local before = line:sub(1, col)
    local after = line:sub(col + 1)
    vim.api.nvim_set_current_line(before .. "[]()" .. after)
    vim.api.nvim_win_set_cursor(0, { row, col + 1 })
  end
end

-- Markdown keymaps (Alt+X checkbox, Alt+O/gx open link, Alt+B bold, Alt+I italic, Alt+E code, Alt+L link)
map({ "i", "n", "v", "s" }, "<M-x>", function() _G.markdown_toggle_checkbox() end, { desc = "Markdown: Toggle Checkbox" })
map({ "i", "n", "v", "s" }, "<M-o>", function() _G.markdown_open_link() end, { desc = "Markdown: Open Link" })
map("n", "gx", function() _G.markdown_open_link() end, { desc = "Open Link Under Cursor" })
map({ "i", "n", "v", "s" }, "<M-b>", function() _G.markdown_toggle_bold() end, { desc = "Markdown: Toggle Bold" })
map({ "i", "n", "v", "s" }, "<M-i>", function() _G.markdown_toggle_italic() end, { desc = "Markdown: Toggle Italic" })
map({ "i", "n", "v", "s" }, "<M-e>", function() _G.markdown_wrap_code() end, { desc = "Markdown: Wrap as Code" })
map({ "i", "n", "v", "s" }, "<M-l>", function() _G.markdown_wrap_link() end, { desc = "Markdown: Wrap as Link" })


-- TEST RUNNER (run nearest test in terminal)
_G.run_nearest_test = function()
  if _G.minimal_prefs and _G.minimal_prefs.testRunner == false then
    vim.notify("Test runner disabled in Settings", vim.log.levels.WARN)
    return
  end
  local file = vim.api.nvim_buf_get_name(0)
  if file == "" then vim.notify("No file", vim.log.levels.WARN) return end
  local ft = vim.bo.filetype
  local cmd = nil
  local name = vim.fn.expand("<cword>")
  if ft == "python" then
    cmd = "pytest " .. vim.fn.shellescape(file) .. " -k " .. vim.fn.shellescape(name) .. " -q"
  elseif ft == "javascript" or ft == "typescript" or ft == "javascriptreact" or ft == "typescriptreact" then
    cmd = "npx jest " .. vim.fn.shellescape(file) .. " -t " .. vim.fn.shellescape(name)
  elseif ft == "go" then
    cmd = "go test -run " .. vim.fn.shellescape(name) .. " -v ./..."
  else
    vim.notify("No test runner for filetype: " .. ft, vim.log.levels.WARN)
    return
  end
  vim.cmd("botright 12split | terminal " .. cmd)
end
vim.api.nvim_create_user_command("RunNearestTest", function() _G.run_nearest_test() end, {})
map("n", "<leader>tn", function() _G.run_nearest_test() end, { desc = "Run Nearest Test" })

-- Inline test runner: runs synchronously and shows results in a float
_G.run_nearest_test_inline = function()
  if _G.minimal_prefs and _G.minimal_prefs.testRunner == false then
    vim.notify("Test runner disabled in Settings", vim.log.levels.WARN)
    return
  end
  local file = vim.api.nvim_buf_get_name(0)
  if file == "" then vim.notify("No file", vim.log.levels.WARN) return end
  local ft = vim.bo.filetype
  local cmd = nil
  local name = vim.fn.expand("<cword>")
  if ft == "python" then
    cmd = "pytest " .. vim.fn.shellescape(file) .. " -k " .. vim.fn.shellescape(name) .. " -q 2>&1"
  elseif ft == "javascript" or ft == "typescript" or ft == "javascriptreact" or ft == "typescriptreact" then
    cmd = "npx jest " .. vim.fn.shellescape(file) .. " -t " .. vim.fn.shellescape(name) .. " 2>&1"
  elseif ft == "go" then
    cmd = "go test -run " .. vim.fn.shellescape(name) .. " -v ./... 2>&1"
  else
    vim.notify("No test runner for filetype: " .. ft, vim.log.levels.WARN)
    return
  end
  vim.notify("Running tests...", vim.log.levels.INFO)
  local output = vim.fn.system(cmd)
  local lines = vim.split(output, "\n")
  local buf = vim.api.nvim_create_buf(false, true)
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
  vim.bo[buf].modifiable = false
  vim.bo[buf].buftype = "nofile"
  local width = math.min(120, vim.o.columns - 4)
  local height = math.min(#lines + 2, math.floor(vim.o.lines * 0.6))
  local win = vim.api.nvim_open_win(buf, true, {
    relative = "editor",
    width = width,
    height = height,
    col = math.floor((vim.o.columns - width) / 2),
    row = math.floor((vim.o.lines - height) / 2),
    style = "minimal",
    border = "rounded",
    title = " Test Results ",
    title_pos = "center",
  })
  -- color pass/fail
  for i, l in ipairs(lines) do
    if l:match("PASSED") or l:match("passed") or l:match("ok$") or l:match("✓") then
      vim.api.nvim_buf_add_highlight(buf, -1, "DiagnosticOk", i-1, 0, -1)
    elseif l:match("FAILED") or l:match("failed") or l:match("FAIL") then
      vim.api.nvim_buf_add_highlight(buf, -1, "DiagnosticError", i-1, 0, -1)
    end
  end
  vim.keymap.set("n", "q", function() vim.api.nvim_win_close(win, true) end, { buffer = buf, nowait = true })
  vim.keymap.set("n", "<Esc>", function() vim.api.nvim_win_close(win, true) end, { buffer = buf, nowait = true })
end
vim.api.nvim_create_user_command("RunNearestTestInline", function() _G.run_nearest_test_inline() end, {})
map("n", "<leader>tN", function() _G.run_nearest_test_inline() end, { desc = "Run Nearest Test (inline)" })

-- New feature keybinds
map("n", "<leader>kk", function() if _G.open_keybindings_editor then _G.open_keybindings_editor() end end, { desc = "Keybindings Editor" })
map("n", "<leader>sn", function() if _G.snippet_new then _G.snippet_new() end end, { desc = "Snippet: New" })
map("n", "<leader>sp", function() if _G.snippet_picker then _G.snippet_picker() end end, { desc = "Snippet: Picker" })
map("n", "<leader>se", function() if _G.snippet_edit then _G.snippet_edit() end end, { desc = "Snippet: Edit" })
map("n", "<leader>on", function() if _G.minimal_onboard then _G.minimal_onboard() end end, { desc = "Onboarding" })
map("n", "<leader>wa", function() if _G.workspace_add then _G.workspace_add() end end, { desc = "Workspace: Add Folder" })
map("n", "<leader>ws", function() if _G.workspace_switch then _G.workspace_switch() end end, { desc = "Workspace: Switch" })
map("n", "<leader>wl", function() if _G.workspace_list then _G.workspace_list() end end, { desc = "Workspace: List" })
map("n", "<leader>ek", function() if _G.export_keybindings then _G.export_keybindings() end end, { desc = "Export Keybindings" })
map("n", "<leader>ik", function() if _G.import_keybindings then _G.import_keybindings() end end, { desc = "Import Keybindings" })
map("n", "<leader>gd", function() if _G.git_diff_this then _G.git_diff_this() end end, { desc = "Git: Diff This (split)" })



-- DAP (Debug Adapter Protocol) - lazy keybinds (dap loaded in chrome deferred)
local function _dap() if not _G.dap_available and _G.ensure_dap then pcall(_G.ensure_dap) end return _G.dap end
map("n", "<F5>", function() local d=_dap(); if d then d.continue() else vim.notify("DAP not ready",vim.log.levels.WARN) end end, { desc = "DAP Continue" })
map("n", "<F10>", function() local d=_dap(); if d then d.step_over() end end, { desc = "DAP Step Over" })
map("n", "<leader>di", function() local d=_dap(); if d then d.step_into() end end, { desc = "DAP Step Into" })
map("n", "<S-F11>", function() local d=_dap(); if d then d.step_out() end end, { desc = "DAP Step Out" })
map("n", "<leader>db", function() local d=_dap(); if d then d.toggle_breakpoint() end end, { desc = "DAP Toggle Breakpoint" })
map("n", "<leader>dB", function() if _G.dap_conditional_breakpoint then _G.dap_conditional_breakpoint() end end, { desc = "DAP Conditional Breakpoint" })
map("n", "<leader>dL", function() if _G.dap_logpoint then _G.dap_logpoint() end end, { desc = "DAP Logpoint" })
map("n", "<leader>dr", function() local d=_dap(); if d then d.run_last() end end, { desc = "DAP Run Last" })
map("n", "<leader>du", function() if _G.dapui then _G.dapui.toggle() end end, { desc = "DAP UI Toggle" })

vim.api.nvim_create_user_command("DapStatus", function()
  if _G.dap_available then
    vim.notify("nvim-dap is available", vim.log.levels.INFO)
  else
    vim.notify("nvim-dap not installed. Install nvim-dap + nvim-dap-ui for debugging.", vim.log.levels.WARN)
  end
end, {})


-- Export / Import keybind overrides (VS Code parity)
_G.export_keybindings = function()
  local path = vim.fn.input("Export path: ", vim.fn.getcwd() .. "/keybindings.json", "file")
  if path == "" then return end
  local ok = pcall(function()
    local f = io.open(path, "w")
    f:write(vim.fn.json_encode(_G.keybind_overrides or {}))
    f:close()
  end)
  if ok then vim.notify("Exported keybindings to " .. path, vim.log.levels.INFO)
  else vim.notify("Export failed", vim.log.levels.ERROR) end
end

_G.import_keybindings = function()
  local path = vim.fn.input("Import path: ", vim.fn.getcwd() .. "/keybindings.json", "file")
  if path == "" or vim.fn.filereadable(path) ~= 1 then vim.notify("File not found", vim.log.levels.WARN) return end
  local ok, data = pcall(vim.fn.json_decode, table.concat(vim.fn.readfile(path), "\n"))
  if not ok or type(data) ~= "table" then vim.notify("Invalid JSON", vim.log.levels.ERROR) return end
  _G.keybind_overrides = data
  save_keybind_overrides()
  if _G.apply_keybind_overrides then pcall(_G.apply_keybind_overrides) end
  vim.notify("Imported " .. #data .. " keybinding overrides", vim.log.levels.INFO)
end
vim.api.nvim_create_user_command("ExportKeybindings", function() _G.export_keybindings() end, {})

-- Snippet Manager (VS Code-style snippets)
local snippets_dir = vim.fn.stdpath("config") .. "/snippets"
vim.fn.mkdir(snippets_dir, "p")

_G.snippet_file_for_ft = function(ft)
  ft = ft or vim.bo.filetype
  if ft == "" then ft = "global" end
  return snippets_dir .. "/" .. ft .. ".json"
end

_G.snippets_list = function()
  local ft = vim.bo.filetype
  local files = { snippets_dir .. "/" .. ft .. ".json", snippets_dir .. "/global.json" }
  local out = {}
  for _, f in ipairs(files) do
    if vim.fn.filereadable(f) == 1 then
      local ok, data = pcall(vim.fn.json_decode, table.concat(vim.fn.readfile(f), "\n"))
      if ok and type(data) == "table" then
        for name, info in pairs(data) do
          table.insert(out, { name = name, prefix = (type(info) == "table" and info.prefix) or name, file = f })
        end
      end
    end
  end
  return out
end

_G.snippet_new = function()
  local prefix = vim.fn.input("Snippet prefix (trigger): ")
  if prefix == "" then return end
  local body = vim.fn.input("Snippet body (use $1, $2 for tab stops): ")
  if body == "" then return end
  local desc = vim.fn.input("Description (optional): ")
  local f = _G.snippet_file_for_ft()
  local data = {}
  if vim.fn.filereadable(f) == 1 then
    local ok, d = pcall(vim.fn.json_decode, table.concat(vim.fn.readfile(f), "\n"))
    if ok and type(d) == "table" then data = d end
  end
  data[prefix] = { prefix = prefix, body = { body }, description = desc }
  local okw = pcall(function()
    local fh = io.open(f, "w")
    fh:write(vim.fn.json_encode(data))
    fh:close()
  end)
  if okw then vim.notify("Snippet '" .. prefix .. "' saved", vim.log.levels.INFO)
  else vim.notify("Failed to save snippet", vim.log.levels.ERROR) end
end

_G.snippet_edit = function()
  local f = _G.snippet_file_for_ft()
  if vim.fn.filereadable(f) ~= 1 then
    vim.fn.writefile({ "{}" }, f)
  end
  vim.cmd("edit " .. vim.fn.fnameescape(f))
end

_G.snippet_picker = function()
  local items = _G.snippets_list()
  if #items == 0 then vim.notify("No snippets", vim.log.levels.INFO) return end
  vim.ui.select(items, {
    prompt = "Snippets:",
    format_item = function(it) return it.prefix .. "  (" .. it.name .. ")" end,
  }, function(choice)
    if not choice then return end
    -- insert snippet body
    local ok, data = pcall(vim.fn.json_decode, table.concat(vim.fn.readfile(choice.file), "\n"))
    if not ok or type(data) ~= "table" then return end
    local info = data[choice.name]
    if not info then return end
    local body = info.body
    if type(body) == "table" then body = table.concat(body, "\n") end
    -- Expand with tab stops via Neovim built-in snippet engine (VS Code format)
    local ok_snip = pcall(vim.snippet.expand, body)
    if not ok_snip then
      local row, col = unpack(vim.api.nvim_win_get_cursor(0))
      local lines = vim.split(body, "\n")
      vim.api.nvim_put(lines, "c", true, true)
    end
  end)
end

vim.api.nvim_create_user_command("SnippetNew", function() _G.snippet_new() end, {})
vim.api.nvim_create_user_command("SnippetEdit", function() _G.snippet_edit() end, {})
vim.api.nvim_create_user_command("Snippets", function() _G.snippet_picker() end, {})

-- Onboarding wizard (first-run / auto-detect tooling)
_G.minimal_onboard = function()
  local tools = {
    { "node", "Node.js (JS/TS LSP)" },
    { "python3", "Python (pyright/pylsp)" },
    { "go", "Go (gopls)" },
    { "rustc", "Rust (rust-analyzer)" },
    { "gcc", "C/C++ (clangd)" },
    { "clangd", "clangd LSP" },
    { "pyright", "pyright LSP" },
    { "gopls", "gopls LSP" },
    { "rust-analyzer", "rust-analyzer LSP" },
    { "lua-language-server", "lua-language-server" },
    { "prettier", "Prettier formatter" },
    { "black", "Black formatter" },
    { "stylua", "StyLua formatter" },
    { "gofmt", "gofmt" },
    { "git", "Git" },
  }
  local lines = { "Minimal Onboarding — tooling detection", "========================================", "" }
  for _, t in ipairs(tools) do
    local found = vim.fn.executable(t[1]) == 1
    table.insert(lines, (found and "  [OK]   " or "  [MISS] ") .. t[1] .. "  — " .. t[2])
  end
  table.insert(lines, "")
  table.insert(lines, "Tip: install missing LSPs/formatters via your package manager, then restart.")
  table.insert(lines, "Settings: :Settings  |  Keybindings: :KeybindingsEditor  |  Themes: :ThemePicker")
  local buf = vim.api.nvim_create_buf(false, true)
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
  local pad = 2
  local content_width = 0
  for _, l in ipairs(lines) do
    local w = vim.fn.strdisplaywidth(l)
    if w > content_width then content_width = w end
  end
  local width = math.max(84, math.min(content_width + pad * 2, vim.o.columns - 6))
  local height = math.min(#lines + 2, vim.o.lines - 4)
  local padded = {}
  for _, l in ipairs(lines) do
    local w = vim.fn.strdisplaywidth(l)
    local right = math.max(pad, width - pad - w)
    table.insert(padded, string.rep(" ", pad) .. l .. string.rep(" ", right))
  end
  vim.bo[buf].modifiable = true
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, padded)
  vim.bo[buf].modifiable = false
  local win = vim.api.nvim_open_win(buf, true, {
    relative = "editor", width = width, height = height,
    col = math.floor((vim.o.columns - width) / 2), row = math.floor((vim.o.lines - height) / 2),
    style = "minimal", border = "rounded", title = " Onboarding ", title_pos = "center",
  })
  vim.keymap.set("n", "q", function() vim.api.nvim_win_close(win, true) end, { buffer = buf, nowait = true })
  vim.keymap.set("n", "<Esc>", function() vim.api.nvim_win_close(win, true) end, { buffer = buf, nowait = true })
end
vim.api.nvim_create_user_command("MinimalOnboard", function() _G.minimal_onboard() end, {})
vim.api.nvim_create_user_command("Onboard", function() _G.minimal_onboard() end, {})

-- Multi-root workspaces (VS Code parity)
local workspace_state_file = vim.fn.stdpath("state") .. "/minimal_workspaces.json"
_G.workspace_folders = _G.workspace_folders or {}
local function load_workspaces()
  local f = io.open(workspace_state_file, "r")
  if not f then return end
  local data = f:read("*a"); f:close()
  local ok, decoded = pcall(vim.fn.json_decode, data)
  if ok and type(decoded) == "table" then _G.workspace_folders = decoded end
end
local function save_workspaces()
  local f = io.open(workspace_state_file, "w")
  if f then f:write(vim.fn.json_encode(_G.workspace_folders)); f:close() end
end
load_workspaces()

_G.workspace_add = function(path)
  path = path or vim.fn.input("Add folder: ", vim.fn.getcwd(), "dir")
  if path == "" then return end
  path = _G.normalize_dir_path and _G.normalize_dir_path(path) or vim.fn.fnamemodify(path, ":p"):gsub("/+$", "")
  for _, f in ipairs(_G.workspace_folders) do if f == path then vim.notify("Already in workspace", vim.log.levels.INFO) return end end
  table.insert(_G.workspace_folders, path)
  save_workspaces()
  vim.notify("Added workspace folder: " .. path, vim.log.levels.INFO)
end
_G.workspace_remove = function()
  if #_G.workspace_folders == 0 then vim.notify("No workspace folders", vim.log.levels.INFO) return end
  vim.ui.select(_G.workspace_folders, { prompt = "Remove folder:" }, function(choice)
    if not choice then return end
    local new = {}
    for _, f in ipairs(_G.workspace_folders) do if f ~= choice then table.insert(new, f) end end
    _G.workspace_folders = new
    save_workspaces()
    vim.notify("Removed: " .. choice, vim.log.levels.INFO)
  end)
end
_G.workspace_list = function()
  if #_G.workspace_folders == 0 then
    vim.notify("Workspace folders: (none) — using cwd: " .. vim.fn.getcwd(), vim.log.levels.INFO)
    return
  end
  local lines = { "Workspace folders:" }
  for i, f in ipairs(_G.workspace_folders) do table.insert(lines, "  " .. i .. ". " .. f) end
  vim.notify(table.concat(lines, "\n"), vim.log.levels.INFO)
end
_G.workspace_switch = function()
  if #_G.workspace_folders == 0 then _G.workspace_add() return end
  vim.ui.select(_G.workspace_folders, { prompt = "Switch root:" }, function(choice)
    if not choice then return end
    vim.cmd("cd " .. vim.fn.fnameescape(choice))
    vim.notify("cwd: " .. choice, vim.log.levels.INFO)
  end)
end
vim.api.nvim_create_user_command("WorkspaceAdd", function(opts) _G.workspace_add(opts.args ~= "" and opts.args or nil) end, { nargs = "?" })
vim.api.nvim_create_user_command("WorkspaceRemove", function() _G.workspace_remove() end, {})
vim.api.nvim_create_user_command("WorkspaceList", function() _G.workspace_list() end, {})
vim.api.nvim_create_user_command("WorkspaceSwitch", function() _G.workspace_switch() end, {})

-- List Alt-based shortcuts (useful when disabling Alt keybinds)
_G.list_alt_shortcuts = function()
  local items = {
    { "Alt+Up/Down", "Move line up/down", "Alt+Up/Down (no direct fallback; use :MoveLine or Leader)" },
    { "Shift+Alt+Up/Down", "Duplicate line", "Ctrl+Shift+D / :DuplicateLine" },
    { "Alt+Left/Right", "Resize sidebar/terminal", "Ctrl+K Ctrl+O / settings" },
    { "Alt+Click", "Add/remove cursor", "Ctrl+Click" },
    { "Alt+-", "Jump back", "Ctrl+O" },
    { "Alt+1..9", "Jump to tab", "Ctrl+Tab / :BufferLineGoToBuffer" },
    { "Alt+Shift+Left/Right", "Reorder tab", "Ctrl+Shift+PageUp/Down" },
    { "Alt+M", "Markdown outline", "Ctrl+Shift+O" },
    { "Alt+P", "Markdown preview", "Ctrl+K Ctrl+V" },
    { "Alt+X", "Toggle checkbox", ":MdToggleCheckbox" },
    { "Alt+B/I", "Bold/Italic", ":MdBold / :MdItalic" },
    { "Alt+E/L", "Wrap as code/link", ":MdCode / :MdLink" },
    { "Alt+O / gx", "Open link", "gx" },
    { "Alt+N T", "New terminal tab", ":TerminalNew" },
    { "Shift+Alt+K", "Kill terminal tab", ":TerminalKill" },
    { "Alt+Arrows", "Resize terminal drawer", "Alt+Arrows disabled; use mouse" },
    { "Alt+Enter", "Quick fix", "Ctrl+." },
    { "Alt+;", "Toggle modal Vim", ":ModalVimToggle" },
    { "Alt+C / Ctrl+Shift+C", "Color picker", "Ctrl+Shift+C" },
  }
  local buf = vim.api.nvim_create_buf(false, true)
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, { "Alt-based shortcuts (sacrificed when disabled):", "================================================", "" } )
  for _, it in ipairs(items) do
    vim.api.nvim_buf_set_lines(buf, -1, -1, false, { string.format("  %-22s %-26s -> %s", it[1], it[2], it[3]) })
  end
  vim.api.nvim_buf_set_lines(buf, -1, -1, false, { "", "Fallbacks: Ctrl+Shift+P (command palette), Ctrl+P (shortcuts), Leader+* keys." })
  vim.bo[buf].modifiable = false
  local width = 92
  local height = math.min(#items + 6, vim.o.lines - 4)
  local win = vim.api.nvim_open_win(buf, true, { relative="editor", width=width, height=height,
    col=math.floor((vim.o.columns-width)/2), row=math.floor((vim.o.lines-height)/2),
    style="minimal", border="rounded", title=" Alt Shortcuts ", title_pos="center", zindex=100 })
  vim.keymap.set("n", "q", function() vim.api.nvim_win_close(win, true) end, { buffer=buf, nowait=true })
  vim.keymap.set("n", "<Esc>", function() vim.api.nvim_win_close(win, true) end, { buffer=buf, nowait=true })
end
vim.api.nvim_create_user_command("AltShortcuts", function() _G.list_alt_shortcuts() end, {})
vim.api.nvim_create_user_command("OpenSettingsJson", function() if _G.open_settings_json then _G.open_settings_json() end end, {})

-- Enforce workbench.disableAltShortcuts: drop any remaining global Alt maps
-- registered outside the map() helper (direct vim.keymap.set calls).
if _G.minimal_prefs and _G.minimal_prefs.disableAltShortcuts then
  for _, mode in ipairs({ "n", "i", "v", "s", "x", "o", "t", "c" }) do
    for _, m in ipairs(vim.api.nvim_get_keymap(mode)) do
      if m.lhs:lower():find("<[ma]-") then
        pcall(vim.keymap.del, mode, m.lhs)
      end
    end
  end
end
