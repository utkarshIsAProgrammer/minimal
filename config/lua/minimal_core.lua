-- =============================================================================
-- Minimal Code Editor Core (Modular Architecture)
-- Crafted by indiedev
-- =============================================================================

-- ERROR SUPPRESSION LAYER (user never sees any vim error)
local _orig_notify = vim.notify
vim.notify = function(msg, level, opts)
  if type(msg) == "string" and (msg:match("E%d+") or msg:match("Vim:E") or msg:match("ID already taken")) then
    return
  end
  return _orig_notify(msg, level, opts)
end

vim.opt.errorbells = false
vim.opt.visualbell = false
vim.opt.shortmess:append("c")
vim.o.more = false
vim.o.messagesopt = "wait:0,history:500,progress:c"
vim.opt.shortmess:append("t")
vim.opt.shortmess:append("T")
vim.opt.cmdheight = 2
vim.opt.shortmess:append("I")
vim.opt.cmdheight = 0
vim.opt.showmode = false
vim.opt.ruler = false
vim.opt.laststatus = 2

-- Safe autocmd wrapper
_G.safe_autocmd = function(events, opts)
  local cb = opts.callback
  opts.callback = function(...)
    pcall(cb, ...)
  end
  if not opts.group and not opts.buffer then
    local info = debug.getinfo(2, "Sl")
    local src = (info and info.source or "?"):gsub("[^%w]", "_")
    local grp_name = "MinimalAuto_" .. src .. "_" .. (info and info.currentline or 0)
    opts.group = vim.api.nvim_create_augroup(grp_name, { clear = true })
  end
  vim.api.nvim_create_autocmd(events, opts)
end

if not vim.g._minimal_paths_added then
  local is_win_core = (vim.fn.has("win32") == 1)
  local path_sep_core = is_win_core and ";" or ":"
  local home_dir = vim.fn.expand("~")
  local extra_paths = is_win_core
    and { (vim.env.LOCALAPPDATA or home_dir) .. "\\minimal-bin", (vim.env.APPDATA or home_dir) .. "\\npm", home_dir .. "\\go\\bin" }
    or { home_dir .. "/.local/bin", home_dir .. "/go/bin" }
  for _, p in ipairs(extra_paths) do
    local st = (vim.uv or vim.loop).fs_stat(p)
    if st and st.type == "directory" and not (vim.env.PATH or ""):find(p, 1, true) then
      vim.env.PATH = p .. path_sep_core .. (vim.env.PATH or "")
    end
  end
  vim.g._minimal_paths_added = true
end

-- Load all modules
require("minimal_core_utils")
require("minimal_prefs")
local minimal_chrome = require("minimal_chrome")
require("minimal_folding")
require("minimal_diagnostics")
require("minimal_terminal_colors")
require("minimal_ui_state")
require("minimal_statusline")

-- Initialize UI chrome (loads nvim-tree, bufferline, gitsigns, etc.)
pcall(minimal_chrome.ensure_ui_chrome)

-- Prose spell filetypes
local prose_spell_fts = {
  "markdown", "text", "gitcommit", "gitrebase", "mail", "asciidoc",
  "org", "rst", "tex", "plaintex", "typst", "latex", "context", "norg",
}
_G._prose_spell_fts = prose_spell_fts
_G.ensure_code_spell = require("minimal_ui_state").ensure_code_spell or function() end
_G.enforce_buffer_mode = require("minimal_ui_state").enforce_buffer_mode or function() end

-- Vim mode
_G.vim_mode_active = false
local _blocked_ctrl_keys = { "<C-l>", "<C-o>", "<C-r>", "<C-t>", "<C-^>", "<C-@>" }
local function _block_ctrl_keys()
  for _, k in ipairs(_blocked_ctrl_keys) do
    vim.keymap.set({ "i", "n", "v", "s" }, k, "<nop>", { silent = true })
  end
end
local function _unblock_ctrl_keys()
  for _, k in ipairs(_blocked_ctrl_keys) do
    pcall(vim.keymap.del, { "i", "n", "v", "s" }, k)
  end
end
_G.set_vim_mode = require("minimal_ui_state").set_vim_mode
_G.toggle_vim_mode = require("minimal_ui_state").toggle_vim_mode

local M = {}
-- Apply prefs (delegates to prefs module)
M.apply_minimal_prefs = function(opts)
  opts = opts or {}
  local prefs = require("minimal_prefs")
  local p = prefs.prefs or prefs.defaults
  if opts.sync_legacy then
    p.lineNumbers = p.relativenumber and "relative" or (p.lineNumbers == "off" and "off" or "on")
  else
    p.relativenumber = (p.lineNumbers == "relative")
  end

  local ts = math.max(1, math.min(16, tonumber(p.tabSize) or 2))
  local exp = (p.insertSpaces ~= false)
  vim.opt_global.tabstop = ts
  vim.opt_global.shiftwidth = ts
  vim.opt_global.softtabstop = ts
  vim.opt_global.expandtab = exp
  vim.opt_global.wrap = (p.wrap ~= false)
  vim.opt_global.number = (p.lineNumbers ~= "off")
  vim.opt_global.relativenumber = (p.lineNumbers == "relative")
  vim.opt_global.cursorline = (p.cursorLineHighlight ~= false)
  vim.opt_global.signcolumn = p.signColumn or "yes:1"
  vim.opt_global.scrolloff = math.max(0, math.min(20, tonumber(p.scrollOff) or 2))
  vim.opt_global.mouse = (p.mouseSupport == false) and "" or "a"
  vim.opt_global.autoread = (p.autoReload ~= false)
  vim.opt_global.fixeol = (p.insertFinalNewline ~= false)
  vim.opt.mouse = (p.mouseSupport == false) and "" or "a"
  vim.opt.autoread = (p.autoReload ~= false)
  vim.opt.showtabline = (p.showTopTabBar == false) and 0 or 2
  local term_open = false
  if _G.get_term_win then
    local tw = _G.get_term_win()
    term_open = (tw ~= nil and vim.api.nvim_win_is_valid(tw))
  end
  local ls = (p.showStatusBar == false) and 0 or 2
  if term_open then ls = 0 end
  vim.opt_global.laststatus = ls
  vim.opt.laststatus = ls
  vim.opt_global.showtabline = (p.showTopTabBar == false) and 0 or 2
  do
    local cb = vim.api.nvim_get_current_buf()
    local cft = vim.api.nvim_buf_is_valid(cb) and vim.bo[cb].filetype or ""
    if _G.active_menu_close_fn ~= nil and _G.set_picker_cursor then
      _G.set_picker_cursor("MenuCursorHidden")
    elseif vim.api.nvim_buf_is_valid(cb) and (cft == "minimal_home" or vim.b[cb].is_homescreen) and _G.set_picker_cursor then
      _G.set_picker_cursor("HomescreenCursorHidden")
    elseif cft == "NvimTree" and _G.hide_sidebar_cursor then
      _G.hide_sidebar_cursor()
    else
      vim.opt.guicursor = _G.get_default_guicursor()
    end
  end

  _G.minimal_autosave_enabled = (p.autoSave ~= "off")
  _G.spotlight_dimmer_enabled = (p.dimMenuBackdrop == true)
  if _G.minimal_last_oled ~= nil then
    if (_G.minimal_last_oled ~= (p.oledBlack == true)) then
      if _G.ThemeEngine and _G.ThemeEngine.apply_theme then
        local t = (p.colorTheme) or "onedark"
        pcall(_G.ThemeEngine.apply_theme, t)
      end
    end
  end
  _G.minimal_last_oled = (p.oledBlack == true)
  if p.oledBlack == true then
    pcall(vim.api.nvim_set_hl, 0, "Normal", { bg = "#000000" })
    pcall(vim.api.nvim_set_hl, 0, "NormalNC", { bg = "#000000" })
    pcall(vim.api.nvim_set_hl, 0, "SignColumn", { bg = "#000000" })
    pcall(vim.api.nvim_set_hl, 0, "EndOfBuffer", { bg = "#000000" })
  end

  vim.opt_global.listchars = { tab = "→ ", trail = "·", nbsp = "␣", space = "·", extends = "›", precedes = "‹" }

  vim.opt_global.confirm = (p.confirmUnsavedOnQuit ~= false)
  vim.opt_global.autoindent = (p.autoIndent ~= false)
  vim.opt_global.smartindent = (p.smartIndent ~= false)
  vim.opt_global.smoothscroll = (p.smoothScroll ~= false)
  _G.minimal_autosave_enabled = (p.autoSave ~= "off")

  -- Apply window & buffer local options cleanly per window
  for _, w in ipairs(vim.api.nvim_list_wins()) do
    if _G.sync_window_editor_options then
      _G.sync_window_editor_options(w, opts)
    end
  end

  if minimal_chrome.apply_rainbow_hls then pcall(minimal_chrome.apply_rainbow_hls) end
  if package.loaded["ibl"] then
    local ok_i, ibl = pcall(require, "ibl")
    if ok_i and ibl.update then
      pcall(ibl.update, { enabled = (p.indent_guides ~= false) })
    end
  end
  if package.loaded["rainbow-delimiters"] then
    local ok_rd, rd = pcall(require, "rainbow-delimiters")
    if ok_rd then
      for _, b in ipairs(vim.api.nvim_list_bufs()) do
        if vim.api.nvim_buf_is_valid(b) and vim.bo[b].buftype == "" and not vim.b[b].minimal_large_file then
          if p.rainbowBrackets ~= false and rd.enable then
            pcall(rd.enable, b)
          elseif p.rainbowBrackets == false and rd.disable then
            pcall(rd.disable, b)
          end
        end
      end
    end
  end
  if _G.apply_terminal_ansi_colors then pcall(_G.apply_terminal_ansi_colors) end
  if _G.apply_focus_mode then pcall(_G.apply_focus_mode, p.focusMode) end
  if _G.apply_zen_dim then pcall(_G.apply_zen_dim, p.zenDim) end
  if _G.apply_spell_highlights then pcall(_G.apply_spell_highlights) end
end

-- Boot after paint (load LSP, chrome, etc.)
local function bootstrap_after_paint()
  pcall(_G.apply_minimal_prefs)
  if _G.apply_minimal_diagnostic_config then pcall(_G.apply_minimal_diagnostic_config) end
  if _G.apply_terminal_ansi_colors then pcall(_G.apply_terminal_ansi_colors) end

  local is_win = (vim.fn.has("win32") == 1)
  _G.safe_autocmd({ "UIEnter", "InsertEnter" }, {
    once = true,
    callback = function(ev)
      if vim.v.vim_did_enter == 0 then
        vim.defer_fn(require("minimal_lsp").bootstrap_once, 25)
        vim.defer_fn(function() if minimal_chrome.ensure_ui_chrome then minimal_chrome.ensure_ui_chrome() end end, 50)
      elseif ev.event == "InsertEnter" or is_win then
        vim.schedule(require("minimal_lsp").bootstrap_once)
        vim.schedule(function() if minimal_chrome.ensure_ui_chrome then minimal_chrome.ensure_ui_chrome() end end)
      else
        require("minimal_lsp").bootstrap_once()
        if minimal_chrome.ensure_ui_chrome then minimal_chrome.ensure_ui_chrome() end
      end
    end,
  })

  -- Lazy Markdown suite
  _G.safe_autocmd("FileType", {
    pattern = "markdown",
    callback = function(args)
      local function attach_md()
        if not args.buf or not vim.api.nvim_buf_is_valid(args.buf) then return end
        pcall(require, "minimal_markdown")
        if _G.setup_markdown_buffer then pcall(_G.setup_markdown_buffer, args.buf) end
      end
      if vim.v.vim_did_enter == 0 then vim.schedule(attach_md) else attach_md() end
    end,
  })

  -- File watcher
  _G.safe_autocmd(is_win and { "FocusGained", "BufEnter" } or { "FocusGained", "BufEnter", "CursorHold" }, {
    callback = function()
      if vim.fn.getcmdwintype() == "" then vim.cmd("checktime") end
    end,
  })
  _G.safe_autocmd("FileChangedShell", {
    callback = function(args)
      local buf = args.buf
      if vim.bo[buf].modified then
        vim.notify("File changed on disk. Use :e! to reload or :w to overwrite.", vim.log.levels.WARN)
      else
        vim.cmd("edit!")
      end
    end,
  })

  -- Clear stale fold state
  _G.safe_autocmd({ "BufDelete", "BufWipeout" }, {
    callback = function(args)
      local wins = vim.fn.win_findbuf(args.buf)
      if #wins == 0 then return end
      vim.schedule(function()
        for _, win in ipairs(wins) do
          if vim.api.nvim_win_is_valid(win) then
            if _G.refresh_folds_preserving_closed then _G.refresh_folds_preserving_closed(win) end
          end
        end
      end)
    end,
  })

  -- closeEmptyTabs
  _G.safe_autocmd("BufDelete", {
    callback = function(ev)
      local p = _G.minimal_prefs or _G.minimal_default_prefs or {}
      if p.closeEmptyTabs == false then return end
      vim.schedule(function()
        if #vim.api.nvim_list_wins() <= 1 then return end
        for _, win in ipairs(vim.api.nvim_list_wins()) do
          if vim.api.nvim_win_is_valid(win) then
            local ok, buf = pcall(vim.api.nvim_win_get_buf, win)
            if ok and vim.api.nvim_buf_is_valid(buf) and vim.bo[buf].buftype == "" and vim.api.nvim_buf_get_name(buf) == "" and not vim.bo[buf].modified then
              local ft = vim.bo[buf].filetype
              if ft ~= "NvimTree" and ft ~= "minimal_home" then
                pcall(vim.api.nvim_win_close, win, true)
              end
            end
          end
        end
      end)
    end,
  })
end

_G.safe_autocmd("UIEnter", { once = true, callback = bootstrap_after_paint })

-- One-click update
local minimal_paths = function()
  local is_win = (vim.fn.has("win32") == 1)
  local mr = vim.env.MINIMAL_ROOT
  local repo_dir, cfg_dir, site_dir, assets_dir, luac_dir, is_bundle
  if mr and mr ~= "" and vim.fn.isdirectory(mr .. "/.git") == 1 then
    repo_dir = mr
    cfg_dir = mr .. "/config"
    site_dir = mr .. "/site"
    assets_dir = mr .. "/assets"
    luac_dir = mr .. "/luac"
    is_bundle = false
  else
    repo_dir = ""
    cfg_dir = is_win and (vim.fn.stdpath("config") .. "\\minimal") or vim.fn.expand("~/.config/minimal")
    site_dir = is_win and (vim.fn.stdpath("data") .. "\\site") or vim.fn.expand("~/.local/share/minimal/site")
    assets_dir = is_win and (vim.fn.stdpath("data") .. "\\minimal-assets") or vim.fn.expand("~/.local/share/minimal/assets")
    luac_dir = is_win and (vim.fn.stdpath("cache") .. "\\minimal-luac") or vim.fn.expand("~/.cache/minimal/luac")
    is_bundle = true
  end
  return { is_bundle = is_bundle, repo_dir = repo_dir, cfg_dir = cfg_dir, site_dir = site_dir, assets_dir = assets_dir, luac_dir = luac_dir }
end

_G.run_minimal_update = function()
  if _G._minimal_updating then
    vim.notify("Minimal update already in progress...", vim.log.levels.INFO)
    return
  end
  local paths = minimal_paths()
  local is_win = (vim.fn.has("win32") == 1)
  if is_win then
    if vim.fn.executable("pwsh") == 0 and vim.fn.executable("powershell") == 0 then
      vim.notify("PowerShell is required for MinimalUpdate on Windows.", vim.log.levels.ERROR)
      return
    end
  else
    for _, req in ipairs({ "curl", "tar" }) do
      if vim.fn.executable(req) == 0 and vim.fn.isdirectory(paths.repo_dir .. "/.git") == 0 then
        vim.notify("MinimalUpdate requires '" .. req .. "' in PATH.", vim.log.levels.ERROR)
        return
      end
    end
  end

  _G._minimal_updating = true
  local update_notif_id = vim.notify("Updating...", vim.log.levels.INFO, { timeout = false, title = "Minimal Update" })

  local env_vars = {
    MINIMAL_IS_BUNDLE = paths.is_bundle and "1" or "0",
    MINIMAL_REPO_DIR = paths.repo_dir,
    MINIMAL_TARGET_CFG = paths.cfg_dir,
    MINIMAL_SITE_DIR = paths.site_dir,
    MINIMAL_ASSETS_DIR = paths.assets_dir,
    MINIMAL_LUAC_DIR = paths.luac_dir,
  }

  local cmd
  if is_win then
    local shell_bin = (vim.fn.executable("pwsh") == 1) and "pwsh" or "powershell"
    local ps_script = [[
$ErrorActionPreference = 'Stop'
$repo = $env:MINIMAL_REPO_DIR
$cfg  = $env:MINIMAL_TARGET_CFG
$site = $env:MINIMAL_SITE_DIR
$luac = $env:MINIMAL_LUAC_DIR
if (-not (Test-Path $cfg)) { New-Item -ItemType Directory -Force -Path $cfg | Out-Null }
if ($env:MINIMAL_IS_BUNDLE -ne '1' -and $repo -and (Test-Path (Join-Path $repo '.git'))) {
  $prev = $ErrorActionPreference; $ErrorActionPreference = 'Continue'
  & git -C $repo fetch --depth 1 origin main --quiet 2>$null
  & git -C $repo reset --hard origin/main --quiet 2>$null
  $ErrorActionPreference = $prev
  Copy-Item -Path (Join-Path $repo 'config\*') -Destination $cfg -Recurse -Force
} else {
  [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
  $zip = Join-Path $env:TEMP ('minimal-upd-' + [guid]::NewGuid().ToString('N') + '.zip')
  $ex  = Join-Path $env:TEMP ('minimal-upd-' + [guid]::NewGuid().ToString('N'))
  try {
    Invoke-WebRequest -Uri 'https://github.com/utkarshIsAProgrammer/minimal/archive/refs/heads/main.zip' -OutFile $zip -UseBasicParsing
    Expand-Archive -Path $zip -DestinationPath $ex -Force
    $src = Get-ChildItem -Path $ex -Directory | Select-Object -First 1
    if (-not $src -or -not (Test-Path (Join-Path $src.FullName 'config\init.lua'))) { throw 'Invalid archive' }
    Copy-Item -Path (Join-Path $src.FullName 'config\*') -Destination $cfg -Recurse -Force
  } finally {
    Remove-Item -Force $zip -ErrorAction SilentlyContinue
    Remove-Item -Recurse -Force $ex -ErrorAction SilentlyContinue
  }
}
$opt = Join-Path $site 'pack\plugins\opt'
if ((Get-Command git -ErrorAction SilentlyContinue) -and (Test-Path $opt)) {
  $prev = $ErrorActionPreference; $ErrorActionPreference = 'Continue'
  Get-ChildItem -Path $opt -Directory | ForEach-Object {
    if (Test-Path (Join-Path $_.FullName '.git')) {
      & git -C $_.FullName pull --ff-only --quiet 2>$null
    }
  }
  $ErrorActionPreference = $prev
}
if ($luac -and (Test-Path $luac)) { Remove-Item -Recurse -Force $luac -ErrorAction SilentlyContinue }
]]
    cmd = { shell_bin, "-NoProfile", "-ExecutionPolicy", "Bypass", "-Command", ps_script }
  else
    local sh_script = [[
set -euo pipefail
mkdir -p "$MINIMAL_TARGET_CFG"
if [ "${MINIMAL_IS_BUNDLE:-0}" != "1" ] && [ -d "$MINIMAL_REPO_DIR/.git" ] && command -v git >/dev/null 2>&1; then
  git -C "$MINIMAL_REPO_DIR" fetch --depth 1 origin main --quiet
  git -C "$MINIMAL_REPO_DIR" reset --hard origin/main --quiet
  cp -rf "$MINIMAL_REPO_DIR/config/." "$MINIMAL_TARGET_CFG/"
  if [ -d "$MINIMAL_REPO_DIR/assets" ] && [ -n "${MINIMAL_ASSETS_DIR:-}" ]; then
    mkdir -p "$MINIMAL_ASSETS_DIR"
    cp -rf "$MINIMAL_REPO_DIR/assets/." "$MINIMAL_ASSETS_DIR/"
  fi
else
  TMP="$(mktemp -d)"
  trap 'rm -rf "$TMP"' EXIT
  curl -fsSL "https://github.com/utkarshIsAProgrammer/minimal/archive/refs/heads/main.tar.gz" -o "$TMP/main.tar.gz"
  mkdir -p "$TMP/src"
  tar -xzf "$TMP/main.tar.gz" -C "$TMP/src" --strip-components=1
  [ -f "$TMP/src/config/init.lua" ] || exit 1
  cp -rf "$TMP/src/config/." "$MINIMAL_TARGET_CFG/"
  if [ -d "$TMP/src/assets" ] && [ -n "${MINIMAL_ASSETS_DIR:-}" ]; then
    mkdir -p "$MINIMAL_ASSETS_DIR"
    cp -rf "$TMP/src/assets/." "$MINIMAL_ASSETS_DIR/"
  fi
fi
if command -v git >/dev/null 2>&1 && [ -d "$MINIMAL_SITE_DIR/pack/plugins/opt" ]; then
  for d in "$MINIMAL_SITE_DIR/pack/plugins/opt"/*; do
    [ -d "$d/.git" ] && git -C "$d" pull --ff-only --quiet 2>/dev/null &
  done
  wait
fi
[ -n "${MINIMAL_LUAC_DIR:-}" ] && rm -rf "$MINIMAL_LUAC_DIR"
]]
    cmd = { "bash", "-c", sh_script }
  end

  local err_lines = {}
  vim.fn.jobstart(cmd, {
    env = env_vars,
    stderr_buffered = true,
    on_stderr = function(_, data)
      if data then
        for _, line in ipairs(data) do
          if line ~= "" then table.insert(err_lines, line) end
        end
      end
    end,
    on_exit = function(_, code)
      vim.schedule(function()
        _G._minimal_updating = false
        if code == 0 then
          vim.notify("Restart to apply changes", vim.log.levels.INFO, { timeout = 5000, title = "Minimal Update", replaces = update_notif_id })
        else
          local detail = (#err_lines > 0) and (": " .. table.concat(err_lines, " | ")) or ""
          vim.notify("Update failed (exit " .. code .. ")" .. detail, vim.log.levels.ERROR, { timeout = 5000, title = "Minimal Update", replaces = update_notif_id })
        end
      end)
    end,
  })
end
vim.api.nvim_create_user_command("MinimalUpdate", function() _G.run_minimal_update() end, { desc = "Update Minimal config and plugins from GitHub" })

-- Bookmarks
_G.minimal_bookmarks = _G.minimal_bookmarks or {}
local bm_file = vim.fn.stdpath("state") .. "/minimal_bookmarks.json"
local function load_bookmarks()
  local f = io.open(bm_file, "r")
  if not f then return end
  local raw = f:read("*a"); f:close()
  local ok, dec = pcall(vim.fn.json_decode, raw)
  if ok and type(dec) == "table" then _G.minimal_bookmarks = dec end
end
local function save_bookmarks()
  local f = io.open(bm_file, "w")
  if f then f:write(vim.fn.json_encode(_G.minimal_bookmarks)); f:close() end
end
load_bookmarks()
_G.toggle_bookmark = function()
  local path = vim.fn.expand("%:p")
  if path == "" then vim.notify("No file to bookmark", vim.log.levels.INFO); return end
  for i, p in ipairs(_G.minimal_bookmarks) do
    if p == path then table.remove(_G.minimal_bookmarks, i); save_bookmarks(); vim.notify("Bookmark removed", vim.log.levels.INFO); return end
  end
  table.insert(_G.minimal_bookmarks, 1, path)
  if #_G.minimal_bookmarks > 50 then table.remove(_G.minimal_bookmarks) end
  save_bookmarks()
  vim.notify("Bookmarked", vim.log.levels.INFO)
end
_G.open_bookmarks_picker = function()
  if #_G.minimal_bookmarks == 0 then vim.notify("No bookmarks", vim.log.levels.INFO); return end
  vim.ui.select(_G.minimal_bookmarks, { prompt = "Bookmarks" }, function(choice)
    if choice then vim.cmd("edit " .. vim.fn.fnameescape(choice)) end
  end)
end

-- Export lazy globals
local function make_lazy_table(mod_name, key)
  _G[key] = setmetatable({}, {
    __index = function(_, k)
      local mod = require(mod_name)
      return mod[k]
    end,
  })
end
make_lazy_table("minimal_themes", "FontEngine")
make_lazy_table("minimal_homescreen", "Homescreen")

local function lazy_global(mod_name, gname, mod_key)
  if type(rawget(_G, gname)) == "function" then return end
  local wrapper
  wrapper = function(...)
    local mod = require(mod_name)
    local real = (mod_key and type(mod) == "table" and mod[mod_key]) or rawget(_G, gname)
    if type(real) == "function" and real ~= wrapper then
      return real(...)
    end
  end
  _G[gname] = wrapper
end

lazy_global("minimal_themes", "open_theme_picker")
lazy_global("minimal_panels", "open_font_picker", "open_font_family_picker")
lazy_global("minimal_homescreen", "open_homescreen")
lazy_global("minimal_homescreen", "homescreen_new_file")
lazy_global("minimal_ui", "minimal_confirm", "confirm")
lazy_global("minimal_panels", "open_problems_panel", "open_problems")
lazy_global("minimal_panels", "open_git_panel", "open_git_panel")
lazy_global("minimal_panels", "open_todo_panel", "open_todo_panel")
lazy_global("minimal_panels", "open_project_search", "open_project_search")
lazy_global("minimal_settings", "open_settings_menu", "open")
lazy_global("minimal_settings", "reset_all_settings", "reset_all")
for _, name in ipairs({ "open_quick_fix_spell", "goto_line", "run_project_grep", "run_quick_fix", "run_find_files", "run_live_grep", "run_grep_string", "run_diagnostics", "run_references", "run_definitions", "run_implementations", "run_type_definitions", "run_workspace_symbols", "run_document_symbols" }) do
  lazy_global("minimal_pickers", name)
end
for _, name in ipairs({ "new_terminal", "toggle_terminal", "kill_terminal", "rename_terminal", "focus_terminal" }) do
  lazy_global("minimal_terminal", name)
end
for _, name in ipairs({ "ensure_ui_chrome", "style_minimal_float_win", "refresh_floating_window_border", "set_picker_cursor", "restore_picker_cursor", "register_active_menu", "clear_active_menu" }) do
  lazy_global("minimal_chrome", name)
end
for _, name in ipairs({ "on_lsp_attach", "setup_diagnostic_highlights", "bootstrap_once" }) do
  lazy_global("minimal_lsp", name)
end
for _, name in ipairs({ "copy_line_up", "copy_line_down", "autosave_all_modified", "mc_force_reset" }) do
  lazy_global("minimal_keys", name)
end
lazy_global("minimal_markdown", "toggle_markdown_preview")
lazy_global("minimal_markdown", "open_markdown_outline")

return {}