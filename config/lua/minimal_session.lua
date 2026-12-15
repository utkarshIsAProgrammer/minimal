-- =============================================================================
-- MINIMAL SESSION PERSISTENCE & AUTOSAVE (extracted from minimal_chrome)
-- Session save/restore, crash-flag recovery, autosave timers, recent-files
-- and project-search command registrations.
-- =============================================================================
local M = {}
local core_utils = require("minimal_core_utils")
-- Lazy: minimal_chrome requires this module at load time (for autocmd
-- ordering), so requiring chrome here makes Neovim abort with
-- "loop or previous error loading module 'minimal_session'" and the
-- whole startup/restore path never runs. Resolve chrome only when used.
local function get_chrome() return require("minimal_chrome") end

local find_editor_win = core_utils.find_editor_win
local get_listed_editor_bufs = core_utils.get_listed_editor_bufs
local safe_autocmd = core_utils.safe_autocmd
local safe_getcwd = core_utils.safe_getcwd
local ensure_valid_cwd = core_utils.ensure_valid_cwd

-- =============================================================================
-- SESSION PERSISTENCE & COMPREHENSIVE AUTOSAVE (VS Code Continuous Workflow)
-- =============================================================================
local session_file = vim.fn.stdpath("state") .. "/last_session.json"
local crash_flag_file = vim.fn.stdpath("state") .. "/minimal_crash_flag"
M.minimal_crash_flag_file = crash_flag_file
local function crash_flag_exists()
  return vim.fn.filereadable(crash_flag_file) == 1
end
local function set_crash_flag()
  pcall(vim.fn.mkdir, vim.fn.fnamemodify(crash_flag_file, ":p:h"), "p")
  local f = io.open(crash_flag_file, "w")
  if f then f:write("1"); f:close() end
end
local function clear_crash_flag()
  pcall(os.remove, crash_flag_file)
end
M.clear_crash_flag = clear_crash_flag
M.minimal_crash_flag_exists = crash_flag_exists
local session_restored = false
local is_quitting = false
local last_active_file = nil

local function autosave_all_modified()
  -- Real implementation lives in minimal_terminal; delegate lazily
  -- (recursing into M.autosave_all_modified here stacked overflow).
  local ok_t, term = pcall(require, "minimal_terminal")
  if ok_t and term.autosave_all_modified then term.autosave_all_modified() end
end

local function save_session()
  if is_quitting or not session_restored then return end

  local bufs = get_listed_editor_bufs()
  local file_paths = {}
  local seen = {}
  local current_buf = vim.api.nvim_get_current_buf()
  local active_path = nil
  local active_cursor = { 1, 0 }

  local uv_ss = vim.uv or vim.loop
  for _, b in ipairs(bufs) do
    local name = vim.api.nvim_buf_get_name(b)
    local on_disk = vim.b[b].was_on_disk
    if on_disk == nil then on_disk = uv_ss.fs_stat(name) ~= nil end
    if name ~= "" and on_disk and not seen[name] then
      seen[name] = true
      table.insert(file_paths, name)
      if b == current_buf then
        active_path = name
        local cur_win = vim.api.nvim_get_current_win()
        if cur_win and vim.api.nvim_win_is_valid(cur_win) then
          active_cursor = vim.api.nvim_win_get_cursor(cur_win)
        end
      end
    end
  end

  if not active_path and last_active_file and seen[last_active_file] then
    active_path = last_active_file
  elseif active_path then
    last_active_file = active_path
  end

  local sidebar_open = (vim.g.minimal_sidebar_open ~= false)
  local expanded_dirs = {}
  local ok_t, t_api = pcall(require, "nvim-tree.api")
  if ok_t and t_api.tree then
    if t_api.tree.is_visible() then
      sidebar_open = true
    elseif vim.g.minimal_sidebar_open == nil then
      sidebar_open = false
    end
    local ok_core, nt_core = pcall(require, "nvim-tree.core")
    if ok_core and nt_core.get_explorer then
      local exp = nt_core.get_explorer()
      if exp and exp.nodes then
        local function is_ignored(p)
          if not p then return true end
          return p:match("/%.git") or p:match("/%.venv") or p:match("/node_modules")
                 or p:match("/__pycache__") or p:match("/%.pytest_cache") or p:match("/venv")
                 or p:match("/target") or p:match("/build") or p:match("/dist")
        end
        local function collect_open(nodes, depth)
          if depth > 2 or #expanded_dirs >= 10 then return end
          for _, n in ipairs(nodes) do
            if #expanded_dirs >= 10 then break end
            if n.nodes and n.open and n.absolute_path and not is_ignored(n.absolute_path) then
              table.insert(expanded_dirs, n.absolute_path)
              collect_open(n.nodes, depth + 1)
            end
          end
        end
        collect_open(exp.nodes, 1)
      end
    end
  end

  local has_workspace = (#file_paths > 0) or (vim.g.explicit_workspace_opened == true)

  local session_data = {
    cwd = (safe_getcwd and safe_getcwd()) or vim.fn.getcwd(),
    files = file_paths,
    active_file = active_path,
    cursor = active_cursor,
    sidebar_open = sidebar_open,
    expanded_dirs = expanded_dirs,
    has_workspace = has_workspace,
  }

  local encoded = vim.fn.json_encode(session_data)
  if M._minimal_last_session_encoded == encoded then return end
  M._minimal_last_session_encoded = encoded
  pcall(vim.fn.mkdir, vim.fn.fnamemodify(session_file, ":p:h"), "p")
  local f = io.open(session_file, "w")
  if f then
    f:write(encoded)
    f:close()
  end
end
M.save_session = save_session

M.sync_tree_hidden_filter = function()
  local p = (require("minimal_prefs").prefs or {})
  if not package.loaded["nvim-tree"] then return end
  local ok_f, nf = pcall(require, "nvim-tree.filters")
  local ok_a, t_api = pcall(require, "nvim-tree.api")
  if ok_f and ok_a and nf.config and t_api.tree and t_api.tree.toggle_hidden_filter then
    local want_hide = not (p.explorerShowHidden ~= false)
    if nf.config.filter_dotfiles ~= want_hide then
      pcall(t_api.tree.toggle_hidden_filter)
    end
  end
end

local function restore_session()
  if session_restored then return end
  -- :restart adds "-p" to argv with no file; Neovim names that buffer
  -- "minimal" (argv0). Treat it as no files so the session restores.
  local _argc = 0
  for _, a in ipairs(vim.fn.argv()) do if a ~= "-p" then _argc = _argc + 1 end end
  if _argc > 0 then
    session_restored = true
    return
  end
  if crash_flag_exists() then
    vim.notify("Crash recovery: restoring previous session", vim.log.levels.INFO)
  end
  local chrome = get_chrome()
  if chrome.ensure_ui_chrome then chrome.ensure_ui_chrome() end

  if ensure_valid_cwd then ensure_valid_cwd() end
  local home_dir = vim.fn.expand("~")
  local current_cwd = (safe_getcwd and safe_getcwd()) or vim.fn.getcwd()
  local prefs = require("minimal_prefs")
  local p = prefs.prefs or {}
  local want_explorer = not (p.explorerShowOnStartup == false)

  local function open_fallback_home()
    session_restored = true
    local homescreen = require("minimal_homescreen")
    if homescreen.open_homescreen then homescreen.open_homescreen() end
    if want_explorer then
      local ok_t, t_api = pcall(require, "nvim-tree.api")
      if ok_t then
        pcall(t_api.tree.open, { focus = false })
        local tw = t_api.tree.winid()
        if tw and vim.api.nvim_win_is_valid(tw) then
          if vim.api.nvim_win_is_valid(tw) and vim.api.nvim_win_get_width(tw) ~= (chrome.sidebar_width or 24) then pcall(vim.api.nvim_win_set_width, tw, chrome.sidebar_width or 24) end
        end
        local ed = find_editor_win()
        if ed and vim.api.nvim_win_is_valid(ed) then
          vim.api.nvim_set_current_win(ed)
        end
      end
    end
  end

  local crashed = crash_flag_exists()
  -- Crash recovery: force restore if previous session crashed
  -- If user launched minimal from within a specific project directory (not home), or restoreSession is disabled, show Homescreen
  if (not crashed) and ((p.restoreSession == false) or (current_cwd ~= home_dir and vim.fn.isdirectory(current_cwd) == 1)) then
    open_fallback_home()
    return
  end

  if vim.fn.filereadable(session_file) ~= 1 then
    open_fallback_home()
    return
  end

  local f = io.open(session_file, "r")
  if not f then
    open_fallback_home()
    return
  end
  local content = f:read("*a")
  f:close()

  local ok, data = pcall(vim.fn.json_decode, content)
  if not ok or type(data) ~= "table" then
    open_fallback_home()
    return
  end

  local valid_files = {}
  if type(data.files) == "table" then
    for _, path in ipairs(data.files) do
      if type(path) == "string" and path ~= "" and vim.fn.filereadable(path) == 1 then
        table.insert(valid_files, path)
      end
    end
  end

  local has_cwd = (type(data.cwd) == "string" and data.cwd ~= "" and vim.fn.isdirectory(data.cwd) == 1)
  local should_restore = (#valid_files > 0) or (data.has_workspace == true and has_cwd)

  if not should_restore then
    open_fallback_home()
    return
  end

  if has_cwd then
    pcall(vim.cmd.cd, data.cwd)
    vim.g.explicit_workspace_opened = (data.has_workspace == true)
  end

  local initial_empty_buf = vim.api.nvim_get_current_buf()
  local opened_any = false
  if #valid_files > 0 then
    for _, path in ipairs(valid_files) do
      vim.cmd("silent! badd " .. vim.fn.fnameescape(path))
      opened_any = true
    end
  end

  if data.active_file and vim.fn.filereadable(data.active_file) == 1 then
    vim.cmd("silent! edit " .. vim.fn.fnameescape(data.active_file))
    last_active_file = data.active_file
    if data.cursor and type(data.cursor) == "table" and data.cursor[1] then
      pcall(vim.api.nvim_win_set_cursor, 0, { data.cursor[1], data.cursor[2] or 0 })
    end
  elseif opened_any and valid_files[1] then
    vim.cmd("silent! edit " .. vim.fn.fnameescape(valid_files[1]))
    last_active_file = valid_files[1]
  end

  -- :edit issued from inside VimEnter skips filetype detection in Neovim;
  -- run it explicitly so restored buffers get ft/syntax/LSP correctly.
  if opened_any and vim.bo.filetype == "" and vim.api.nvim_buf_get_name(0) ~= "" then
    pcall(vim.cmd, "filetype detect")
  end

  -- Remove initial unnamed scratch buffer if files were restored
  if opened_any and vim.api.nvim_buf_is_valid(initial_empty_buf) then
    local init_name = vim.api.nvim_buf_get_name(initial_empty_buf)
    if init_name == "" and vim.bo[initial_empty_buf].buftype == "" and not vim.bo[initial_empty_buf].modified then
      vim.bo[initial_empty_buf].buflisted = false
      if initial_empty_buf ~= vim.api.nvim_get_current_buf() then
        pcall(vim.api.nvim_buf_delete, initial_empty_buf, { force = true })
      end
    end
  end

  local ok_t, t_api = pcall(require, "nvim-tree.api")
  if ok_t then
    if has_cwd then
      pcall(t_api.tree.change_root, data.cwd)
    end
    if data.sidebar_open ~= false then
      pcall(t_api.tree.open, { focus = false })
      if type(data.expanded_dirs) == "table" and #data.expanded_dirs > 0 then
        -- Synchronous: explorer nodes are populated by tree.open, and
        -- deferring the reveal made folders pop open after first paint.
        local ok_core, nt_core = pcall(require, "nvim-tree.core")
        if ok_core and nt_core.get_explorer then
          local exp = nt_core.get_explorer()
          if exp and exp.nodes then
            local open_set = {}
            local count = 0
            for _, p in ipairs(data.expanded_dirs) do
              if count < 10 and not p:match("/%.git") and not p:match("/%.venv") and not p:match("/node_modules") and not p:match("/__pycache__") then
                open_set[p] = true
                count = count + 1
              end
            end
            local expand_count = 0
            local function expand_matching(nodes)
              for _, n in ipairs(nodes) do
                if expand_count >= 10 then return end
                if n.nodes and n.absolute_path and open_set[n.absolute_path] then
                  if not n.open then
                    pcall(t_api.node.expand, n)
                    expand_count = expand_count + 1
                  end
                  expand_matching(n.nodes)
                end
              end
            end
            expand_matching(exp.nodes)
          end
        end
      end
    end
    local tw = t_api.tree.winid()
    if tw and vim.api.nvim_win_is_valid(tw) then
      if vim.api.nvim_win_is_valid(tw) and vim.api.nvim_win_get_width(tw) ~= (get_chrome().sidebar_width or 24) then pcall(vim.api.nvim_win_set_width, tw, get_chrome().sidebar_width or 24) end
    end
  end

  session_restored = true

  if opened_any then
    local ed = find_editor_win()
    if ed and vim.api.nvim_win_is_valid(ed) then
      vim.api.nvim_set_current_win(ed)
      pcall(vim.cmd, "startinsert")
    end
    local chrome = get_chrome()
    if chrome.reapply_all_icon_colors then
      pcall(chrome.reapply_all_icon_colors)
    end
  else
    -- Workspace folder opened with no open files -> show Homescreen!
    local homescreen = require("minimal_homescreen")
    if homescreen.open_homescreen then
      homescreen.open_homescreen()
    end
  end
end

-- Track active file and persist session safely (debounced to keep tab switches instant)
local session_save_timer = (vim.uv or vim.loop).new_timer()
local session_save_cb = vim.schedule_wrap(function()
  if not is_quitting and session_restored then
    save_session()
  end
end)
local function schedule_save_session()
  if session_save_timer then
    pcall(session_save_timer.stop, session_save_timer)
    pcall(session_save_timer.start, session_save_timer, 1500, 0, session_save_cb)
  end
end

safe_autocmd({ "BufEnter", "BufWritePost", "FocusLost" }, {
  callback = function()
    if is_quitting or not session_restored then return end
    local cb = vim.api.nvim_get_current_buf()
    if vim.bo[cb].buftype == "" and vim.bo[cb].filetype ~= "minimal_home" and vim.bo[cb].filetype ~= "NvimTree" then
      local n = vim.api.nvim_buf_get_name(cb)
      if n ~= "" and vim.fn.filereadable(n) == 1 then
        last_active_file = n
      end
    end
    schedule_save_session()
  end,
})

safe_autocmd({ "BufDelete", "DirChanged" }, {
  callback = function()
    if is_quitting or not session_restored then return end
    schedule_save_session()
  end,
})

safe_autocmd("QuitPre", {
  callback = function()
    if not is_quitting then
      autosave_all_modified()
      save_session()
    end
  end,
})

safe_autocmd("VimLeavePre", {
  callback = function()
    if not is_quitting then
      autosave_all_modified()
      save_session()
      is_quitting = true
      vim.g.minimal_is_quitting = true
    end
  end,
})

-- Single persistent debounced autosave timer (reused across keystrokes to avoid uv handle churn)
local autosave_timer = (vim.uv or vim.loop).new_timer()
local autosave_cb = vim.schedule_wrap(function()
  if M.minimal_autosave_enabled ~= false then
    local prefs = require("minimal_prefs")
    local p = prefs.prefs or {}
    if p.autoSave ~= "off" and p.autoSave ~= "onFocusChange" then
      autosave_all_modified()
    end
  end
end)
safe_autocmd({ "TextChanged", "TextChangedI" }, {
  callback = function()
    if vim.g.minimal_mc_active or not autosave_timer then return end
    local prefs = require("minimal_prefs")
    local p = prefs.prefs or {}
    if M.minimal_autosave_enabled == false or p.autoSave == "off" or p.autoSave == "onFocusChange" then
      return
    end
    local delay_ms = math.max(300, math.min(30000, tonumber(p.autoSaveDelayMs) or 1500))
    pcall(autosave_timer.stop, autosave_timer)
    pcall(autosave_timer.start, autosave_timer, delay_ms, 0, autosave_cb)
  end,
})

safe_autocmd("VimEnter", {
  nested = true,
  callback = function()
    vim.g.startup_done = true
    set_crash_flag()
    local _argc2 = 0
    for _, a in ipairs(vim.fn.argv()) do if a ~= "-p" then _argc2 = _argc2 + 1 end end
    if _argc2 == 0 then
      restore_session()
      -- First-run onboarding: show tooling detection if no prior session
      vim.schedule(function()
        local session_file = vim.fn.stdpath("state") .. "/last_session.json"
        if vim.fn.filereadable(session_file) ~= 1 then
          local keys_mod = require("minimal_keys")
          if keys_mod.minimal_onboard then pcall(keys_mod.minimal_onboard) end
        end
      end)
    else
      session_restored = true
    end
  end,
})


-- B. Transparent Auto-Save Toggle (uses unified autosave timer above)
M.minimal_autosave_enabled = true
M.transparent_auto_save = function()
  M.autosave_all_modified()
end

local as_augroup = vim.api.nvim_create_augroup("MinimalTransparentAutoSave", { clear = true })
safe_autocmd({ "FocusLost", "BufLeave" }, {
  group = as_augroup,
  callback = function()
    M.transparent_auto_save()
  end,
})
vim.api.nvim_create_user_command("AutoSaveToggle", function()
  local prefs = require("minimal_prefs")
  local p = prefs.prefs or {}
  local cur_on = (p.autoSave ~= "off")
  p.autoSave = cur_on and "off" or "afterDelay"
  M.minimal_autosave_enabled = not cur_on
  prefs.save()
  vim.notify("Auto-Save: " .. (M.minimal_autosave_enabled and "afterDelay" or "off"), vim.log.levels.INFO)
end, {})

-- C. Recent Files Quick Switcher (MRU tracking)
M.recent_files_mru = M.recent_files_mru or {}
local function record_recent_file(bufnr)
  if not bufnr or not vim.api.nvim_buf_is_valid(bufnr) then return end
  local bt = vim.bo[bufnr].buftype
  local ft = vim.bo[bufnr].filetype
  if bt ~= "" or ft == "NvimTree" or ft == "minimal_home" or vim.b[bufnr].is_picker then return end
  local path = vim.api.nvim_buf_get_name(bufnr)
  if path == "" then return end
  if M.recent_files_mru[1] == path then return end
  if not (vim.uv or vim.loop).fs_stat(path) then return end

  for i = #M.recent_files_mru, 1, -1 do
    if M.recent_files_mru[i] == path then
      table.remove(M.recent_files_mru, i)
    end
  end
  table.insert(M.recent_files_mru, 1, path)
  if #M.recent_files_mru > 30 then
    table.remove(M.recent_files_mru)
  end
end

safe_autocmd({ "BufEnter" }, {
  callback = function(args)
    record_recent_file(args.buf)
  end,
})

M.open_recent_files_picker = function()
  local cwd = (safe_getcwd and safe_getcwd()) or vim.fn.getcwd()
  local items = {}
  local seen = {}
  for _, b in ipairs(get_listed_editor_bufs()) do
    local p = vim.api.nvim_buf_get_name(b)
    if p ~= "" and not seen[p] and vim.fn.filereadable(p) == 1 then
      seen[p] = true
      table.insert(items, p)
    end
  end
  for _, p in ipairs(M.recent_files_mru or {}) do
    if not seen[p] and vim.fn.filereadable(p) == 1 then
      seen[p] = true
      table.insert(items, p)
    end
  end
  if #items == 0 then
    vim.notify("No recent files yet", vim.log.levels.INFO)
    return
  end
  vim.ui.select(items, {
    prompt = "Recent Files",
    format_item = function(path)
      local rel = (path:sub(1, #cwd) == cwd) and path:sub(#cwd + 2) or path
      return vim.fn.fnamemodify(path, ":t") .. "  (" .. vim.fn.fnamemodify(rel, ":h") .. ")"
    end,
  }, function(choice)
    if choice and vim.fn.filereadable(choice) == 1 then
      vim.cmd("silent! edit " .. vim.fn.fnameescape(choice))
      pcall(vim.cmd, "startinsert")
    end
  end)
end
vim.api.nvim_create_user_command("RecentFiles", function() M.open_recent_files_picker() end, {})

-- D. Project-Wide Multi-File Search & Replace (Ctrl+Shift+F)
M.open_project_search = function(initial_query)
  local panels = require("minimal_panels")
  panels.open_project_search(initial_query)
end
vim.api.nvim_create_user_command("FindInFiles", function() M.open_project_search() end, {})
vim.api.nvim_create_user_command("ProjectSearch", function() M.open_project_search() end, {})

M.restore = restore_session
M.is_restored = function() return session_restored end
M.mark_restored = function() session_restored = true end

return M
