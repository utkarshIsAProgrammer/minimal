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
local workspace_sessions_file = vim.fn.stdpath("state") .. "/workspace_sessions.json"
local workspace_list_file = vim.fn.stdpath("state") .. "/minimal_workspaces.json"

local function norm_ws_dir(dir)
  if not dir or dir == "" then return "" end
  local norm = (core_utils.normalize_dir_path and core_utils.normalize_dir_path(dir)) or vim.fn.fnamemodify(dir, ":p"):gsub("/+$", "")
  if norm == "" then norm = "/" end
  return norm
end

local function read_json_table(path)
  if vim.fn.filereadable(path) ~= 1 then return nil end
  local f = io.open(path, "r")
  if not f then return nil end
  local raw = f:read("*a")
  f:close()
  local okj, decoded = pcall(vim.fn.json_decode, raw)
  if not okj or type(decoded) ~= "table" then return nil end
  return decoded
end

local function write_workspace_snapshot(data)
  if type(data) ~= "table" or not data.cwd or data.cwd == "" then return end
  local cwd_key = norm_ws_dir(data.cwd)
  if cwd_key == "" or vim.fn.isdirectory(cwd_key) ~= 1 then return end
  local ws = read_json_table(workspace_sessions_file) or {}
  ws[cwd_key] = {
    cwd = cwd_key,
    files = data.files or {},
    active_file = data.active_file,
    cursor = data.cursor,
    expanded_dirs = data.expanded_dirs or {},
    updated_at = os.time(),
  }
  -- Cap stored workspaces to the 24 most recently used
  local entries = {}
  for k, v in pairs(ws) do
    if type(v) == "table" and v.cwd then
      entries[#entries + 1] = { k = k, t = tonumber(v.updated_at) or 0 }
    end
  end
  if #entries > 24 then
    table.sort(entries, function(a, b) return a.t > b.t end)
    for i = 25, #entries do ws[entries[i].k] = nil end
  end
  pcall(vim.fn.mkdir, vim.fn.fnamemodify(workspace_sessions_file, ":p:h"), "p")
  local wf = io.open(workspace_sessions_file, "w")
  if wf then
    wf:write(vim.fn.json_encode(ws))
    wf:close()
  end
end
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
-- Reload marker: written by every Ctrl+Shift+R / :MinimalReload handler
-- before :restart. Restore treats a marked start like a crash start, so
-- a reload from a project folder restores the session instead of
-- falling back to the homescreen/empty buffer.
local reload_marker_file = vim.fn.stdpath("state") .. "/minimal_reload_pending"
local function reload_marker_exists()
  return vim.fn.filereadable(reload_marker_file) == 1
end
M.mark_reload_pending = function()
  pcall(vim.fn.mkdir, vim.fn.fnamemodify(reload_marker_file, ":p:h"), "p")
  local f = io.open(reload_marker_file, "w")
  if f then f:write("1"); f:close() end
end
local function read_saved_sidebar_width()
  local sf = io.open(session_file, "r")
  if not sf then return nil end
  local raw = sf:read("*a")
  sf:close()
  local okj, dj = pcall(vim.fn.json_decode, raw)
  if not okj or type(dj) ~= "table" then return nil end
  local w = tonumber(dj.sidebar_width)
  if w and w >= 16 and w <= 90 then return w end
  return nil
end
-- Seed width before any chrome/tree setup runs, so the first layout
-- uses the saved width and does not jump wide then narrow.
local function set_saved_sidebar_width(w)
  w = tonumber(w)
  if not w then return end
  if w < 16 then w = 16 end
  if w > 90 then w = 90 end
  vim.g._minimal_saved_sidebar_width = w
  local ok_c, ch = pcall(require, "minimal_chrome")
  if ok_c and ch then ch.sidebar_width = w end
end
M.set_saved_sidebar_width = set_saved_sidebar_width
do
  local w0 = read_saved_sidebar_width()
  if w0 then set_saved_sidebar_width(w0) end
end
M.read_saved_sidebar_width = read_saved_sidebar_width
local session_restored = false
-- Settle window: for a few seconds after a fresh restore, an empty file
-- list is treated as a reload transient, not the user closing everything.
local function hr_now() return (vim.uv or vim.loop).hrtime() / 1e9 end
local function mark_restored()
  session_restored = true
  M._session_settle_until = hr_now() + 4
end
local function chrome_sidebar_width()
  -- Use the configured width only. The live window width can be wrong
  -- for a moment at startup/reload, and saving it made the sidebar
  -- come back far too wide.
  local w = nil
  local ok_c, ch = pcall(require, "minimal_chrome")
  if ok_c and ch and ch.sidebar_width then w = tonumber(ch.sidebar_width) end
  if not w then
    local ok_th, th = pcall(require, "minimal_themes")
    if ok_th and th and th.FontEngine and th.FontEngine.get_config then
      local ok_cfg, cfg = pcall(th.FontEngine.get_config)
      if ok_cfg and cfg and cfg.sidebar then w = tonumber(cfg.sidebar.width) end
    end
  end
  w = w or 24
  if w < 16 then w = 16 end
  if w > 90 then w = 90 end
  return w
end

local is_quitting = false
local last_active_file = nil
local last_cursors = {}

local function autosave_all_modified()
  -- Real implementation lives in minimal_terminal; delegate lazily
  -- (recursing into M.autosave_all_modified here stacked overflow).
  local ok_t, term = pcall(require, "minimal_terminal")
  if ok_t and term.autosave_all_modified then term.autosave_all_modified() end
end

local function save_session()
  if is_quitting or vim.g._minimal_reloading or not session_restored then return end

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

  -- Fallback cursor: if user is on homescreen/sidebar, active_path came
  -- from last_active_file and active_cursor is still {1,0}. Use the last
  -- cursor seen in that file (recorded on BufLeave) so reload keeps place.
  if active_path and (not active_cursor or active_cursor[1] == 1 and active_cursor[2] == 0) and last_cursors[active_path] then
    active_cursor = last_cursors[active_path]
  end
  local sidebar_width = chrome_sidebar_width()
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

  -- Never wipe a good file list with an empty one DURING the post-reload
  -- settle window (the editor can briefly show only the homescreen buffer
  -- while files reopen). But once the session has settled, an empty list is
  -- the user's intentional close-all: save it as empty and clear the last
  -- good list, so reload/reopen shows the homescreen without the old files
  -- coming back (user-reported bug).
  if #file_paths == 0 then
    local settling = M._session_settle_until and hr_now() < M._session_settle_until
    if settling and M._minimal_last_good_files and #M._minimal_last_good_files > 0 then
      file_paths = M._minimal_last_good_files
    else
      M._minimal_last_good_files = nil
      last_active_file = nil
      last_cursors = {}
    end
  end
  if #file_paths > 0 then
    M._minimal_last_good_files = file_paths
    M._minimal_last_good_at = hr_now()
  end

  local has_workspace = (#file_paths > 0) or (vim.g.explicit_workspace_opened == true)

  local terminal_open = false
  local terminal_height = nil
  local term_mod = package.loaded["minimal_terminal"]
  if term_mod then
    local twin = term_mod.get_term_win and term_mod.get_term_win() or nil
    if twin and vim.api.nvim_win_is_valid(twin) then
      terminal_open = true
      local th = vim.api.nvim_win_get_height(twin)
      if th and th >= 4 and th <= 80 then terminal_height = th end
    end
    if not terminal_height and term_mod.term_height then
      terminal_height = tonumber(term_mod.term_height)
    end
  end

  local session_data = {
    cwd = (safe_getcwd and safe_getcwd()) or vim.fn.getcwd(),
    files = file_paths,
    active_file = active_path,
    cursor = active_cursor,
    sidebar_open = sidebar_open,
    sidebar_width = sidebar_width,
    terminal_open = terminal_open,
    terminal_height = terminal_height,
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
  pcall(write_workspace_snapshot, session_data)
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

local function read_session_table()
  if vim.fn.filereadable(session_file) ~= 1 then return nil end
  local sf = io.open(session_file, "r")
  if not sf then return nil end
  local raw = sf:read("*a")
  sf:close()
  local okj, dj = pcall(vim.fn.json_decode, raw)
  if not okj or type(dj) ~= "table" then return nil end
  return dj
end

local function open_terminal_now(data)
  if type(data) ~= "table" then return end
  local th = tonumber(data.terminal_height)
  local ok_tm, term = pcall(require, "minimal_terminal")
  if not ok_tm or not term then return end
  if th and th >= 4 and th <= 80 and term.set_term_height then
    pcall(term.set_term_height, th)
  end
  if data.terminal_open == true then
    local tw = term.get_term_win and term.get_term_win() or nil
    if not tw or not vim.api.nvim_win_is_valid(tw) then
      if term.toggle_terminal then pcall(term.toggle_terminal) end
    end
    local ed = find_editor_win()
    if ed and vim.api.nvim_win_is_valid(ed) then
      pcall(vim.api.nvim_set_current_win, ed)
      local eb = vim.api.nvim_win_get_buf(ed)
      if eb and vim.api.nvim_buf_is_valid(eb) and vim.bo[eb].buftype == "" and vim.bo[eb].modifiable and not vim.bo[eb].readonly and vim.bo[eb].filetype ~= "minimal_home" and not vim.b[eb].is_homescreen then
        pcall(vim.cmd, "startinsert")
      end
    end
  end
end

local function restore_terminal_from_session(data, was_reload)
  if type(data) ~= "table" then return end
  local th = tonumber(data.terminal_height)
  if th and th >= 4 and th <= 80 then
    local ok_tm, term = pcall(require, "minimal_terminal")
    if ok_tm and term and term.set_term_height then
      pcall(term.set_term_height, th)
    end
  end
  if was_reload and data.terminal_open == true then
    vim.g._minimal_reload_want_terminal = true
    vim.schedule(function() open_terminal_now(data) end)
  end
end

-- Helper called after :restart's SessionLoadPost (which runs after VimEnter
-- and wipes windows created during VimEnter via `:only`).
M.reapply_after_session_load = function()
  if not vim.g._minimal_reload_restore then return end
  local data = read_session_table()
  if not data then return end
  local sw = tonumber(data.sidebar_width)
  if sw and sw >= 16 and sw <= 90 then set_saved_sidebar_width(sw) end
  local ch = get_chrome()
  local target_w = (ch and ch.sidebar_width) or sw or 24
  vim.schedule(function()
    vim.g._minimal_suppress_close_empty = true
    local has_real_files = (type(data.files) == "table" and #data.files > 0)
    -- Clean up any phantom empty "minimal" buffer or stray unnamed scratch buffer created by :restart
    for _, b in ipairs(vim.api.nvim_list_bufs()) do
      if vim.api.nvim_buf_is_valid(b) then
        local nm = vim.api.nvim_buf_get_name(b)
        local ft = vim.bo[b].filetype
        local is_home = vim.b[b].is_homescreen or ft == "minimal_home"
        if not is_home and ft ~= "NvimTree" and vim.bo[b].buftype == "" and not vim.bo[b].modified then
          local is_phantom_minimal = (nm == "minimal") or (vim.fn.fnamemodify(nm, ":t") == "minimal" and vim.fn.filereadable(nm) ~= 1)
          local lc = vim.api.nvim_buf_line_count(b)
          local l1 = (lc >= 1) and (vim.api.nvim_buf_get_lines(b, 0, 1, false)[1] or "") or ""
          if lc <= 1 and l1 == "" and (is_phantom_minimal or (has_real_files and nm == "")) then
            local wins_b = vim.fn.win_findbuf(b)
            if #wins_b > 0 then
              local fallback_path = data.active_file or (has_real_files and data.files[1]) or nil
              if has_real_files and fallback_path and vim.fn.filereadable(fallback_path) == 1 then
                local real_buf = vim.fn.bufadd(fallback_path)
                vim.fn.bufload(real_buf)
                vim.bo[real_buf].buflisted = true
                for _, w in ipairs(wins_b) do
                  if vim.api.nvim_win_is_valid(w) then pcall(vim.api.nvim_win_set_buf, w, real_buf) end
                end
                if #vim.fn.win_findbuf(b) == 0 then
                  pcall(vim.api.nvim_buf_delete, b, { force = true })
                end
              elseif not has_real_files then
                local ok_h, hs = pcall(require, "minimal_homescreen")
                if ok_h and hs and hs.open_homescreen then pcall(hs.open_homescreen) end
                if vim.api.nvim_buf_is_valid(b) and #vim.fn.win_findbuf(b) == 0 then
                  pcall(vim.api.nvim_buf_delete, b, { force = true })
                end
              end
            else
              pcall(vim.api.nvim_buf_delete, b, { force = true })
            end
          end
        end
      end
    end
    vim.defer_fn(function() vim.g._minimal_suppress_close_empty = false end, 100)
    -- Also restore homescreen if the editor window holds an empty nofile/unnamed buffer with no real files
    if not has_real_files then
      local ed0 = find_editor_win()
      if ed0 and vim.api.nvim_win_is_valid(ed0) then
        local b0 = vim.api.nvim_win_get_buf(ed0)
        local nm0 = vim.api.nvim_buf_get_name(b0)
        local is_home0 = vim.b[b0].is_homescreen or vim.bo[b0].filetype == "minimal_home"
        if not is_home0 and (nm0 == "" or (vim.fn.fnamemodify(nm0, ":t") == "minimal" and vim.fn.filereadable(nm0) ~= 1)) then
          local ok_h, hs = pcall(require, "minimal_homescreen")
          if ok_h and hs and hs.open_homescreen then pcall(hs.open_homescreen) end
        end
      end
    end
    -- Same rule as launch: the "Open Explorer On Launch" setting wins.
    local _rp = (require("minimal_prefs").prefs or {})
    local _want_explorer = not (_rp.explorerShowOnStartup == false)
    if _want_explorer and data.sidebar_open ~= false then
      local ok_t, t_api = pcall(require, "nvim-tree.api")
      if ok_t and t_api and t_api.tree then
        local cur_tw = t_api.tree.winid()
        if not cur_tw or not vim.api.nvim_win_is_valid(cur_tw) then
          pcall(t_api.tree.close)
          pcall(t_api.tree.open, { focus = false, find_file = false })
        end
        local tw = t_api.tree.winid()
        if tw and vim.api.nvim_win_is_valid(tw) then
          pcall(function() vim.wo[tw].winfixwidth = true end)
          if vim.api.nvim_win_get_width(tw) ~= target_w then
            pcall(vim.api.nvim_win_set_width, tw, target_w)
          end
        end
      end
    end
    if data.terminal_open == true then
      open_terminal_now(data)
    end
    local ed = find_editor_win()
    if ed and vim.api.nvim_win_is_valid(ed) then
      pcall(vim.api.nvim_set_current_win, ed)
    end
    local ok_u, ui_m = pcall(require, "minimal_ui")
    if ok_u and ui_m and ui_m.end_reload_veil then
      vim.schedule(function() pcall(ui_m.end_reload_veil) end)
    end
  end)
end

local function restore_session()
  if session_restored then return end
  local was_reload = reload_marker_exists()
  if was_reload then
    local ok_u, ui_m = pcall(require, "minimal_ui")
    if ok_u and ui_m and ui_m.begin_reload_veil then
      pcall(ui_m.begin_reload_veil)
    end
  end
  -- :restart adds "-p" to argv with no file; Neovim names that buffer
  -- "minimal" (argv0). Treat it as no files so the session restores.
  local _argc = 0
  for _, a in ipairs(vim.fn.argv()) do if a ~= "-p" then _argc = _argc + 1 end end
  if _argc > 0 then
    mark_restored()
    if was_reload then
      pcall(os.remove, reload_marker_file)
      vim.g._minimal_reload_restore = true
      vim.defer_fn(function() vim.g._minimal_reload_restore = false end, 2000)
      local data = read_session_table()
      if data then
        local sw = tonumber(data.sidebar_width)
        if sw and sw >= 16 and sw <= 90 then set_saved_sidebar_width(sw) end
        -- Let SessionLoadPost restore sidebar first, then terminal; only seed height now
        local th = tonumber(data.terminal_height)
        if th and th >= 4 and th <= 80 then
          local ok_tm, term = pcall(require, "minimal_terminal")
          if ok_tm and term and term.set_term_height then pcall(term.set_term_height, th) end
        end
      end
      vim.defer_fn(function()
        local ok_u, ui_m = pcall(require, "minimal_ui")
        if ok_u and ui_m and ui_m.end_reload_veil then pcall(ui_m.end_reload_veil) end
      end, 20)
    end
    return
  end
  local prev_crashed = crash_flag_exists()
  if prev_crashed and not was_reload then
    vim.notify("Crash recovery: restoring previous session", vim.log.levels.INFO)
  end
  -- Read saved width before chrome/tree setup so first open uses it.
  local pre_saved_w = read_saved_sidebar_width()
  if pre_saved_w then set_saved_sidebar_width(pre_saved_w) end
  local chrome = get_chrome()
  if chrome.ensure_ui_chrome then chrome.ensure_ui_chrome() end

  if ensure_valid_cwd then ensure_valid_cwd() end
  local home_dir = vim.fn.expand("~")
  local current_cwd = (safe_getcwd and safe_getcwd()) or vim.fn.getcwd()
  local prefs = require("minimal_prefs")
  local p = prefs.prefs or {}
  local want_explorer = not (p.explorerShowOnStartup == false)
  local saved_sidebar_width = nil

  local function open_fallback_home()
    mark_restored()
    if want_explorer then
      local ok_t, t_api = pcall(require, "nvim-tree.api")
      if ok_t then
        pcall(t_api.tree.open, { focus = false })
        local tw = t_api.tree.winid()
        if tw and vim.api.nvim_win_is_valid(tw) then
          local _sw = chrome.sidebar_width or 24
          if _sw < 16 then _sw = 16 end
          if _sw > 60 then _sw = 60 end
          chrome.sidebar_width = _sw
          pcall(function() vim.wo[tw].winfixwidth = true end)
          if vim.api.nvim_win_is_valid(tw) and vim.api.nvim_win_get_width(tw) ~= _sw then pcall(vim.api.nvim_win_set_width, tw, _sw) end
        end
        local ed = find_editor_win()
        if ed and vim.api.nvim_win_is_valid(ed) then
          vim.api.nvim_set_current_win(ed)
        end
      end
    end
    local homescreen = require("minimal_homescreen")
    if homescreen.open_homescreen then homescreen.open_homescreen() end
  end

  local crashed = prev_crashed or was_reload
  pcall(os.remove, reload_marker_file)
  -- Reload should feel calm: skip fade and extra repaint work.
  vim.g._minimal_reload_restore = was_reload and true or false
  if was_reload then
    -- Clear after first paint window so normal fades still work later.
    vim.defer_fn(function() vim.g._minimal_reload_restore = false end, 2000)
  end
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
  saved_sidebar_width = tonumber(data.sidebar_width)
  if saved_sidebar_width and (saved_sidebar_width < 16 or saved_sidebar_width > 90) then
    saved_sidebar_width = nil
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

  do
    local _ed = find_editor_win()
    if _ed and vim.api.nvim_win_is_valid(_ed) then vim.api.nvim_set_current_win(_ed) end
  end
  if data.active_file and vim.fn.filereadable(data.active_file) == 1 then
    vim.cmd("silent! edit " .. vim.fn.fnameescape(data.active_file))
    last_active_file = data.active_file
    if data.cursor and type(data.cursor) == "table" and data.cursor[1] then
      local lc = vim.api.nvim_buf_line_count(0)
      local row = math.max(1, math.min(math.floor(tonumber(data.cursor[1]) or 1), math.max(1, lc)))
      local line = vim.api.nvim_buf_get_lines(0, row - 1, row, false)[1] or ""
      local col = math.max(0, math.min(math.floor(tonumber(data.cursor[2]) or 0), #line))
      pcall(vim.api.nvim_win_set_cursor, 0, { row, col })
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
    -- The "Open Explorer On Launch" setting controls startup in both
    -- directions; the session's sidebar_open flag no longer overrides it
    -- (previously the setting was dead on this restore path).
    if want_explorer then
      local _ch_pre = get_chrome()
      local _pre_w = _ch_pre.sidebar_width or 24
      if _pre_w < 16 then _pre_w = 16 end
      if _pre_w > 90 then _pre_w = 90 end
      _ch_pre.sidebar_width = _pre_w
      pcall(t_api.tree.open, { focus = false })
      local _tw0 = t_api.tree.winid()
      if _tw0 and vim.api.nvim_win_is_valid(_tw0) then
        pcall(function() vim.wo[_tw0].winfixwidth = true end)
        pcall(vim.api.nvim_win_set_width, _tw0, _pre_w)
      end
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
      local _ch = get_chrome()
      local _sw2 = _ch.sidebar_width or 24
      if _sw2 < 16 then _sw2 = 16 end
      if _sw2 > 90 then _sw2 = 90 end
      _ch.sidebar_width = _sw2
      pcall(function() vim.wo[tw].winfixwidth = true end)
      if vim.api.nvim_win_is_valid(tw) and vim.api.nvim_win_get_width(tw) ~= _sw2 then pcall(vim.api.nvim_win_set_width, tw, _sw2) end
    end
  end

  mark_restored()

  -- Post-restore sweep: opening the tree creates a scratch split first
  -- (see chrome's view.open wrapper) and that empty buffer can survive
  -- as a stray "empty file" tab until the next reload. The homescreen
  -- buffer named "minimal" shows the same way when its filetype is not
  -- set yet. Delete leftover empty buffers at once, not only hidden
  -- ones. Width is set before the tree opens (see above) so the first
  -- layout is already correct and does not jump wide then narrow.
  local function sweep_and_fix(final_w)
    for _, b in ipairs(vim.api.nvim_list_bufs()) do
      if vim.api.nvim_buf_is_valid(b) then
        local nm = vim.api.nvim_buf_get_name(b)
        local ft = vim.bo[b].filetype
        local is_home = vim.b[b].is_homescreen or ft == "minimal_home"
        local is_tree = ft == "NvimTree"
        if not is_home and not is_tree and vim.bo[b].buftype == "" then
          local is_phantom_minimal = (nm == "minimal") or (vim.fn.fnamemodify(nm, ":t") == "minimal" and vim.fn.filereadable(nm) ~= 1)
          if nm == "" or is_phantom_minimal then
            local empty = true
            if vim.api.nvim_buf_line_count(b) == 1 then
              local lines = vim.api.nvim_buf_get_lines(b, 0, 1, false)
              empty = (not lines[1] or lines[1] == "")
            elseif vim.api.nvim_buf_line_count(b) > 1 then
              empty = false
            end
            if empty and not vim.bo[b].modified then
              local displayed = #vim.fn.win_findbuf(b) > 0
              if not displayed then
                vim.bo[b].buflisted = false
                pcall(vim.api.nvim_buf_delete, b, { force = true })
              elseif vim.bo[b].buflisted then
                -- Displayed but shown as a tab: unlist it now so the
                -- tab bar hides it, even if the window still shows it.
                vim.bo[b].buflisted = false
              end
            end
          end
        end
        -- Homescreen buffer must never appear as a file tab.
        if is_home and vim.bo[b].buflisted then
          vim.bo[b].buflisted = false
        end
      end
    end
    local ok_t2, t_api2 = pcall(require, "nvim-tree.api")
    if ok_t2 and t_api2 and t_api2.tree then
      local tw2 = t_api2.tree.winid()
      if tw2 and vim.api.nvim_win_is_valid(tw2) then
        local wfix = tonumber(final_w) or 24
        if wfix < 16 then wfix = 16 end
        if wfix > 90 then wfix = 90 end
        local ch2 = get_chrome()
        ch2.sidebar_width = wfix
        pcall(function() vim.wo[tw2].winfixwidth = true end)
        if vim.api.nvim_win_is_valid(tw2) and vim.api.nvim_win_get_width(tw2) ~= wfix then pcall(vim.api.nvim_win_set_width, tw2, wfix) end
      end
    end
  end
  local defer_w = (get_chrome().sidebar_width) or 24
  pcall(sweep_and_fix, defer_w)

  if opened_any then
    local ed = find_editor_win()
    if ed and vim.api.nvim_win_is_valid(ed) then
      vim.api.nvim_set_current_win(ed)
      pcall(vim.cmd, "startinsert")
    end
  else
    -- Workspace folder opened with no open files -> show Homescreen!
    local homescreen = require("minimal_homescreen")
    if homescreen.open_homescreen then
      homescreen.open_homescreen()
    end
  end

  restore_terminal_from_session(data, was_reload)
  if _G.apply_minimal_prefs then
    pcall(_G.apply_minimal_prefs)
  end
  if was_reload then
    local ok_u, ui_m = pcall(require, "minimal_ui")
    if ok_u and ui_m and ui_m.end_reload_veil then
      vim.schedule(function() pcall(ui_m.end_reload_veil) end)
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

safe_autocmd("BufLeave", {
  callback = function(args)
    local b = args.buf
    if not b or not vim.api.nvim_buf_is_valid(b) then return end
    if vim.bo[b].buftype ~= "" then return end
    local path = vim.api.nvim_buf_get_name(b)
    if path == "" then return end
    local win = vim.api.nvim_get_current_win()
    if win and vim.api.nvim_win_is_valid(win) and vim.api.nvim_win_get_buf(win) == b then
      local cur = vim.api.nvim_win_get_cursor(win)
      if cur and cur[1] then last_cursors[path] = { cur[1], cur[2] or 0 } end
    end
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
      local sm = package.loaded["minimal_settings"]
      if sm and sm.flush_pending then pcall(sm.flush_pending) end
      local ok_p, mp = pcall(require, "minimal_prefs")
      if ok_p and mp and mp.save then pcall(mp.save) end
      autosave_all_modified()
      save_session()
      clear_crash_flag()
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

-- Show homescreen as early as possible (UI attach) so the first painted frame
-- is never an empty untitled buffer, even when the UI connects before VimEnter.
safe_autocmd("UIEnter", {
  once = true,
  callback = function()
    if reload_marker_exists() then
      pcall(function() require("minimal_chrome").ensure_ui_chrome() end)
      pcall(function()
        local ok_u, ui_m = pcall(require, "minimal_ui")
        if ok_u and ui_m and ui_m.begin_reload_veil then ui_m.begin_reload_veil() end
      end)
    end
  end,
})

-- If the UI is already attached when this module loads, handle it now.
if #vim.api.nvim_list_uis() > 0 and reload_marker_exists() then
  pcall(function() require("minimal_chrome").ensure_ui_chrome() end)
  pcall(function()
    local ok_u, ui_m = pcall(require, "minimal_ui")
    if ok_u and ui_m and ui_m.begin_reload_veil then ui_m.begin_reload_veil() end
  end)
end

local _vim_enter_started = false
local function on_vim_enter()
  if _vim_enter_started then return end
  _vim_enter_started = true
  vim.g.startup_done = true
  local function mark_session_active()
    if #vim.api.nvim_list_uis() > 0 then
      set_crash_flag()
    end
  end
  local _argc2 = 0
  for _, a in ipairs(vim.fn.argv()) do if a ~= "-p" then _argc2 = _argc2 + 1 end end
  if _argc2 == 0 or reload_marker_exists() then
    -- Show homescreen immediately (before heavy UI chrome loads) so the
    -- first painted frame appears fast and never flashes an empty buffer.
    pcall(function()
      local ok_h, hs = pcall(require, "minimal_homescreen")
      if ok_h and hs and hs.open_homescreen then hs.open_homescreen() end
    end)
    -- Let Neovide flush the Homescreen frame before initializing sidebar/session.
    -- Write the crash flag only AFTER restore_session() checks the previous run's flag.
    if reload_marker_exists() then
      pcall(function() require("minimal_chrome").ensure_ui_chrome() end)
      restore_session()
      mark_session_active()
    else
      vim.schedule(function()
        pcall(function() require("minimal_chrome").ensure_ui_chrome() end)
        restore_session()
        mark_session_active()
      end)
    end
  else
    mark_session_active()
  end
  if _argc2 == 0 or reload_marker_exists() then
    -- First-run onboarding: show tooling detection if no prior session
    if _argc2 == 0 then
      vim.schedule(function()
          local session_file = vim.fn.stdpath("state") .. "/last_session.json"
local workspace_sessions_file = vim.fn.stdpath("state") .. "/workspace_sessions.json"
local workspace_list_file = vim.fn.stdpath("state") .. "/minimal_workspaces.json"

local function norm_ws_dir(dir)
  if not dir or dir == "" then return "" end
  local norm = (core_utils.normalize_dir_path and core_utils.normalize_dir_path(dir)) or vim.fn.fnamemodify(dir, ":p"):gsub("/+$", "")
  if norm == "" then norm = "/" end
  return norm
end

local function read_json_table(path)
  if vim.fn.filereadable(path) ~= 1 then return nil end
  local f = io.open(path, "r")
  if not f then return nil end
  local raw = f:read("*a")
  f:close()
  local okj, decoded = pcall(vim.fn.json_decode, raw)
  if not okj or type(decoded) ~= "table" then return nil end
  return decoded
end

local function write_workspace_snapshot(data)
  if type(data) ~= "table" or not data.cwd or data.cwd == "" then return end
  local cwd_key = norm_ws_dir(data.cwd)
  if cwd_key == "" or vim.fn.isdirectory(cwd_key) ~= 1 then return end
  local ws = read_json_table(workspace_sessions_file) or {}
  ws[cwd_key] = {
    cwd = cwd_key,
    files = data.files or {},
    active_file = data.active_file,
    cursor = data.cursor,
    expanded_dirs = data.expanded_dirs or {},
    updated_at = os.time(),
  }
  -- Cap stored workspaces to the 24 most recently used
  local entries = {}
  for k, v in pairs(ws) do
    if type(v) == "table" and v.cwd then
      entries[#entries + 1] = { k = k, t = tonumber(v.updated_at) or 0 }
    end
  end
  if #entries > 24 then
    table.sort(entries, function(a, b) return a.t > b.t end)
    for i = 25, #entries do ws[entries[i].k] = nil end
  end
  pcall(vim.fn.mkdir, vim.fn.fnamemodify(workspace_sessions_file, ":p:h"), "p")
  local wf = io.open(workspace_sessions_file, "w")
  if wf then
    wf:write(vim.fn.json_encode(ws))
    wf:close()
  end
end
          if vim.fn.filereadable(session_file) ~= 1 then
            local keys_mod = require("minimal_keys")
            if keys_mod.minimal_onboard then pcall(keys_mod.minimal_onboard) end
          end
        end)
      end
    else
      mark_restored()
    end
end
M.start_after_fast_boot = on_vim_enter
safe_autocmd("VimEnter", {
  nested = true,
  callback = on_vim_enter,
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

M.has_restorable_session = function(target_dir)
  local cwd_key = norm_ws_dir(target_dir or ((safe_getcwd and safe_getcwd()) or vim.fn.getcwd()))
  local ws = read_json_table(workspace_sessions_file) or {}
  local data = ws[cwd_key]
  if not data then
    local last = read_session_table()
    if last and norm_ws_dir(last.cwd) == cwd_key then
      data = last
    end
  end
  if type(data) ~= "table" or type(data.files) ~= "table" then
    return { ok = false, count = 0, files = {} }
  end
  local uv_r = vim.uv or vim.loop
  local valid = {}
  for _, p in ipairs(data.files) do
    if type(p) == "string" and p ~= "" and uv_r.fs_stat(p) then
      table.insert(valid, p)
    end
  end
  return {
    ok = (#valid > 0),
    count = #valid,
    files = valid,
    active_file = data.active_file,
    cursor = data.cursor,
    updated_at = data.updated_at,
  }
end

M.continue_last_session = function(target_dir)
  local info = M.has_restorable_session(target_dir)
  if not info.ok or #info.files == 0 then
    return false
  end
  local ed = find_editor_win()
  if not ed or not vim.api.nvim_win_is_valid(ed) then
    vim.cmd("aboveleft split")
    ed = vim.api.nvim_get_current_win()
  else
    vim.api.nvim_set_current_win(ed)
  end
  local old_bufs = {}
  for _, b in ipairs(vim.api.nvim_list_bufs()) do
    if vim.api.nvim_buf_is_valid(b) and (vim.bo[b].filetype == "minimal_home" or vim.b[b].is_homescreen) then
      old_bufs[#old_bufs + 1] = b
    end
  end
  for _, fpath in ipairs(info.files) do
    pcall(vim.cmd, "silent! badd " .. vim.fn.fnameescape(fpath))
  end
  local active = (info.active_file and vim.fn.filereadable(info.active_file) == 1) and info.active_file or info.files[1]
  if active then
    pcall(vim.cmd, "silent! edit " .. vim.fn.fnameescape(active))
    if type(info.cursor) == "table" and tonumber(info.cursor[1]) then
      pcall(vim.api.nvim_win_set_cursor, ed, { math.max(1, tonumber(info.cursor[1]) or 1), math.max(0, tonumber(info.cursor[2]) or 0) })
    end
  end
  for _, hb in ipairs(old_bufs) do
    if vim.api.nvim_buf_is_valid(hb) then
      pcall(vim.api.nvim_buf_delete, hb, { force = true })
    end
  end
  mark_restored()
  vim.g.explicit_workspace_opened = true
  if _G.sync_top_tabline then pcall(_G.sync_top_tabline) end
  if vim.bo[vim.api.nvim_get_current_buf()].modifiable then pcall(vim.cmd, "startinsert") end
  return true
end

M.get_recent_projects = function(limit)
  limit = tonumber(limit) or 3
  local cur_cwd = norm_ws_dir((safe_getcwd and safe_getcwd()) or vim.fn.getcwd())
  local ws = read_json_table(workspace_sessions_file) or {}
  local listed_ws = read_json_table(workspace_list_file) or {}
  local merged = {}
  local seen = {}

  local function push_dir(dir, updated_at, files)
    local nd = norm_ws_dir(dir)
    if nd == "" or seen[nd] or vim.fn.isdirectory(nd) ~= 1 then return end
    seen[nd] = true
    local valid_count = 0
    if type(files) == "table" then
      for _, fp in ipairs(files) do
        if type(fp) == "string" and vim.fn.filereadable(fp) == 1 then
          valid_count = valid_count + 1
        end
      end
    end
    merged[#merged + 1] = {
      path = nd,
      name = vim.fn.fnamemodify(nd, ":t"),
      file_count = valid_count,
      updated_at = tonumber(updated_at) or 0,
      is_current = (nd == cur_cwd),
    }
  end

  for _, v in pairs(ws) do
    if type(v) == "table" and v.cwd then
      push_dir(v.cwd, v.updated_at, v.files)
    end
  end
  for _, d in ipairs(listed_ws) do
    if type(d) == "string" then
      push_dir(d, 0, nil)
    end
  end

  table.sort(merged, function(a, b)
    if a.is_current ~= b.is_current then return not a.is_current end
    if a.updated_at ~= b.updated_at then return a.updated_at > b.updated_at end
    return a.name:lower() < b.name:lower()
  end)

  local out = {}
  for i = 1, math.min(limit, #merged) do
    out[i] = merged[i]
  end
  return out
end

return M
