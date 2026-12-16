-- =============================================================================
-- MINIMAL PREFS MODULE - Editor Preferences, Hot-Reload, Defaults
-- =============================================================================
local M = {}

local prefs_file = vim.fn.stdpath("state") .. "/editor_prefs.json"

M.open_settings_json = function()
  vim.cmd("edit " .. vim.fn.fnameescape(prefs_file))
end
_G.open_settings_json = M.open_settings_json

M.defaults = {
  -- Editor
  tabSize = 2,
  insertSpaces = true,
  detectIndentation = true,
  wrap = true,
  lineNumbers = "on",
  relativenumber = false,
  cursorStyle = "line",
  cursorLineHighlight = true,
  modalVimMode = false,
  homescreenPet = true,
  scrollOff = 2,
  mouseSupport = true,
  indent_guides = true,
  rainbowIndentBlocks = true,
  rainbowBrackets = true,
  spell_in_code = false,
  spell_in_prose = true,
  showWhitespace = false,
  foldEnabled = false,
  foldMethod = "indent",
  foldColumn = "0",
  confirmUnsavedOnQuit = true,
  autoIndent = true,
  smartIndent = true,
  smoothScroll = true,
  -- Formatting & Editing
  formatOnSave = true,
  autoImportsOnSave = true,
  trimTrailingWhitespaceOnSave = false,
  insertFinalNewline = true,
  formatUseEditorIndent = true,
  autoClosingBrackets = true,
  surroundSelection = true,
  -- Intelligence
  autoComplete = true,
  inline_diagnostics = true,
  inlineDiagnosticStyle = "virtual_lines",
  diagnosticLevel = "warn",
  diagnosticsInInsert = true,
  signColumn = "yes:2",
  inlayHints = false,
  codeLens = true,
  semanticTokens = true,
  completionAcceptKey = "tab",
  -- Files
  autoSave = "afterDelay",
  autoSaveDelayMs = 1500,
  autoReload = true,
  restoreSession = true,
  largeFileLimitMB = 1.5,
  -- Explorer & Tabs
  explorerShowOnStartup = true,
  explorerShowHidden = true,
  showStatusBar = true,
  explorerOpenOnSingleClick = false,
  explorerGroupEmpty = false,
  compactIcons = true,
  showTopTabBar = true,
  showFileIcons = true,
  showFolderIcons = true,
  gitBlameInline = false,
  closeEmptyTabs = true,
  reuseWindow = true,
  -- Terminal
  showTerminalBar = true,
  terminalCursorBlink = true,
  -- Appearance
  dimMenuBackdrop = false,
  neovideOpacity = 0.78,
  cursorSmoothness = "flowing",
  cursorTrail = true,
  fontLigatures = true,
  tabBarStyle = "full",
  statusBarItems = "all",
  cursorVfxMode = "",
  iconTheme = "signature",
  reducedMotion = false,
  animationsEnabled = true,
  panelAnimations = "flowing",
  panelTrailVfx = true,
  reloadAnimation = true,
  oledBlack = false,
  disableAltShortcuts = false,
  -- Productivity
  focusMode = false,
  focusTask = "",
  focusPomodoroMinutes = 25,
  focusBreakMinutes = 5,
  focusLongBreakMinutes = 15,
  focusLongBreakEvery = 4,
  focusTimerPhase = "idle",
  focusTimerRunning = false,
  focusTimerEndsAt = 0,
  focusTimerRemaining = 0,
  focusTimerTotal = 0,
  focusCompleted = 0,
  focusCodedSec = 0,
  stopwatchRunning = false,
  stopwatchAccumulated = 0,
  zenDim = false,
  -- Editing QoL
  formatOnType = false,
  formatOnPaste = false,
}

_G.minimal_default_prefs = M.defaults

M.prefs = vim.deepcopy(M.defaults)
_G.minimal_prefs = M.prefs

-- Load persisted prefs
local function load()
  local pf = io.open(prefs_file, "r")
  if pf then
    local raw = pf:read("*a")
    pf:close()
    local ok_d, decoded = pcall(vim.fn.json_decode, raw)
    if ok_d and type(decoded) == "table" then
      for k, v in pairs(decoded) do
        local def_v = M.defaults[k]
        if def_v ~= nil and type(v) == type(def_v) then
          M.prefs[k] = v
        end
      end
      if decoded.lineNumbers == nil and type(decoded.relativenumber) == "boolean" then
        M.prefs.lineNumbers = decoded.relativenumber and "relative" or "on"
      end
      M.prefs.relativenumber = (M.prefs.lineNumbers == "relative")
    end
  end
end
load()

-- Expose prefs globally for backward compatibility
_G.minimal_prefs = M.prefs

local _hot_last_mtime = 0
local function _stat_prefs_mtime()
  local fs = vim.uv or vim.loop
  local st = fs and fs.fs_stat and fs.fs_stat(prefs_file)
  if st and st.mtime then
    return (st.mtime.sec or 0) * 1e9 + (st.mtime.nsec or 0)
  end
  return 0
end

M.save = function()
  pcall(vim.fn.mkdir, vim.fn.fnamemodify(prefs_file, ":p:h"), "p")
  local f = io.open(prefs_file, "w")
  if f then
    f:write(vim.fn.json_encode(M.prefs))
    f:close()
    _hot_last_mtime = _stat_prefs_mtime()
  end
end

M.reset = function(key)
  if key then
    if M.defaults[key] ~= nil then
      M.prefs[key] = M.defaults[key]
      if key == "lineNumbers" then
        M.prefs.relativenumber = (M.prefs.lineNumbers == "relative")
      elseif key == "relativenumber" then
        M.prefs.lineNumbers = M.prefs.relativenumber and "relative" or "on"
      end
    end
  else
    M.prefs = vim.deepcopy(M.defaults)
  end
  _G.minimal_prefs = M.prefs
  M.save()
  local core = require("minimal_core")
  if core.apply_minimal_prefs then
    core.apply_minimal_prefs({ apply_indent_open = true })
  end
end

-- Hot-reload preferences on file change
M._prefs_watcher = nil
M.start_hot_reload = function()
  if M._prefs_watcher then return end
  local fs = vim.uv or vim.loop
  _hot_last_mtime = _stat_prefs_mtime()
  M._prefs_watcher = fs.new_fs_poll()
  M._prefs_watcher:start(prefs_file, 1000, function(err, prev, curr)
    if err then return end
    if curr and curr.mtime and (curr.mtime.sec or 0) > 0 then
      local mtime = curr.mtime.sec * 1e9 + (curr.mtime.nsec or 0)
      if mtime > _hot_last_mtime then
        _hot_last_mtime = mtime
        vim.schedule(function()
          local pf = io.open(prefs_file, "r")
          if pf then
            local raw = pf:read("*a")
            pf:close()
            local ok_d, decoded = pcall(vim.fn.json_decode, raw)
            if ok_d and type(decoded) == "table" then
              local changed = false
              for k, v in pairs(decoded) do
                local def_v = M.defaults[k]
                if def_v ~= nil and type(v) == type(def_v) and M.prefs[k] ~= v then
                  M.prefs[k] = v
                  changed = true
                end
              end
              if decoded.lineNumbers == nil and type(decoded.relativenumber) == "boolean" then
                M.prefs.lineNumbers = decoded.relativenumber and "relative" or "on"
              end
              M.prefs.relativenumber = (M.prefs.lineNumbers == "relative")
              if changed then
                local core = require("minimal_core")
                if core.apply_minimal_prefs then
                  _G.minimal_prefs = M.prefs
                  core.apply_minimal_prefs({ apply_indent_open = true })
                  vim.notify("Settings reloaded", vim.log.levels.INFO, { title = "Minimal" })
                end
              end
            end
          end
        end)
      end
    end
  end)
end

M.stop_hot_reload = function()
  if M._prefs_watcher then
    M._prefs_watcher:stop()
    M._prefs_watcher:close()
    M._prefs_watcher = nil
  end
end

-- Cursor glyph helpers
M.get_input_cursor_glyph = function()
  local p = M.prefs
  local style = p.cursorStyle or "line"
  if style == "block" then return "█" end
  if style == "underline" then return "▁" end
  return "▏"
end

M.get_default_guicursor = function()
  local p = M.prefs
  local style = p.cursorStyle or "line"
  local shape = "ver25"
  if style == "block" then shape = "block" elseif style == "underline" then shape = "hor25" end
  -- No blink in editor guicursor: Neovide smooth-blink already blinks the real
  -- cursor, and double blink read as two cursors in search bars.
  local term_blink = (p.terminalCursorBlink ~= false) and "blinkwait200-blinkon500-blinkoff400" or "blinkoff0"
  return string.format("n-v-c-sm:%s-blinkoff0,i-ci-ve:%s-blinkoff0,r-cr-o:hor20,t:%s-%s", shape, shape, shape, term_blink)
end

-- Start hot-reload automatically
M.start_hot_reload()

return M