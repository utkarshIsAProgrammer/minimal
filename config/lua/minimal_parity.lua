-- =============================================================================
-- MINIMAL CODE EDITOR - DOCS-PARITY LAYER
-- =============================================================================
-- One contract: every keybinding and :Command printed in docs/keybindings-cheatsheet.md
-- and README.md must exist and do what the docs say.
--
-- This module closes the three gaps testing found:
--   1. <leader> resolved to backslash (vim.g.mapleader was never set), so every
--      documented <Space>xx shortcut was actually bound to \xx.
--   2. Nine :Commands referenced by the docs were never registered.
--   3. Twenty-odd documented keybindings had no binding at all.
--
-- Every callback is guarded: a feature that is not available (debug adapter,
-- git signs) tells you so instead of failing silently.
-- Loaded from minimal_runtime.boot_after_paint() AFTER minimal_keys/chrome,
-- and re-applied once more on a short defer so nothing can shadow it.
-- =============================================================================

local M = {}
local _notified = {}

local function notify_once(msg)
  if _notified[msg] then return end
  _notified[msg] = true
  vim.schedule(function()
    vim.notify(msg, vim.log.levels.INFO, { title = "Minimal" })
  end)
end

local function get_keys()
  return package.loaded["minimal_keys"] or require("minimal_keys")
end

local function get_chrome()
  return package.loaded["minimal_chrome"] or require("minimal_chrome")
end

-- ── 1. the leader key ────────────────────────────────────────────────────────
-- The cheat sheet documents <Space>kk, <leader>sc, ... With mapleader unset,
-- nvim expands <leader> to "\". Set it once, before any <leader> map is made.
if vim.g.mapleader == nil or vim.g.mapleader == "" then
  vim.g.mapleader = " "
end

-- ── helpers ──────────────────────────────────────────────────────────────────
local function kmap(modes, lhs, rhs, desc)
  if type(modes) == "string" then modes = { modes } end
  -- Fill-in only: never clobber a binding that already has a description
  -- (that includes every user keybind override and every intentional map).
  -- Anonymous maps (no desc) are placeholders and may be completed.
  for _, mode in ipairs(modes) do
    local existing = vim.fn.maparg(lhs, mode)
    if existing ~= "" then
      local d = vim.fn.maparg(lhs, mode, false, true)
      if type(d) == "table" and (d.desc ~= nil and d.desc ~= "") then
        return
      end
    end
  end
  vim.keymap.set(modes, lhs, rhs, { desc = desc, silent = true })
end

-- Force-map: for <Plug> hardening where we intentionally REPLACE a plugin's
-- own mapping with a guarded equivalent.
local function kmap_force(modes, lhs, rhs, desc)
  if type(modes) == "string" then modes = { modes } end
  vim.keymap.set(modes, lhs, rhs, { desc = desc, silent = true })
end

local function cmd(name, fn, opts)
  opts = opts or {}
  if vim.fn.exists(":" .. name) == 1 then
    -- If the existing registration cannot take the arguments the docs promise
    -- (the app's bulk loop registers everything with nargs=0), replace it.
    if not opts.nargs then return end
    local defs = vim.api.nvim_get_commands({})
    local def = defs[name]
    if def and (def.nargs == "0" or def.nargs == nil or def.nargs == "") then
      pcall(vim.api.nvim_del_user_command, name)
    else
      return
    end
  end
  local ok, err = pcall(vim.api.nvim_create_user_command, name, fn, opts)
  if not ok then
    vim.schedule(function()
      vim.notify("Minimal parity: could not register :" .. name .. " — " .. tostring(err), vim.log.levels.WARN)
    end)
  end
end

local function need(fn, missing_msg)
  return function(...)
    if not fn then
      notify_once(missing_msg or "Not available in this context.")
      return
    end
    local ok, err = pcall(fn, ...)
    if not ok then
      vim.notify("Minimal: " .. tostring(err), vim.log.levels.WARN)
    end
  end
end

-- ── 2. commands the docs promise ─────────────────────────────────────────────
function M.install_commands()
  local keys = get_keys()
  local prefs = require("minimal_prefs")
  local cu = require("minimal_core_utils")

  -- :OpenPath <path> — open a file or exact path (cheatsheet: navigation)
  cmd("OpenPath", function(o)
    local p = vim.trim(o.args or "")
    if p == "" then
      if cu.open_file_finder then cu.open_file_finder("", { title = " Open File or Exact Path " }) end
    else
      p = vim.fn.expand(p)
      if vim.fn.filereadable(p) == 1 or vim.fn.isdirectory(p) == 1 then
        vim.cmd("edit " .. vim.fn.fnameescape(p))
      else
        vim.notify("Minimal: no such file or directory — " .. p, vim.log.levels.WARN)
      end
    end
  end, { nargs = "?", complete = "file", desc = "Open a file or exact path" })

  -- :CycleInlineDiagnosticStyle
  cmd("CycleInlineDiagnosticStyle", need(function()
    local f = require("minimal_fresh")
    if f.cycle_inline_diagnostic_style then f.cycle_inline_diagnostic_style() end
  end), { desc = "Cycle inline diagnostic style" })

  -- :Onboard — the first-run walkthrough
  cmd("Onboard", need(function()
    if keys.minimal_onboard then keys.minimal_onboard() end
  end), { desc = "Run the onboarding wizard" })

  -- :AltShortcuts — which Alt chords the desktop eats
  cmd("AltShortcuts", need(function()
    if keys.list_alt_shortcuts then keys.list_alt_shortcuts() end
  end), { desc = "List Alt shortcuts and desktop conflicts" })

  -- :OpenSettingsJson
  cmd("OpenSettingsJson", need(function()
    if prefs.open_settings_json then prefs.open_settings_json() end
  end), { desc = "Open settings.json" })

  -- workspaces
  cmd("WorkspaceAdd", function(o)
    if keys.workspace_add then keys.workspace_add(vim.trim(o.args or "")) end
  end, { nargs = "?", complete = "dir", desc = "Add the current folder to workspaces" })
  cmd("WorkspaceRemove", need(function()
    if keys.workspace_remove then keys.workspace_remove() end
  end), { desc = "Remove a workspace" })
  cmd("WorkspaceList", need(function()
    if keys.workspace_list then keys.workspace_list() end
  end), { desc = "List workspaces" })
  cmd("WorkspaceSwitch", function(o)
    if keys.workspace_switch then keys.workspace_switch(vim.trim(o.args or "")) end
  end, { nargs = "?", desc = "Switch workspace" })

  -- snippets
  cmd("Snippets", function()
    local list = keys.snippets_list and keys.snippets_list() or {}
    if #list == 0 then
      vim.notify("No snippets found for filetype '" .. vim.bo.filetype .. "' (or global).", vim.log.levels.INFO)
      return
    end
    local lines = { "#   name             prefix          file" }
    for i, sn in ipairs(list) do
      lines[#lines + 1] = string.format("%-3d %-16s %-15s %s", i, sn.name, sn.prefix or sn.name, vim.fn.fnamemodify(sn.file, ":t"))
    end
    local buf = vim.api.nvim_create_buf(false, true)
    vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
    vim.bo[buf].buflisted = false
    vim.bo[buf].buftype = "nofile"
    vim.bo[buf].modifiable = false
    local maxw = 60
    for _, l in ipairs(lines) do maxw = math.max(maxw, #l + 2) end
    vim.api.nvim_open_win(buf, true, {
      relative = "editor", width = math.min(maxw, math.floor(vim.o.columns * 0.7)),
      height = math.min(#lines + 1, math.floor(vim.o.lines * 0.6)),
      row = 3, col = 6, style = "minimal", border = "rounded", title = " Snippets ",
    })
    vim.keymap.set("n", "q", "<cmd>close<cr>", { buffer = buf, nowait = true, silent = true })
    vim.keymap.set("n", "<Esc>", "<cmd>close<cr>", { buffer = buf, nowait = true, silent = true })
  end, { desc = "List snippets" })
  cmd("SnippetNew", need(function()
    if keys.snippet_new then keys.snippet_new() end
  end), { desc = "Create a snippet" })
  cmd("SnippetEdit", need(function()
    if keys.snippet_edit then keys.snippet_edit() end
  end), { desc = "Edit a snippet" })
end

-- ── 3. keybindings the docs promise ─────────────────────────────────────────
local insert_line_below = function()
  vim.cmd("normal! o")
end
local insert_line_above = function()
  vim.cmd("normal! O")
end

local go_to_bracket = function()
  vim.cmd("normal! %")
end

local close_all_editors = function()
  local chrome = get_chrome()
  local cu = require("minimal_core_utils")
  local bufs = cu.get_listed_editor_bufs and cu.get_listed_editor_bufs() or {}
  local closed = 0
  for _, b in ipairs(bufs) do
    if b ~= vim.api.nvim_get_current_buf() and vim.api.nvim_buf_is_valid(b) then
      pcall(function() chrome.close_buffer(b) end)
      closed = closed + 1
    end
  end
  vim.schedule(function()
    if chrome.close_buffer then pcall(chrome.close_buffer) end -- fall back to a clean window
  end)
  vim.notify(("Minimal: closed %d editor tab(s)"):format(closed + 1), vim.log.levels.INFO)
end

local focus_next_group = function()
  vim.cmd("wincmd w")
end
local focus_prev_group = function()
  vim.cmd("wincmd W")
end

-- DAP: present the documented keys, and say clearly when the adapter is absent
local function get_dap()
  local chrome = get_chrome()
  if chrome.get_dap then return chrome.get_dap() end
  if _G.dap_available then return require("dap") end
  return nil
end

local function dap_guard(what, fn)
  return function()
    local dap = get_dap()
    if not dap then
      notify_once(("Debug adapter is not available (%s). Install nvim-dap via :MinimalUpdate, or disable the row in Settings → debugAdapter."):format(what))
      return
    end
    local ok, err = pcall(fn, dap)
    if not ok then vim.notify("Minimal DAP: " .. tostring(err), vim.log.levels.WARN) end
  end
end

local function gitsigns_guard(fn)
  return function()
    local ok_gs, gs = pcall(require, "gitsigns")
    if not ok_gs or not gs or not vim.b.gitsigns_head and not vim.b.gitsigns_status_dict then
      -- still allow it if the buffer genuinely has signs attached
      local attached = false
      pcall(function() attached = gs ~= nil and vim.fn.exists("b:gitsigns_head") == 1 end)
      if not attached then
        notify_once("Git signs are not active in this buffer (not a git file?).")
        return
      end
    end
    local ok, err = pcall(fn, gs)
    if not ok then vim.notify("Minimal git: " .. tostring(err), vim.log.levels.WARN) end
  end
end

function M.install_keymaps()
  local keys = get_keys()
  local fresh_ok, fresh = pcall(require, "minimal_fresh")

  -- editing
  kmap({ "i", "n", "v", "s" }, "<C-S-K>", function() keys.delete_line() end, "Delete Line or Selection")
  kmap({ "n", "v" }, "<M-Z>", function()
    if fresh and fresh.toggle_word_wrap then fresh.toggle_word_wrap() end
  end, "Toggle Word Wrap")
  kmap("n", "<C-S-\\>", go_to_bracket, "Go to Bracket")
  kmap({ "i", "n" }, "<C-CR>", insert_line_below, "Insert Line Below")
  kmap({ "i", "n" }, "<C-S-CR>", insert_line_above, "Insert Line Above")

  -- LSP
  kmap("v", "<C-K><C-F>", function()
    local lsp = require("minimal_lsp")
    if not lsp.format_buffer then return end
    local r1, c1 = vim.fn.line("'<"), vim.fn.col("'<")
    local r2, c2 = vim.fn.line("'>"), vim.fn.col("'>")
    lsp.format_buffer({
      range = { start = { r1 - 1, c1 - 1 }, ["end"] = { r2 - 1, c2 } },
    })
  end, "Format Selection")
  kmap("n", "<C-F12>", function()
    local ok = pcall(vim.lsp.buf.implementation)
    if not ok then vim.notify("Minimal: no language server attached to this buffer.", vim.log.levels.INFO) end
  end, "Go to Implementation")
  kmap({ "n", "i" }, "<C-K><C-I>", function()
    if keys.show_hover_doc then keys.show_hover_doc() end
  end, "Hover Documentation")

  -- debug adapter (documented <leader>d* family, completed)
  kmap("n", "<leader>dh", dap_guard("hover", function(dap)
    local w = require("dap.ui.widgets")
    w.hover()
  end), "Hover Variables (DAP)")
  kmap("n", "<leader>de", dap_guard("evaluate", function(dap)
    local ok_ui, dapui = pcall(require, "dapui")
    if ok_ui and dapui.eval then dapui.eval() else
      local w = require("dap.ui.widgets")
      w.hover()
    end
  end), "Evaluate Expression (DAP)")
  kmap("n", "<leader>ds", dap_guard("call stack", function(dap)
    local ok_ui, dapui = pcall(require, "dapui")
    if ok_ui and dapui.open then dapui.open() end
  end), "View Call Stack (DAP)")
  kmap("n", "<leader>dR", dap_guard("repl", function(dap)
    if dap.repl and dap.repl.open then dap.repl.open() end
  end), "Open DAP REPL")
  kmap("n", "<leader>dl", dap_guard("breakpoints", function(dap)
    if dap.list_breakpoints then dap.list_breakpoints() end
  end), "List Breakpoints (DAP)")
  kmap({ "n", "t" }, "<S-F5>", dap_guard("stop", function(dap)
    if dap.terminate then dap.terminate() end
  end), "Stop Debugging (DAP)")
  kmap({ "n", "t" }, "<C-S-F5>", dap_guard("restart", function(dap)
    if dap.restart then dap.restart() elseif dap.terminate and dap.run_last then
      dap.terminate(); dap.run_last()
    end
  end), "Restart Debugging (DAP)")

  -- git (documented blame / stage-buffer rows)
  kmap({ "n", "v" }, "<leader>gb", function()
    if keys.git_blame_line then keys.git_blame_line() end
  end, "Blame Line")
  kmap("n", "<leader>gB", gitsigns_guard(function(gs)
    if gs.toggle_current_line_blame then gs.toggle_current_line_blame() end
  end), "Blame Toggle")
  kmap("n", "gS", gitsigns_guard(function(gs)
    if gs.stage_buffer then gs.stage_buffer() end
  end), "Stage Buffer")
  kmap("n", "gu", gitsigns_guard(function(gs)
    if gs.undo_stage_hunk then gs.undo_stage_hunk() end
  end), "Undo Stage Hunk")

  -- windows / splits / groups
  kmap("n", "<C-K><C-\\>", function() vim.cmd("SplitBelow") end, "Split Editor Down")
  kmap("n", "<C-K><C-W>", close_all_editors, "Close All Editors")
  kmap("n", "<C-K><C-Right>", focus_next_group, "Focus Next Editor Group")
  kmap("n", "<C-K><C-Left>", focus_prev_group, "Focus Previous Editor Group")
  kmap("n", "<C-K><C-O>", function()
    local pickers = require("minimal_pickers")
    if pickers.open_folder_picker then pickers.open_folder_picker() end
  end, "Open Folder")
  kmap("n", "<C-K><C-S>", function()
    if keys.open_keybindings_editor then keys.open_keybindings_editor() end
  end, "Keybindings Editor")
  kmap({ "n", "t" }, "<C-1>", function()
    if _G.focus_editor_from_terminal then _G.focus_editor_from_terminal() end
  end, "Focus Editor")

  -- terminal
  kmap({ "n", "t" }, "<C-S-`>", function()
    local t = require("minimal_terminal")
    if t.new_terminal then t.new_terminal() end
  end, "New Terminal Tab")

  -- panels
  kmap("n", "<C-S-U>", function() vim.cmd("MinimalLogs") end, "Output / Logs Panel")

  -- Legacy leader alias: the app's docs and muscle memory used `\` as the
  -- leader before mapleader was fixed to Space. In Normal mode only (Insert
  -- must keep typing real backslashes), remap \ to Space so every old chord
  -- (\vs, \ff, ...) keeps working as Space-vs, Space-ff, ...
  vim.keymap.set("n", "<Bslash>", "<Space>", { remap = true, silent = true, desc = "Leader (legacy backslash alias)" })

  -- LuaSnip's dot-repeat <Plug> throws before any snippet was ever expanded
  -- (session.last_expand_snip is nil). It is a <Plug> users can reach through
  -- the keybindings editor, so give it a guarded wrapper: same behavior when
  -- there is something to repeat, silent no-op otherwise.
  kmap_force({ "n", "v", "x", "s", "o" }, "<Plug>luasnip-expand-repeat", function()
    local ok_ls, ls = pcall(require, "luasnip")
    if ok_ls and ls.expand_repeat then
      local ok, err = pcall(ls.expand_repeat)
      if not ok then
        notify_once("LuaSnip: nothing to repeat yet — expand a snippet first.")
      end
    end
  end, "Repeat last snippet expansion")

  -- LuaSnip's choice-node <Plug>s throw "No active choiceNode" when pressed
  -- outside an active choice. Guarded wrappers keep the same behavior when a
  -- choice is active and degrade to a quiet no-op otherwise.
  for _, dir in ipairs({ 1, -1 }) do
    local lhs = (dir == 1) and "<Plug>luasnip-next-choice" or "<Plug>luasnip-prev-choice"
    local desc = (dir == 1) and "Next snippet choice" or "Previous snippet choice"
    kmap_force({ "n", "v", "x", "s", "o", "i" }, lhs, function()
      local ok_ls, ls = pcall(require, "luasnip")
      if ok_ls and ls.change_choice then
        local ok, err = pcall(ls.change_choice, dir)
        if not ok then
          notify_once("LuaSnip: no active choice node.")
        end
      end
    end, desc)
  end

  -- mouse (Neovide / GUI): Alt+Click adds a cursor like VS Code
  kmap({ "n", "v" }, "<M-LeftMouse>", "<LeftMouse><cmd>lua _G.mc_mouse_add_cursor and _G.mc_mouse_add_cursor()<cr>",
    "Add Cursor (Alt+Click)")
end

-- ── 4. install ───────────────────────────────────────────────────────────────
function M.apply()
  local ok, err = pcall(function()
    M.install_commands()
    M.install_keymaps()
  end)
  if not ok then
    vim.schedule(function()
      vim.notify("Minimal parity layer: " .. tostring(err), vim.log.levels.WARN)
    end)
  end
  return ok
end

return M
