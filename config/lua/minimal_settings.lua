-- =============================================================================
-- MINIMAL CODE EDITOR - SETTINGS MENU
-- Big, airy, single-list Settings UI with clean category tabs & live search
-- =============================================================================
local M = {}
local prefs = require("minimal_prefs")
local chrome = require("minimal_chrome")
local themes = require("minimal_themes")
local panels = require("minimal_panels")
local pickers = require("minimal_pickers")
local ui_state = require("minimal_ui_state")
local core = require("minimal_core")
local icons = require("minimal_icons")
local core_utils = require("minimal_core_utils")

local _minimal_settings_applying = false

-- Coalesced apply: every Left/Right press used to save the prefs file and
-- run the full apply (all windows/buffers, font, tree reload) at once.
-- Holding a key queued dozens of heavy applies and the panel froze.
-- Now the value updates in memory at once, the file save writes at most
-- once per 300ms, and heavy applies run once after a 120ms pause.
-- Closing the panel flushes anything pending so no change is lost.
local _uv = vim.uv or vim.loop
local _apply_timer, _save_timer = nil, nil
local _pending_apply_opts, _pending_font, _pending_theme = nil, false, nil
local _pending_prefs = false
local _save_pending = false
local schedule_prefs_save, schedule_apply, flush_pending_apply, flush_pending_all

local function _restart_timer(timer, ms, fn)
  if not timer then timer = _uv.new_timer() end
  timer:stop()
  timer:start(ms, 0, vim.schedule_wrap(fn))
  return timer
end

local function _do_pending_apply()
  local o, do_font, th, do_prefs = _pending_apply_opts, _pending_font, _pending_theme, _pending_prefs
  _pending_apply_opts, _pending_font, _pending_theme, _pending_prefs = nil, false, nil, false
  if do_prefs and core.apply_minimal_prefs then
    pcall(core.apply_minimal_prefs, o or {})
  end
  if do_font and themes.FontEngine and themes.FontEngine.apply_config
    and themes.FontEngine.get_config then
    pcall(themes.FontEngine.apply_config, themes.FontEngine.get_config())
  end
  if th and themes.ThemeEngine then
    if themes.ThemeEngine.apply_theme then pcall(themes.ThemeEngine.apply_theme, th) end
    if themes.ThemeEngine.save_active_theme then pcall(themes.ThemeEngine.save_active_theme, th) end
  end
end

schedule_prefs_save = function()
  if not prefs.save then return end
  _save_pending = true
  _save_timer = _restart_timer(_save_timer, 300, function()
    _save_pending = false
    pcall(prefs.save)
  end)
end

schedule_apply = function(opts, is_prefs)
  if is_prefs then _pending_prefs = true end
  if opts then
    for k, v in pairs(opts) do
      if v and k ~= "font" and k ~= "theme" then
        _pending_apply_opts = _pending_apply_opts or {}
        _pending_apply_opts[k] = true
      end
    end
    if opts.font then _pending_font = true end
    if opts.theme then _pending_theme = opts.theme end
  end
  _apply_timer = _restart_timer(_apply_timer, 120, _do_pending_apply)
end

flush_pending_apply = function()
  if _apply_timer then _apply_timer:stop() end
  pcall(_do_pending_apply)
end

flush_pending_all = function()
  if _save_timer then _save_timer:stop() end
  if _save_pending then
    _save_pending = false
    pcall(prefs.save)
  end
  flush_pending_apply()
end
M.flush_pending = flush_pending_all

local CATEGORIES = {
  "Editor",
  "Formatting",
  "Intelligence",
  "Files",
  "Explorer",
  "Terminal",
  "Appearance",
  "Animations",
  "Productivity",
  "All",
}

local function restore_editor_focus(ed)
  vim.schedule(function()
    if _G.active_menu_close_fn ~= nil then
      return
    end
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
    local fallback = core_utils.find_editor_win and core_utils.find_editor_win()
    if fallback and vim.api.nvim_win_is_valid(fallback) then
      pcall(vim.api.nvim_set_current_win, fallback)
      local fb = vim.api.nvim_win_get_buf(fallback)
      if vim.bo[fb].buftype == "" and vim.bo[fb].filetype ~= "minimal_home" and not vim.b[fb].is_homescreen then
        pcall(vim.cmd, "startinsert")
      end
    end
  end)
end

local function pref_item(spec)
  local key = spec.pref_key
  local apply_opts = spec.apply_opts or {}
  local is_num = (spec.kind == "number")
  return {
    id = spec.id,
    category = spec.category,
    label = spec.label,
    desc = spec.desc,
    on_desc = spec.on_desc,
    off_desc = spec.off_desc,
    value_desc = spec.value_desc,
    kind = spec.kind,
    options = spec.options,
    min = spec.min,
    max = spec.max,
    step = spec.step,
    unit = spec.unit,
    visible = spec.visible,
    get = spec.get or function()
      local p = prefs.prefs or prefs.defaults or {}
      return p[key]
    end,
    set = spec.set or function(val)
      if is_num and spec.round then
        val = spec.round(val)
      end
      if prefs.prefs == nil then prefs.prefs = vim.deepcopy(prefs.defaults or {}) end
      prefs.prefs[key] = val
      if key == "lineNumbers" then
        prefs.prefs.relativenumber = (val == "relative")
      elseif key == "relativenumber" then
        prefs.prefs.lineNumbers = val and "relative" or "on"
      end
      _save_pending = false
      if _save_timer then pcall(_save_timer.stop, _save_timer) end
      if prefs.save then pcall(prefs.save) end
      schedule_apply(apply_opts, true)
      local msg_val = val
      if type(val) == "boolean" then msg_val = val and "ON" or "OFF" end
      vim.notify(string.format("%s: %s", spec.label or key, tostring(msg_val)), vim.log.levels.INFO)
    end,
    is_modified = spec.is_modified or function()
      local defs = prefs.defaults or {}
      local cur = (prefs.prefs or defs)[key]
      local def_v = defs[key]
      if def_v == nil or cur == nil then return false end
      if is_num then
        return math.abs((tonumber(cur) or 0) - (tonumber(def_v) or 0)) > 0.001
      end
      return cur ~= def_v
    end,
    reset = spec.reset or function()
      prefs.reset(key)
    end,
  }
end

local function font_cfg()
  if themes.FontEngine and themes.FontEngine.get_config then
    return themes.FontEngine.get_config()
  end
  return {
    target = 1,
    editor = { family = "CaskaydiaCove Nerd Font", size = "11.5", weight = "regular", bold = false, line_space = 0 },
    sidebar = { scale = 2, width = 24, icon_padding = " ", indent_width = 2, chevron_style = 1, git_badge = 1 },
    terminal = { height = 24, shell = "auto", line_space = 0 },
  }
end

local function save_font_cfg(cfg)
  if not themes.FontEngine then return end
  -- Only the file write is synchronous now. The heavy apply (font
  -- re-shape, tree reload, terminal resize) is coalesced so Esc stays
  -- alive and held keys do not queue dozens of applies.
  _minimal_settings_applying = true
  pcall(function()
    if themes.FontEngine.save_config then themes.FontEngine.save_config(cfg) end
  end)
  _minimal_settings_applying = false
  schedule_apply({ font = true })
end

local function build_schema()
  return {
    -- EDITOR
    pref_item({
      id = "editor.tabSize",
      category = "Editor",
      label = "Tab Size",
      desc = "Number of spaces inserted per indentation level.",
      kind = "number",
      min = 1,
      max = 8,
      step = 1,
      unit = "spaces",
      pref_key = "tabSize",
      apply_opts = { apply_indent_open = true },
      value_desc = function(v)
        local n = tonumber(v) or 2
        return string.format("Each indentation level uses %d %s (unless overridden by Detect Indentation).", n, n == 1 and "space" or "spaces")
      end,
    }),
    pref_item({
      id = "editor.insertSpaces",
      category = "Editor",
      label = "Insert Spaces",
      desc = "Use spaces instead of tab characters when indenting.",
      kind = "bool",
      pref_key = "insertSpaces",
      apply_opts = { apply_indent_open = true },
      on_desc = "Pressing Tab inserts spaces (soft tabs).",
      off_desc = "Pressing Tab inserts literal tab (\\t) characters.",
    }),
    pref_item({
      id = "editor.detectIndentation",
      category = "Editor",
      label = "Detect Indentation",
      desc = "Automatically match existing file indentation on open.",
      kind = "bool",
      pref_key = "detectIndentation",
      apply_opts = { apply_indent_open = true },
      on_desc = "Opening a file overrides Tab Size & Insert Spaces to match that file's existing style.",
      off_desc = "Always enforces your configured Tab Size and Insert Spaces on every file.",
    }),
    pref_item({
      id = "editor.wordWrap",
      category = "Editor",
      label = "Word Wrap",
      desc = "Wrap long lines cleanly inside the editor viewport.",
      kind = "bool",
      pref_key = "wrap",
      on_desc = "Long lines wrap visually at the window edge without horizontal scrolling.",
      off_desc = "Long lines stay on a single line and scroll horizontally.",
    }),
    pref_item({
      id = "editor.lineNumbers",
      category = "Editor",
      label = "Line Numbers",
      desc = "Display sequential, relative distance, or hidden line numbers.",
      kind = "enum",
      options = {
        { value = "on", label = "Absolute", desc = "Shows standard 1, 2, 3... line numbers in the left gutter." },
        { value = "relative", label = "Relative", desc = "Shows distance from the cursor line for fast jumps." },
        { value = "off", label = "Off", desc = "Hides all line numbers for a distraction-free view." },
      },
      pref_key = "lineNumbers",
    }),
    pref_item({
      id = "editor.cursorStyle",
      category = "Editor",
      label = "Cursor Style",
      desc = "Choose vertical bar or solid block cursor.",
      kind = "enum",
      options = {
        { value = "line", label = "Line", desc = "Thin vertical bar cursor." },
        { value = "block", label = "Block", desc = "Full-character solid block cursor." },
      },
      pref_key = "cursorStyle",
    }),
    pref_item({
      id = "editor.cursorLineHighlight",
      category = "Editor",
      label = "Highlight Current Line",
      desc = "Subtly highlight the active line under your cursor.",
      kind = "bool",
      pref_key = "cursorLineHighlight",
      on_desc = "Highlights the entire line containing the cursor.",
      off_desc = "Leaves the active line background unhighlighted.",
    }),
    pref_item({
      id = "editor.modalVimMode",
      category = "Editor",
      label = "Modal Vim Mode",
      desc = "Use Smart Esc or Alt+; to enter real Neovim Normal mode. Default stays insert-only.",
      kind = "bool",
      pref_key = "modalVimMode",
      on_desc = "Smart Esc toggles Insert <-> Normal mode; Alt+; also toggles.",
      off_desc = "Disables Normal mode toggle; Esc clears popups/selections and keeps you in Insert mode.",
    }),
    pref_item({
      id = "editor.scrollOff",
      category = "Editor",
      label = "Scroll Padding Lines",
      desc = "Minimum visible context lines kept above and below the cursor.",
      kind = "number",
      min = 0,
      max = 15,
      step = 1,
      unit = "lines",
      pref_key = "scrollOff",
      value_desc = function(v)
        local n = tonumber(v) or 0
        if n <= 0 then
          return "Cursor can move all the way to the top/bottom edge before scrolling."
        end
        return string.format("Keeps at least %d %s visible above and below the cursor.", n, n == 1 and "line" or "lines")
      end,
    }),
    pref_item({
      id = "editor.mouseSupport",
      category = "Editor",
      label = "Mouse Support",
      desc = "Enable clicking tabs, selecting text, and wheel scrolling.",
      kind = "bool",
      pref_key = "mouseSupport",
      on_desc = "Mouse clicks, drag selection, tab switching, and wheel scrolling are active.",
      off_desc = "Disables Neovim mouse handling (keyboard-only navigation).",
    }),
    pref_item({
      id = "editor.indentGuides",
      category = "Editor",
      label = "Indent Guides",
      desc = "Draw vertical guide lines for nested blocks.",
      kind = "enum",
      options = {
        { value = "off", label = "Off", desc = "Hides vertical indent guide lines." },
        { value = "mono", label = "Monochrome", desc = "Monochrome indent guides at each indentation level." },
        { value = "rainbow", label = "Rainbow", desc = "7-color tinted indent guides across nested levels." },
      },
      pref_key = "indentGuides",
      on_desc = "Renders vertical indent guide lines at each indentation level.",
      off_desc = "Hides vertical indent guide lines.",
    }),
    pref_item({
      id = "editor.activeScopeGlow",
      category = "Editor",
      label = "Active Scope Glow",
      desc = "Subtly tint the enclosing function or class header line above the cursor.",
      kind = "bool",
      pref_key = "activeScopeGlow",
      on_desc = "Softly tints the enclosing scope signature line in the active theme accent.",
      off_desc = "Leaves scope header lines untinted.",
    }),
    pref_item({
      id = "editor.autoIndent",
      category = "Editor",
      label = "Auto Indent",
      desc = "Indent new lines automatically.",
      kind = "bool",
      pref_key = "autoIndent",
      on_desc = "New lines automatically inherit the indentation of the previous line.",
      off_desc = "New lines start at column 0 unless Smart Indent applies.",
    }),
    pref_item({
      id = "editor.smoothScroll",
      category = "Editor",
      label = "Smooth Scroll",
      desc = "Animate scrolling instead of jumping.",
      kind = "bool",
      pref_key = "smoothScroll",
      on_desc = "Scrolls smoothly by screen lines when wrapping or jumping.",
      off_desc = "Scrolls in whole physical line steps.",
    }),
    pref_item({
      id = "editor.spellCheck",
      category = "Editor",
      label = "Spell Check",
      desc = "Check spelling in code comments and prose documents.",
      kind = "bool",
      pref_key = "spellCheck",
      on_desc = "Underlines spelling mistakes in code comments and prose.",
      off_desc = "Disables spell-checking.",
    }),
    pref_item({
      id = "editor.showWhitespace",
      category = "Editor",
      label = "Show Whitespace",
      desc = "Render spaces, tabs, and trailing spaces visibly.",
      kind = "bool",
      pref_key = "showWhitespace",
      on_desc = "Displays · for spaces and → for tabs inside editor windows.",
      off_desc = "Keeps spaces and tabs invisible.",
    }),
    pref_item({
      id = "editor.foldEnabled",
      category = "Editor",
      label = "Enable Folding",
      desc = "Allow collapsing code regions.",
      kind = "bool",
      pref_key = "foldEnabled",
      on_desc = "Enables code folding (collapse/expand blocks with arrows or \za/zc/zM/zR).",
      off_desc = "Disables code folding; all blocks stay expanded.",
    }),
    pref_item({
      id = "editor.foldMethod",
      category = "Editor",
      label = "Fold Method",
      desc = "How folds are detected.",
      kind = "enum",
      options = {
        { value = "indent", label = "Indent", desc = "Folds indented blocks (shows arrows in all languages)." },
        { value = "manual", label = "Manual", desc = "No automatic folds; create and toggle folds manually with zf / za." },
      },
      pref_key = "foldMethod",
    }),
    pref_item({
      id = "editor.foldColumn",
      category = "Editor",
      label = "Fold Column",
      desc = "Show fold indicators in gutter.",
      kind = "enum",
      options = {
        { value = "0", label = "Off", desc = "Hides the fold gutter column." },
        { value = "1", label = "On", desc = "Shows a padded fold gutter with ▼ / ▶ arrows." },
      },
      pref_key = "foldColumn",
    }),

    -- FORMATTING
    pref_item({
      id = "editor.formatOnSave",
      category = "Formatting",
      label = "Format On Save",
      desc = "Automatically format the document when saving.",
      kind = "bool",
      pref_key = "formatOnSave",
      on_desc = "Runs formatter (conform.nvim / LSP) automatically every time you save.",
      off_desc = "Saves files as-is without auto-formatting.",
    }),
    pref_item({
      id = "editor.formatUseEditorIndent",
      category = "Formatting",
      label = "Use Editor Indent in Formatters",
      desc = "Force formatters (Prettier, Stylua, shfmt) to use the current tab size/spaces even without a project config.",
      kind = "bool",
      pref_key = "formatUseEditorIndent",
      apply_opts = { apply_indent_open = true },
      on_desc = "Passes your current Tab Size & Insert Spaces to formatters lacking project configs.",
      off_desc = "Lets formatters use their own defaults unless a project config exists.",
    }),
    pref_item({
      id = "files.trimTrailingWhitespace",
      category = "Formatting",
      label = "Trim Trailing Whitespace",
      desc = "Remove trailing spaces from every line when saving.",
      kind = "bool",
      pref_key = "trimTrailingWhitespaceOnSave",
      on_desc = "Strips trailing spaces/tabs from line ends on save.",
      off_desc = "Preserves trailing whitespace when saving.",
    }),
    pref_item({
      id = "files.insertFinalNewline",
      category = "Formatting",
      label = "Insert Final Newline",
      desc = "Ensure saved files end with a trailing newline.",
      kind = "bool",
      pref_key = "insertFinalNewline",
      on_desc = "Ensures every saved file ends with a newline character.",
      off_desc = "Saves without forcing a trailing newline at EOF.",
    }),
    pref_item({
      id = "editor.autoClosingBrackets",
      category = "Formatting",
      label = "Auto Closing Pairs",
      desc = "Automatically insert closing brackets and quotes as you type.",
      kind = "bool",
      pref_key = "autoClosingBrackets",
      on_desc = "Typing (, [, {, \", ' automatically inserts the matching closing pair.",
      off_desc = "Inserts only the single character you type without auto-closing.",
    }),
    -- INTELLIGENCE
    pref_item({
      id = "editor.autoComplete",
      category = "Intelligence",
      label = "Auto Completion",
      desc = "Show LSP, snippet, and path completions while typing.",
      kind = "bool",
      pref_key = "autoComplete",
      on_desc = "Pops up completion suggestions automatically as you type.",
      off_desc = "Hides automatic completion popups (you can still trigger manually).",
    }),
    pref_item({
      id = "diagnostics.inlineText",
      category = "Intelligence",
      label = "Inline Diagnostics",
      desc = "Show error and warning messages directly inside the editor.",
      kind = "bool",
      pref_key = "inline_diagnostics",
      on_desc = "Displays diagnostic messages in the editor using your selected style.",
      off_desc = "Hides inline/virtual diagnostic messages (signs/underlines still follow Diagnostic Severity).",
    }),
    pref_item({
      id = "diagnostics.inlineStyle",
      category = "Intelligence",
      label = "Inline Diagnostic Style",
      desc = "Choose how inline errors and warnings are displayed.",
      kind = "enum",
      options = {
        { value = "inline", label = "Inline (End of Line)", desc = "Shows complete message at end of affected lines." },
        { value = "current_line", label = "Arrows (Current Line)", desc = "Shows diagnostics below cursor line only." },
        { value = "virtual_lines", label = "Arrows & Multiline", desc = "Points arrows to error column, displays full wrapped message below the line." },
        { value = "off", label = "Off", desc = "Hides inline diagnostics." },
      },
      pref_key = "inlineDiagnosticStyle",
    }),
    pref_item({
      id = "diagnostics.level",
      category = "Intelligence",
      label = "Diagnostic Severity",
      desc = "Minimum severity shown for inline hints, signs, and underlines.",
      kind = "enum",
      options = {
        { value = "all", label = "All", desc = "Shows Errors, Warnings, Info, and Hints." },
        { value = "error", label = "Errors Only", desc = "Shows only Errors; hides Warnings, Info, and Hints." },
      },
      pref_key = "diagnosticLevel",
    }),
    pref_item({
      id = "diagnostics.updateInInsert",
      category = "Intelligence",
      label = "Live Diagnostics While Typing",
      desc = "Refresh diagnostics continuously during insert mode.",
      kind = "bool",
      pref_key = "diagnosticsInInsert",
      on_desc = "Updates diagnostic underlines and messages live while typing.",
      off_desc = "Updates diagnostics after leaving insert mode or pausing/saving.",
    }),
    pref_item({
      id = "editor.signColumn",
      category = "Intelligence",
      label = "Gutter Sign Column",
      desc = "Width of the left gutter for diagnostics and Git indicators.",
      kind = "enum",
      options = {
        { value = "yes:1", label = "1 Column", desc = "Always reserves 1 gutter column so code never shifts." },
        { value = "auto", label = "Auto", desc = "Shows sign column only when signs exist; hides it otherwise." },
        { value = "no", label = "Hidden", desc = "Hides the sign column completely." },
      },
      pref_key = "signColumn",
    }),
    pref_item({
      id = "intelligence.inlayHints",
      category = "Intelligence",
      label = "Inlay Hints",
      desc = "Show inline type/parameter hints from LSP.",
      kind = "bool",
      pref_key = "inlayHints",
      on_desc = "Displays inline LSP parameter names and inferred types directly in code.",
      off_desc = "Hides inline LSP type/parameter hints.",
    }),
    pref_item({
      id = "intelligence.codeLens",
      category = "Intelligence",
      label = "Code Lens",
      desc = "Show actionable inline references/run tests.",
      kind = "bool",
      pref_key = "codeLens",
      on_desc = "Shows actionable LSP CodeLens annotations (references, run test, etc.).",
      off_desc = "Hides LSP CodeLens annotations.",
    }),
    pref_item({
      id = "intelligence.semanticTokens",
      category = "Intelligence",
      label = "Semantic Tokens",
      desc = "Use LSP semantic highlighting.",
      kind = "bool",
      pref_key = "semanticTokens",
      on_desc = "Enhances syntax colors using LSP semantic token classification.",
      off_desc = "Uses Tree-sitter/syntax highlighting without LSP semantic overrides.",
    }),
    pref_item({
      id = "intelligence.completionAcceptKey",
      category = "Intelligence",
      label = "Completion Accept Key",
      desc = "How to accept a completion.",
      kind = "enum",
      options = {
        { value = "tab", label = "Tab", desc = "Press Tab to accept the highlighted completion." },
        { value = "enter", label = "Enter", desc = "Press Enter to accept the highlighted completion." },
      },
      pref_key = "completionAcceptKey",
    }),

    -- FILES
    pref_item({
      id = "files.autoSave",
      category = "Files",
      label = "Auto Save",
      desc = "Save named files automatically after delay, focus change, or off.",
      kind = "enum",
      options = {
        { value = "afterDelay", label = "After Delay", desc = "Automatically saves modified named files after the configured delay." },
        { value = "off", label = "Off", desc = "Never auto-saves; you must save manually with Ctrl+S." },
      },
      pref_key = "autoSave",
    }),
    pref_item({
      id = "files.autoSaveDelayMs",
      category = "Files",
      label = "Auto Save Delay",
      desc = "Delay after typing stops before auto-saving.",
      kind = "number",
      min = 500,
      max = 10000,
      step = 250,
      unit = "ms",
      pref_key = "autoSaveDelayMs",
      value_desc = function(v)
        return string.format("Waits %d ms after typing stops before auto-saving.", tonumber(v) or 1000)
      end,
    }),
    pref_item({
      id = "files.autoReload",
      category = "Files",
      label = "Auto Reload Files",
      desc = "Reload clean buffers when modified externally on disk.",
      kind = "bool",
      pref_key = "autoReload",
      on_desc = "Reloads clean buffers automatically when modified outside Minimal.",
      off_desc = "Keeps current buffer contents until you manually reload.",
    }),
    pref_item({
      id = "workbench.restoreSession",
      category = "Files",
      label = "Restore Previous Session",
      desc = "Reopen previously active workspace files on startup.",
      kind = "bool",
      pref_key = "restoreSession",
      on_desc = "Reopens your previous workspace's open files when launching Minimal.",
      off_desc = "Starts fresh on the Homescreen instead of restoring prior buffers.",
    }),
    pref_item({
      id = "files.largeFileLimitMB",
      category = "Files",
      label = "Large File Threshold",
      desc = "Skip heavy syntax and LSP features above this file size.",
      kind = "number",
      min = 0.5,
      max = 20,
      step = 0.5,
      unit = "MB",
      round = function(v) return math.floor(v * 10 + 0.5) / 10 end,
      pref_key = "largeFileLimitMB",
      value_desc = function(v)
        return string.format("Files larger than %.1f MB open in fast mode (syntax, LSP, folding, undofile disabled).", tonumber(v) or 1.5)
      end,
    }),

    -- EXPLORER
    pref_item({
      id = "explorer.showOnStartup",
      category = "Explorer",
      label = "Open Explorer On Launch",
      desc = "Automatically open the file tree sidebar at startup.",
      kind = "bool",
      pref_key = "explorerShowOnStartup",
      on_desc = "Opens the file explorer sidebar automatically on startup.",
      off_desc = "Starts with the sidebar closed (toggle anytime with Ctrl+B).",
    }),
    pref_item({
      id = "explorer.showHiddenFiles",
      category = "Explorer",
      label = "Show Hidden Files",
      desc = "Display dotfiles such as .env and .gitignore in the sidebar.",
      kind = "bool",
      pref_key = "explorerShowHidden",
      apply_opts = { apply_explorer = true },
      on_desc = "Shows dotfiles (.env, .gitignore, etc.) in the sidebar explorer.",
      off_desc = "Hides dotfiles in the sidebar explorer (toggle anytime with H).",
    }),
    pref_item({
      id = "explorer.openOnSingleClick",
      category = "Explorer",
      label = "Open Files on Single Click",
      desc = "Open clicked files immediately instead of only focusing the sidebar.",
      kind = "bool",
      pref_key = "explorerOpenOnSingleClick",
      on_desc = "Single-clicking a file in the sidebar opens it immediately.",
      off_desc = "Single-click selects a file in the sidebar; double-click or Enter opens it.",
    }),
    pref_item({
      id = "workbench.showStatusBar",
      category = "Explorer",
      label = "Show Status Bar",
      desc = "Display bottom status bar: mode, file name, and stopwatch icon.",
      kind = "bool",
      pref_key = "showStatusBar",
      on_desc = "Displays the bottom status bar (mode, file name, stopwatch time). The bar also shows while the stopwatch runs or Focus Mode is on.",
      off_desc = "Hides the bottom status bar for maximum vertical space. The bar shows again while the stopwatch runs or Focus Mode is on.",
    }),
    pref_item({
      id = "explorer.compactIcons",
      category = "Explorer",
      label = "Compact Icons",
      desc = "Use compact Nerd Font Mono icons instead of oversized proportional glyphs.",
      kind = "bool",
      pref_key = "compactIcons",
      apply_opts = { apply_font = true, apply_explorer = true },
      on_desc = "Forces Nerd Font Mono icon sizing so icons align cleanly without clipping.",
      off_desc = "Uses proportional Nerd Font icon glyphs.",
    }),
    pref_item({
      id = "workbench.showTopTabBar",
      category = "Explorer",
      label = "Show Open File Tabs",
      desc = "Display open file tabs along the top of the editor.",
      kind = "bool",
      pref_key = "showTopTabBar",
      on_desc = "Shows the open file tabs bar across the top of the editor.",
      off_desc = "Hides the top file tab bar.",
    }),
    pref_item({
      id = "workbench.showTerminalBar",
      category = "Explorer",
      label = "Show Terminal Bar",
      desc = "Allow opening the integrated terminal drawer (Ctrl+` / Ctrl+J).",
      kind = "bool",
      pref_key = "showTerminalBar",
      apply_opts = { apply_font = true },
      on_desc = "Allows opening the bottom integrated terminal drawer via Ctrl+`.",
      off_desc = "Disables the integrated terminal drawer.",
    }),
    pref_item({
      id = "explorer.showFileIcons",
      category = "Explorer",
      label = "Show File Icons",
      desc = "Display file type icons in explorer and tabs.",
      kind = "bool",
      pref_key = "showFileIcons",
      apply_opts = { apply_explorer = true },
      on_desc = "Shows file-type icons next to files in the sidebar and top tabs.",
      off_desc = "Hides file icons in the sidebar and top tabs.",
    }),
    pref_item({
      id = "explorer.showFolderIcons",
      category = "Explorer",
      label = "Show Folder Icons",
      desc = "Display folder icons in explorer.",
      kind = "bool",
      pref_key = "showFolderIcons",
      apply_opts = { apply_explorer = true },
      on_desc = "Shows folder icons next to directories in the sidebar.",
      off_desc = "Hides folder icons (only folder names and chevrons are shown).",
    }),
    pref_item({
      id = "explorer.groupEmptyFolders",
      category = "Explorer",
      label = "Compact Empty Folders",
      desc = "Join a chain of single folders into one line. Example: src > lib > ui",
      kind = "bool",
      pref_key = "explorerGroupEmpty",
      apply_opts = { apply_explorer = true },
      on_desc = "Shows folder chains as one compact line (src > lib > ui).",
      off_desc = "Shows each folder on its own line.",
    }),
    {
      id = "explorer.sidebarArrows",
      category = "Explorer",
      label = "Sidebar Arrows (Chevrons)",
      desc = "Style of the open/close arrows on folders in the sidebar.",
      kind = "enum",
      options = function()
        local out = {}
        local list = (themes.FontEngine and themes.FontEngine.chevron_styles) or {}
        for i, c in ipairs(list) do table.insert(out, { value = tostring(i), label = c.name or c.id, desc = c.name or "" }) end
        return out
      end,
      get = function() return tostring(tonumber(font_cfg().sidebar.chevron_style) or 1) end,
      set = function(val) local c = font_cfg(); c.sidebar.chevron_style = tonumber(val) or 1; save_font_cfg(c) end,
      is_modified = function() return (tonumber(font_cfg().sidebar.chevron_style) or 1) ~= 1 end,
      reset = function() local c = font_cfg(); c.sidebar.chevron_style = 1; save_font_cfg(c) end,
    },
    {
      id = "explorer.sidebarIndentSpace",
      category = "Explorer",
      label = "Sidebar Indent Space",
      desc = "Spaces of indent for each level in the sidebar tree.",
      kind = "enum",
      options = function()
        local out = {}
        local list = (themes.FontEngine and themes.FontEngine.indent_widths) or {}
        for _, it in ipairs(list) do table.insert(out, { value = tostring(it.val), label = it.name, desc = it.name }) end
        return out
      end,
      get = function() return tostring(tonumber(font_cfg().sidebar.indent_width) or 2) end,
      set = function(val) local c = font_cfg(); c.sidebar.indent_width = tonumber(val) or 2; save_font_cfg(c) end,
      is_modified = function() return (tonumber(font_cfg().sidebar.indent_width) or 2) ~= 2 end,
      reset = function() local c = font_cfg(); c.sidebar.indent_width = 2; save_font_cfg(c) end,
    },
    {
      id = "explorer.sidebarIconPadding",
      category = "Explorer",
      label = "Sidebar Icon Padding",
      desc = "Spaces between arrow and icon in the sidebar.",
      kind = "enum",
      options = function()
        local out = {}
        local list = (themes.FontEngine and themes.FontEngine.icon_paddings) or {}
        for _, it in ipairs(list) do table.insert(out, { value = it.val, label = it.name, desc = it.name }) end
        return out
      end,
      get = function() return font_cfg().sidebar.icon_padding or " " end,
      set = function(val) local c = font_cfg(); c.sidebar.icon_padding = tostring(val or " "); save_font_cfg(c) end,
      is_modified = function() return (font_cfg().sidebar.icon_padding or " ") ~= " " end,
      reset = function() local c = font_cfg(); c.sidebar.icon_padding = " "; save_font_cfg(c) end,
    },
    {
      id = "explorer.sidebarWidth",
      category = "Explorer",
      label = "Sidebar Width",
      desc = "Columns wide for the file sidebar.",
      kind = "enum",
      options = function()
        local out = {}
        local list = (themes.FontEngine and themes.FontEngine.sidebar_widths) or {}
        for _, it in ipairs(list) do table.insert(out, { value = tostring(it.val), label = it.name, desc = it.name }) end
        return out
      end,
      get = function() return tostring(tonumber(font_cfg().sidebar.width) or 24) end,
      set = function(val) local c = font_cfg(); c.sidebar.width = tonumber(val) or 24; save_font_cfg(c) end,
      is_modified = function() return (tonumber(font_cfg().sidebar.width) or 24) ~= 24 end,
      reset = function() local c = font_cfg(); c.sidebar.width = 24; save_font_cfg(c) end,
    },
    {
      id = "explorer.sidebarGitBadges",
      category = "Explorer",
      label = "Sidebar Git Badges",
      desc = "Style of git change marks in the sidebar.",
      kind = "enum",
      options = function()
        local out = {}
        local list = (themes.FontEngine and themes.FontEngine.git_badge_styles) or {}
        for i, c in ipairs(list) do table.insert(out, { value = tostring(i), label = c.name or c.id, desc = c.name or "" }) end
        return out
      end,
      get = function() return tostring(tonumber(font_cfg().sidebar.git_badge) or 1) end,
      set = function(val) local c = font_cfg(); c.sidebar.git_badge = tonumber(val) or 1; save_font_cfg(c) end,
      is_modified = function() return (tonumber(font_cfg().sidebar.git_badge) or 1) ~= 1 end,
      reset = function() local c = font_cfg(); c.sidebar.git_badge = 1; save_font_cfg(c) end,
    },
    pref_item({
      id = "explorer.closeEmptyTabs",
      category = "Explorer",
      label = "Close Empty Tabs",
      desc = "Close tab when its buffer is deleted.",
      kind = "bool",
      pref_key = "closeEmptyTabs",
      on_desc = "Automatically closes empty unnamed split windows left after closing a file.",
      off_desc = "Keeps empty unnamed windows open when their buffer is closed.",
    }),
    pref_item({
      id = "explorer.reuseWindow",
      category = "Explorer",
      label = "Reuse Window",
      desc = "Open files in existing empty window.",
      kind = "bool",
      pref_key = "reuseWindow",
      on_desc = "Reuses an existing empty unnamed editor window when opening a file.",
      off_desc = "Opens files into the target/new split without reusing empty windows.",
    }),

    -- TERMINAL
    {
      id = "terminal.height",
      category = "Terminal",
      label = "Terminal Drawer Height",
      desc = "Default row height when opening the integrated terminal.",
      kind = "number",
      min = 8,
      max = 40,
      step = 2,
      unit = "rows",
      value_desc = function(v)
        return string.format("Integrated terminal drawer opens at %d rows tall.", tonumber(v) or 24)
      end,
      get = function() return tonumber(font_cfg().terminal.height) or 24 end,
      set = function(val)
        local c = font_cfg()
        c.terminal.height = val
        save_font_cfg(c)
      end,
      is_modified = function() return (tonumber(font_cfg().terminal.height) or 24) ~= 24 end,
      reset = function()
        local c = font_cfg()
        c.terminal.height = 24
        save_font_cfg(c)
      end,
    },
    {
      id = "terminal.shell",
      category = "Terminal",
      label = "Default Shell",
      desc = "Shell executable used for new integrated terminal tabs.",
      kind = "enum",
      options = function()
        local out = {}
        local shells = (themes.FontEngine and themes.FontEngine.terminal_shells) or { { id = "auto", name = "Auto-Detect" } }
        for _, sh in ipairs(shells) do
          local d = (sh.id == "auto")
            and "Automatically picks your system default shell ($SHELL) for new terminal tabs."
            or string.format("Launches '%s' (%s) in new integrated terminal tabs.", sh.id, sh.name or sh.id)
          table.insert(out, { value = sh.id, label = sh.id, desc = d })
        end
        return out
      end,
      get = function() return tostring(font_cfg().terminal.shell or "auto") end,
      set = function(val)
        local c = font_cfg()
        c.terminal.shell = tostring(val)
        save_font_cfg(c)
      end,
      is_modified = function() return tostring(font_cfg().terminal.shell or "auto") ~= "auto" end,
      reset = function()
        local c = font_cfg()
        c.terminal.shell = "auto"
        save_font_cfg(c)
      end,
    },
    pref_item({
      id = "terminal.cursorBlink",
      category = "Terminal",
      label = "Terminal Cursor Blink",
      desc = "Blink the cursor in terminal buffers.",
      kind = "bool",
      pref_key = "terminalCursorBlink",
      on_desc = "Terminal cursor blinks while active.",
      off_desc = "Terminal cursor remains solid without blinking.",
    }),
    {
      id = "terminal.lineSpacing",
      category = "Terminal",
      label = "Terminal Line Spacing",
      desc = "Vertical line padding inside Neovide terminal buffers.",
      kind = "number",
      min = -2,
      max = 8,
      step = 1,
      unit = "px",
      value_desc = function(v)
        return string.format("Adds %d px vertical spacing between terminal lines in Neovide.", tonumber(v) or 0)
      end,
      get = function() return tonumber(font_cfg().terminal.line_space) or 0 end,
      set = function(val)
        local c = font_cfg()
        c.terminal.line_space = val
        save_font_cfg(c)
      end,
      is_modified = function() return (tonumber(font_cfg().terminal.line_space) or 0) ~= 0 end,
      reset = function()
        local c = font_cfg()
        c.terminal.line_space = 0
        save_font_cfg(c)
      end,
    },

    -- APPEARANCE
    {
      id = "workbench.colorTheme",
      category = "Appearance",
      label = "Color Theme",
      desc = "Cycle themes with Left/Right or press Enter for Theme Picker.",
      kind = "theme",
      value_desc = function(_, lbl)
        return string.format("Active theme '%s'. Left/Right cycles themes; Enter opens Theme Picker.", tostring(lbl or "onedark"))
      end,
      options = function()
        local out = {}
        local list = (themes.ThemeEngine and themes.ThemeEngine.themes) or {}
        for _, t in ipairs(list) do
          table.insert(out, { value = t.id, label = t.name })
        end
        return out
      end,
      get = function()
        if themes.ThemeEngine and themes.ThemeEngine.get_active_theme then
          return themes.ThemeEngine.get_active_theme()
        end
        return vim.g.colors_name or "onedark"
      end,
      set = function(val)
        schedule_apply({ theme = val })
      end,
      open_picker = function()
        if themes.open_theme_picker then themes.open_theme_picker() end
      end,
      is_modified = function() return false end,
      reset = function()
        if themes.ThemeEngine then
          pcall(themes.ThemeEngine.apply_theme, "onedark")
          pcall(themes.ThemeEngine.save_active_theme, "onedark")
        end
      end,
    },
    {
      id = "editor.fontFamily",
      category = "Appearance",
      label = "Font Family",
      desc = "Press Enter to choose from installed system fonts in Neovide.",
      kind = "font",
      value_desc = function(v)
        return string.format("Using '%s'. Press Enter to browse and live-preview installed fonts.", tostring(v or "CaskaydiaCove Nerd Font"))
      end,
      get = function() return tostring(font_cfg().editor.family or "CaskaydiaCove Nerd Font") end,
      set = function(_) end,
      open_picker = function()
        if panels.open_font_family_picker then panels.open_font_family_picker() end
      end,
      is_modified = function()
        return tostring(font_cfg().editor.family or "") ~= "CaskaydiaCove Nerd Font"
      end,
      reset = function()
        local c = font_cfg()
        c.editor.family = "CaskaydiaCove Nerd Font"
        save_font_cfg(c)
      end,
    },
    {
      id = "editor.fontSize",
      category = "Appearance",
      label = "Font Size",
      desc = "Global Neovide font size across editor, tabs, and sidebar (clamped to 8–30 pt).",
      kind = "number",
      min = 8,
      max = 30,
      step = 0.5,
      unit = "pt",
      value_desc = function(v)
        return string.format("Renders editor, tabs, and sidebar at %s pt in Neovide.", tostring(v or "11.5"))
      end,
      get = function() return tonumber(font_cfg().editor.size or "11.5") end,
      set = function(val)
        local c = font_cfg()
        local n = tonumber(val) or 11.5
        n = math.max(8, math.min(30, n))
        c.editor.size = string.format(n % 1 == 0 and "%.0f" or "%.1f", n)
        c.size = c.editor.size
        save_font_cfg(c)
      end,
      is_modified = function()
        return math.abs((tonumber(font_cfg().editor.size) or 11.5) - 11.5) > 0.001
      end,
      reset = function()
        local c = font_cfg()
        c.editor.size = "11.5"
        c.size = "11.5"
        save_font_cfg(c)
      end,
    },
    {
      id = "editor.fontWeight",
      category = "Appearance",
      label = "Font Weight",
      desc = "Typography weight in Neovide GUI windows.",
      kind = "enum",
      options = function()
        local out = {}
        local wts = (themes.FontEngine and themes.FontEngine.font_weights) or { { id = "regular", name = "Regular" } }
        for _, w in ipairs(wts) do
          local lbl = w.name:gsub(" %(.*", "")
          table.insert(out, {
            value = w.id,
            label = lbl,
            desc = string.format("Renders editor text with '%s' font weight in Neovide.", lbl),
          })
        end
        return out
      end,
      get = function() return tostring(font_cfg().editor.weight or "regular") end,
      set = function(val)
        local c = font_cfg()
        c.editor.weight = tostring(val)
        c.editor.bold = (val == "bold")
        save_font_cfg(c)
      end,
      is_modified = function() return tostring(font_cfg().editor.weight or "regular") ~= "regular" end,
      reset = function()
        local c = font_cfg()
        c.editor.weight = "regular"
        c.editor.bold = false
        save_font_cfg(c)
      end,
    },
    {
      id = "editor.lineSpacing",
      category = "Appearance",
      label = "Editor Line Spacing",
      desc = "Extra vertical pixel spacing between code lines in Neovide.",
      kind = "number",
      min = -2,
      max = 12,
      step = 1,
      unit = "px",
      value_desc = function(v)
        return string.format("Adds %d px vertical spacing between editor lines in Neovide.", tonumber(v) or 0)
      end,
      get = function() return tonumber(font_cfg().editor.line_space) or 0 end,
      set = function(val)
        local c = font_cfg()
        c.editor.line_space = val
        save_font_cfg(c)
      end,
      is_modified = function() return (tonumber(font_cfg().editor.line_space) or 0) ~= 0 end,
      reset = function()
        local c = font_cfg()
        c.editor.line_space = 0
        save_font_cfg(c)
      end,
    },
    pref_item({
      id = "workbench.iconTheme",
      category = "Appearance",
      label = "Icon Theme",
      desc = "Choose the file icon theme used in the sidebar and tabs.",
      kind = "enum",
      options = {
        { value = "signature", label = "Signature", desc = "Balanced curated colors with clean contrast." },
        { value = "vivid", label = "Vivid", desc = "High-saturation vibrant file and folder icon palette." },
      },
      get = function()
        local p = prefs.prefs or prefs.defaults or {}
        return p.iconTheme or "signature"
      end,
      set = function(val)
        if prefs.prefs == nil then prefs.prefs = vim.deepcopy(prefs.defaults or {}) end
        prefs.prefs.iconTheme = val
        prefs.save()
        if themes.FontEngine and themes.FontEngine.apply_config then
          local c = font_cfg()
          themes.FontEngine.apply_config(c)
        end
        if chrome.minimal_icons_set_theme then
          chrome.minimal_icons_set_theme(val)
        end
        vim.notify("Icon Theme: " .. val, vim.log.levels.INFO)
      end,
      is_modified = function()
        local p = prefs.prefs or prefs.defaults or {}
        return (p.iconTheme or "signature") ~= "signature"
      end,
      reset = function()
        if prefs.prefs == nil then prefs.prefs = vim.deepcopy(prefs.defaults or {}) end
        prefs.prefs.iconTheme = "signature"
        prefs.save()
        if themes.FontEngine and themes.FontEngine.apply_config then
          themes.FontEngine.apply_config(font_cfg())
        end
        if chrome.minimal_icons_set_theme then
          chrome.minimal_icons_set_theme("signature")
        end
        vim.notify("Icon Theme: signature", vim.log.levels.INFO)
      end,
    }),
    pref_item({
      id = "workbench.dimBackdrop",
      category = "Appearance",
      label = "Dim Popup Backdrop",
      desc = "Dim editor background while floating menus are open.",
      kind = "bool",
      pref_key = "dimMenuBackdrop",
      on_desc = "Dims the editor behind open floating menus and panels.",
      off_desc = "Keeps editor brightness unchanged behind floating menus.",
    }),
    pref_item({
      id = "appearance.opacity",
      category = "Appearance",
      label = "Window Opacity",
      desc = "Neovide window background transparency (GUI only).",
      kind = "number",
      min = 0.4,
      max = 1.0,
      step = 0.05,
      round = function(v) return math.floor(v * 100 + 0.5) / 100 end,
      pref_key = "neovideOpacity",
      visible = function() return vim.g.neovide == true end,
      value_desc = function(v)
        local n = tonumber(v) or 1.0
        if n >= 0.999 then return "Fully opaque (1.00)" end
        return string.format("Translucent at %.0f%% opacity", n * 100)
      end,
    }),
    pref_item({
      id = "workbench.focusMode",
      category = "Productivity",
      label = "Focus Mode",
      desc = "Task + Pomodoro timer + quiet view. Hides the sidebar and the tab bar.",
      kind = "bool",
      pref_key = "focusMode",
      on_desc = "Hides the sidebar and tab bar. Shows mode, FOCUS, task, tomato timer, and stopwatch in the bar. Alt+T task, Alt+Shift+T start/pause tomato, Alt+X done, Alt+Shift+X delete task, Alt+Shift+C reset tomato. Left-click tomato or timer icon toggles. Right-click resets.",
      off_desc = "Turns off task, timer, and quiet view. Shows the sidebar and tabs again.",
    }),
    pref_item({
      id = "workbench.focusPomodoro",
      category = "Productivity",
      label = "Focus Timer (minutes)",
      desc = "Work round length for the Focus Mode timer.",
      kind = "number",
      min = 1,
      max = 120,
      step = 5,
      pref_key = "focusPomodoroMinutes",
      value_desc = function(v)
        return "Work round is " .. tostring(math.floor(tonumber(v) or 25)) .. " minutes."
      end,
    }),
    pref_item({
      id = "workbench.reducedMotion",
      category = "Animations",
      label = "Reduced Motion",
      desc = "Disable all cursor/scroll animations for accessibility or minimal feel.",
      kind = "bool",
      pref_key = "reducedMotion",
      on_desc = "Turns off cursor and scroll animations globally.",
      off_desc = "Allows configured cursor and scroll animations.",
    }),
    pref_item({
      id = "workbench.animationsEnabled",
      category = "Animations",
      label = "Animations",
      desc = "Enable smooth animations across panels, menus, sidebar, terminal drawer, and reload.",
      kind = "bool",
      pref_key = "animationsEnabled",
      on_desc = "Smooth UI animations are enabled across panels, sidebar, and reload.",
      off_desc = "Disables all panel, sidebar, and reload UI animations.",
    }),
    pref_item({
      id = "appearance.panelAnimations",
      category = "Animations",
      label = "Panel & Sidebar Motion",
      desc = "Motion curve & speed for floating panels, menus, and sidebar edge gleam.",
      kind = "enum",
      options = {
        { value = "off", label = "Instant", desc = "No panel drop-in, fade, or sidebar glow animation." },
        { value = "flowing", label = "Flowing Spring", desc = "Silky ~120ms Spotlight drop-in + smooth alpha dissolve." },
      },
      pref_key = "panelAnimations",
    }),
    pref_item({
      id = "appearance.panelTrailVfx",
      category = "Animations",
      label = "Panel & Sidebar Accent Glow",
      desc = "Subtle theme-accent border & separator gleam when panels or sidebar open.",
      kind = "bool",
      pref_key = "panelTrailVfx",
      on_desc = "Pulses a subtle theme-accent gleam on panel borders and sidebar separator on open.",
      off_desc = "Uses clean drop-in fade without border or separator glow.",
    }),
    pref_item({
      id = "appearance.reloadAnimation",
      category = "Animations",
      label = "Reload Transition",
      desc = "Smooth fade-out and reveal curtain when reloading with Ctrl+Shift+R.",
      kind = "bool",
      pref_key = "reloadAnimation",
      on_desc = "Smoothly fades the workspace out and back in across app reloads.",
      off_desc = "Reloads immediately without a fade transition.",
    }),
    pref_item({
      id = "workbench.oledBlack",
      category = "Appearance",
      label = "OLED Black",
      desc = "Use pure black editor background (OLED-friendly).",
      kind = "bool",
      pref_key = "oledBlack",
      on_desc = "Overrides editor backgrounds to pure #000000 black.",
      off_desc = "Uses the active Color Theme's native background colors.",
    }),
    pref_item({
      id = "workbench.highContrast",
      category = "Appearance",
      label = "High Contrast",
      desc = "Boost text/background contrast for readability.",
      kind = "bool",
      pref_key = "highContrast",
      on_desc = "Forces high-contrast foreground/background colors.",
      off_desc = "Uses the active Color Theme's native contrast.",
    }),
    pref_item({
      id = "appearance.highlightedComments",
      category = "Appearance",
      label = "Highlighted Comments",
      desc = "Render comments as frosted cards with left accent bars, rules & callout badges.",
      kind = "bool",
      pref_key = "highlightedComments",
      on_desc = "Adds full-line frosted bands, left bars (▎/┃), block corners, section rules, and callout pills (TODO/FIX/NOTE/WARN/PERF). Zero cost when off; viewport-only when on.",
      off_desc = "Uses the active Color Theme's native comment styling with zero extmarks.",
    }),
    pref_item({
      id = "workbench.cursorVfx",
      category = "Animations",
      label = "Cursor VFX",
      desc = "Particle trail effect on cursor movement (Neovide).",
      kind = "enum",
      options = {
        { value = "", label = "None", desc = "No particle trail effect on cursor movement." },
        { value = "wireframe", label = "Wireframe", desc = "Wireframe outline trail (Neovide)." },
        { value = "ripple", label = "Ripple", desc = "Soft ripple ring at cursor landing (Neovide)." },
        { value = "pixiedust", label = "Pixie Dust", desc = "Sparkling dust particles (Neovide)." },
        { value = "royal", label = "Royal", desc = "Imperial gold cursor tint, 5-point diamond aura, and swirling stardust (Line & Block)." },
      },
      pref_key = "cursorVfxMode",
    }),
    pref_item({
      id = "appearance.cursorSmoothness",
      category = "Animations",
      label = "Cursor Smoothness",
      desc = "Neovide cursor animation style.",
      kind = "enum",
      options = {
        { value = "instant", label = "Instant", desc = "0 ms animation: cursor snaps immediately (fastest response)." },
        { value = "subtle", label = "Subtle", desc = "0.075 s crisp cursor glide with subtle trail." },
        { value = "flowing", label = "Flowing", desc = "0.13 s silky cursor glide with smooth flowing trail." },
      },
      pref_key = "cursorSmoothness",
    }),
    pref_item({
      id = "appearance.cursorTrail",
      category = "Animations",
      label = "Cursor Trail VFX",
      desc = "Enable cursor visual effects.",
      kind = "bool",
      pref_key = "cursorTrail",
      on_desc = "Renders the selected Cursor VFX particle trail on movement in Neovide.",
      off_desc = "Disables Cursor VFX particle trails while keeping Cursor Smoothness.",
    }),
    pref_item({
      id = "animations.savePulse",
      category = "Animations",
      label = "Save Pulse",
      desc = "Briefly pulse the active statusline filename on save.",
      kind = "bool",
      pref_key = "savePulse",
      on_desc = "Highlights the active filename in the statusline briefly when saving.",
      off_desc = "Disables the statusline save pulse indicator.",
    }),
    pref_item({
      id = "appearance.edgeScrollbar",
      category = "Appearance",
      label = "Edge Scrollbar",
      desc = "Borderless 1-column viewport indicator with diagnostic and search ticks.",
      kind = "bool",
      pref_key = "edgeScrollbar",
      on_desc = "Shows a subtle right-edge thumb plus error, warning, and search hit ticks.",
      off_desc = "Hides the right-edge scrollbar and tick strip.",
    }),
    pref_item({
      id = "appearance.fontLigatures",
      category = "Appearance",
      label = "Font Ligatures",
      desc = "Enable programming ligatures if font supports.",
      kind = "bool",
      pref_key = "fontLigatures",
      on_desc = "Enables font ligatures (e.g. =>, !=, ===) when supported by your font.",
      off_desc = "Renders multi-character operators as separate individual glyphs.",
    }),
    pref_item({
      id = "appearance.statusBarItems",
      category = "Appearance",
      label = "Status Bar Items",
      desc = "Full, Minimal, or Dev status bar profile.",
      kind = "enum",
      options = {
        { value = "full", label = "Full", desc = "Mode, file name, file type, problem count, stopwatch, and line/column." },
        { value = "minimal", label = "Minimal", desc = "File name only. Stopwatch shows only when running or paused with a time." },
        { value = "dev", label = "Dev", desc = "Mode, file name, and stopwatch (pomodoro) only." },
      },
      pref_key = "statusBarItems",
    }),
    pref_item({
      id = "workbench.disableAltShortcuts",
      category = "Appearance",
      label = "Disable Alt Shortcuts",
      desc = "Turn off Alt-based keybinds when your OS/WM grabs them. Restart required.",
      kind = "bool",
      pref_key = "disableAltShortcuts",
      on_desc = "Disables Alt-key shortcuts on next restart to avoid OS/WM conflicts.",
      off_desc = "Enables Alt-based shortcuts (Alt+;, Alt+Up/Down, etc.).",
    }),
  }
end

local function format_value(item)
  local v = item.get()
  if item.kind == "bool" then
    return v and "On" or "Off"
  elseif item.kind == "number" then
    local s = tostring(v)
    if item.unit and item.unit ~= "" then
      return s .. " " .. item.unit
    end
    return s
  elseif item.kind == "enum" or item.kind == "theme" then
    local opts = type(item.options) == "function" and item.options() or (item.options or {})
    for _, o in ipairs(opts) do
      if o.value == v then
        return o.label
      end
    end
    return tostring(v or "")
  elseif item.kind == "font" then
    return tostring(v or "")
  end
  return tostring(v or "")
end

local function describe_current_option(item)
  if not item then return "", "" end
  local v = item.get()
  local val_label = format_value(item)
  if type(item.value_desc) == "function" then
    return val_label, item.value_desc(v, val_label)
  elseif item.kind == "bool" then
    if v == true and item.on_desc then
      return val_label, item.on_desc
    elseif v ~= true and item.off_desc then
      return val_label, item.off_desc
    end
  elseif item.kind == "enum" or item.kind == "theme" then
    local opts = type(item.options) == "function" and item.options() or (item.options or {})
    for _, o in ipairs(opts) do
      if o.value == v and o.desc and o.desc ~= "" then
        return o.label or val_label, o.desc
      end
    end
  end
  return val_label, string.format("Currently set to %s.", val_label)
end

local adjust_item_inner
local function adjust_item(item, dir, close_and_run_picker)
  if not item then return end
  local _ok, _err = pcall(function() adjust_item_inner(item, dir, close_and_run_picker) end)
  if not _ok then
    vim.notify("Could not apply '" .. tostring(item.label or item.id) .. "': " .. tostring(_err), vim.log.levels.WARN)
  end
end

adjust_item_inner = function(item, dir, close_and_run_picker)
  -- dir: -1 = Left, +1 = Right, 0 = Enter/Space (confirm/select)
  if item.kind == "bool" then
    if dir == 0 then
      -- Enter confirms current value (no accidental change).
      return
    end
    item.set(dir > 0)
  elseif item.kind == "number" then
    if dir == 0 then
      -- Enter confirms current value (no accidental +step).
      return
    end
    local step = item.step or 1
    local cur = tonumber(item.get()) or item.min or 0
    local delta = (dir < 0) and -step or step
    local nxt = math.max(item.min or -math.huge, math.min(item.max or math.huge, cur + delta))
    item.set(nxt)
  elseif item.kind == "enum" or item.kind == "theme" then
    if dir == 0 then
      if item.open_picker then
        close_and_run_picker(item.open_picker)
      end
      -- No picker: Enter confirms current choice (no change).
      return
    end
    local opts = type(item.options) == "function" and item.options() or (item.options or {})
    if #opts == 0 then return end
    local cur = item.get()
    local cur_i = 1
    for i, o in ipairs(opts) do
      if o.value == cur then
        cur_i = i
        break
      end
    end
    local step = (dir < 0) and -1 or 1
    local nxt_i = ((cur_i - 1 + step) % #opts) + 1
    item.set(opts[nxt_i].value)
  elseif item.kind == "font" then
    if item.open_picker then
      close_and_run_picker(item.open_picker)
    end
  end
end

local active_close_fn = nil

function M.is_open()
  return active_close_fn ~= nil
end

function M.reset_all()
  prefs.reset()
  local c = font_cfg()
  c.editor = { family = "CaskaydiaCove Nerd Font", size = "11.5", weight = "regular", bold = false, line_space = 0 }
  c.sidebar = { scale = 2, width = 24, icon_padding = " ", indent_width = 2, chevron_style = 1, git_badge = 1 }
  c.terminal = { height = 24, shell = "auto", line_space = 0 }
  save_font_cfg(c)
  if themes.ThemeEngine then
    pcall(themes.ThemeEngine.apply_theme, "onedark")
    pcall(themes.ThemeEngine.save_active_theme, "onedark")
  end
  vim.notify("All settings reset to defaults", vim.log.levels.INFO)
end

function M.open(initial_cat)
  if active_close_fn then
    pcall(active_close_fn)
    return
  end

  local ed = core_utils.find_editor_win and core_utils.find_editor_win() or vim.api.nvim_get_current_win()
  local schema = build_schema()
  -- Hide GUI-only settings (e.g. window opacity) when running in TUI.
  if not vim.g.neovide then
    local filtered = {}
    for _, item in ipairs(schema) do
      if item.visible == nil or type(item.visible) ~= "function" or item.visible() then
        table.insert(filtered, item)
      end
    end
    schema = filtered
  end
  local cat_idx = 1
  if type(initial_cat) == "string" and initial_cat ~= "" then
    for i, c in ipairs(CATEGORIES) do
      if c:lower() == initial_cat:lower() then
        cat_idx = i
        break
      end
    end
  end

  local buf = vim.api.nvim_create_buf(false, true)
  vim.b[buf].is_picker = true
  vim.bo[buf].buftype = "nofile"
  vim.bo[buf].bufhidden = "wipe"
  vim.bo[buf].undolevels = -1

  local ui = vim.api.nvim_list_uis()[1] or { width = vim.o.columns or 120, height = vim.o.lines or 40 }
  local width = math.min(88, math.max(68, math.floor(ui.width * 0.74)))
  if width > ui.width - 4 then width = math.max(54, ui.width - 4) end
  local height = math.min(22, math.max(16, math.floor(ui.height * 0.68)))
  if height > ui.height - 4 then height = math.max(14, ui.height - 4) end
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
  vim.wo[win].number = false
  vim.wo[win].relativenumber = false
  vim.wo[win].signcolumn = "no"
  vim.wo[win].foldcolumn = "0"
  vim.wo[win].cursorline = false
  vim.wo[win].wrap = false
  vim.wo[win].list = false
  vim.wo[win].spell = false
  vim.wo[win].winhighlight = "Normal:MinimalFloatSurface,NormalFloat:MinimalFloatSurface"
  if _G.style_minimal_float_win then _G.style_minimal_float_win(win) else pcall(function() vim.wo[win].winblend = 6 end) end

  local closed = false
  local function close_fn(opts)
    if closed then return end
    if _minimal_settings_applying then
      if not (opts and opts._rearmed) then
        vim.schedule(function()
          if closed or not win or not vim.api.nvim_win_is_valid(win) then return end
          pcall(vim.api.nvim_create_autocmd, "WinLeave", {
            buffer = buf,
            once = true,
            callback = function() close_fn({ _rearmed = true }) end,
          })
        end)
      end
      return
    end
    closed = true
    pcall(flush_pending_all)
    active_close_fn = nil
    if ui_state.clear_active_menu then ui_state.clear_active_menu(close_fn) end
    if ui_state.restore_picker_cursor then pcall(ui_state.restore_picker_cursor) end
    if win and vim.api.nvim_win_is_valid(win) then
      pcall(vim.api.nvim_win_close, win, true)
    end
    restore_editor_focus(ed)
  end
  active_close_fn = close_fn
  if ui_state.register_active_menu then ui_state.register_active_menu(close_fn, win) end
  if ui_state.set_picker_cursor then pcall(ui_state.set_picker_cursor, "MenuCursorHidden") end

  local function close_and_run_picker(fn)
    close_fn()
    vim.schedule(fn)
  end

  local sb = nil
  local filtered = {}
  local selected = 1
  local scroll_top = 1
  local tab_bounds = {}
  local row_item_map = {}

  local header_rows = 3
  local footer_rows = 3
  local rail_w = 19
  local list_rows = math.max(10, height - header_rows - footer_rows)
  local visible_slots = list_rows
  local cat_row_map = {}

  local function refilter()
    local q = sb and sb.text:lower() or ""
    local cur_cat = (q ~= "") and "All" or CATEGORIES[cat_idx]
    local prev_id = filtered[selected] and filtered[selected].id or nil
    filtered = {}
    for _, item in ipairs(schema) do
      local cat_ok = (cur_cat == "All") or (item.category == cur_cat)
      if cat_ok then
        if q == ""
          or item.label:lower():find(q, 1, true)
          or item.id:lower():find(q, 1, true)
          or item.category:lower():find(q, 1, true)
          or item.desc:lower():find(q, 1, true)
        then
          table.insert(filtered, item)
        end
      end
    end
    selected = 1
    if prev_id then
      for i, it in ipairs(filtered) do
        if it.id == prev_id then
          selected = i
          break
        end
      end
    end
    if selected > #filtered then selected = math.max(1, #filtered) end
    if scroll_top > math.max(1, #filtered - visible_slots + 1) then
      scroll_top = math.max(1, #filtered - visible_slots + 1)
    end
  end

  local function clamp_scroll()
    if #filtered == 0 then
      selected = 1
      scroll_top = 1
      return
    end
    selected = math.max(1, math.min(#filtered, selected))
    if selected < scroll_top then
      scroll_top = selected
    elseif selected > scroll_top + visible_slots - 1 then
      scroll_top = selected - visible_slots + 1
    end
  end

  local function wrap_text(txt, max_w)
    local out = {}
    local cur = ""
    for word in (txt or ""):gmatch("%S+") do
      if cur == "" then
        cur = word
      elseif vim.fn.strdisplaywidth(cur .. " " .. word) <= max_w then
        cur = cur .. " " .. word
      else
        table.insert(out, cur)
        cur = word
      end
    end
    if cur ~= "" then table.insert(out, cur) end
    if #out == 0 then table.insert(out, "") end
    return out
  end

  local function render()
    if closed or not vim.api.nvim_buf_is_valid(buf) then return end

    local pad_side = 2
    local margin = string.rep(" ", pad_side)
    local inner_w = math.max(40, width - (pad_side * 2))
    local right_w = math.max(26, inner_w - rail_w - 1) -- 1 col for vertical │ divider

    if #filtered > 0 then
      selected = math.max(1, math.min(#filtered, selected))
    else
      selected = 1
      scroll_top = 1
    end

    local sel_item = filtered[selected]
    local footer_lines = {}
    local footer_spans = {}
    local bot_rule = margin .. string.rep(" ", inner_w)
    table.insert(footer_lines, bot_rule)

    if sel_item then
      local val_label, opt_effect = describe_current_option(sel_item)
      local info_line = (sel_item.label or "") .. "  ·  " .. (opt_effect or sel_item.desc or "")
      local wrapped = wrap_text(info_line, inner_w - 2)
      local max_desc = 2
      for wi = 1, math.min(max_desc, #wrapped) do
        local wl = margin .. "  " .. wrapped[wi]
        table.insert(footer_lines, wl)
        if wi == 1 then
          local sep_pos = wl:find("  ·  ", 1, true)
          if sep_pos then
            table.insert(footer_spans, { #footer_lines, pad_side + 2, sep_pos - 1, "MinimalMenuSection" })
            table.insert(footer_spans, { #footer_lines, sep_pos - 1, #wl, "Comment" })
          else
            table.insert(footer_spans, { #footer_lines, pad_side + 2, #wl, "Comment" })
          end
        else
          table.insert(footer_spans, { #footer_lines, pad_side + 2, #wl, "Comment" })
        end
      end
      if val_label and #wrapped == 0 then
        table.insert(footer_lines, margin .. "  " .. val_label)
      end
    end

    list_rows = math.max(#CATEGORIES, height - header_rows - #footer_lines)
    visible_slots = list_rows
    clamp_scroll()
    if filtered[selected] ~= sel_item then
      sel_item = filtered[selected]
    end

    local lines = {}
    local spans = {}
    tab_bounds = {}
    row_item_map = {}
    cat_row_map = {}

    -- Top search bar
    table.insert(lines, "")
    local search_prompt = "/ "
    local count_right = (#filtered > 0) and string.format("%d / %d", selected, #filtered) or "0"
    local search_text = sb and sb.get_display_line(search_prompt, "Filter settings...") or (search_prompt .. "▏")
    local max_s_w = math.max(16, inner_w - vim.fn.strdisplaywidth(count_right) - 2)
    if vim.fn.strdisplaywidth(search_text) > max_s_w then
      search_text = vim.fn.strcharpart(search_text, 0, max_s_w - 2) .. "…"
    end
    local h_gap = math.max(2, inner_w - vim.fn.strdisplaywidth(search_text) - vim.fn.strdisplaywidth(count_right))
    local h_line = margin .. search_text .. string.rep(" ", h_gap) .. count_right
    table.insert(lines, h_line)
    table.insert(spans, { #lines, pad_side, pad_side + #search_prompt, "FolderPickerSearch" })
    if sb and sb.text == "" then
      table.insert(spans, { #lines, pad_side + #search_prompt, pad_side + #search_text, "Comment" })
    end
    table.insert(spans, { #lines, #h_line - #count_right, #h_line, "Comment" })

    -- Single quiet top hairline beneath the search line; pure whitespace separates columns
    local top_rule = margin .. string.rep("─", inner_w)
    table.insert(lines, top_rule)
    table.insert(spans, { #lines, pad_side, #top_rule, "MinimalMenuRule" })

    local is_searching = (sb and sb.text ~= "")
    local last_i = math.min(#filtered, scroll_top + visible_slots - 1)
    local body_start_lnum = #lines + 1

    local cat_counts = { All = #schema }
    for _, sc_it in ipairs(schema) do
      if sc_it.category then
        cat_counts[sc_it.category] = (cat_counts[sc_it.category] or 0) + 1
      end
    end

    for r = 1, list_rows do
      local lnum = body_start_lnum + r - 1

      -- Left category rail cell with muted right-aligned count (fixed rail_w display cols)
      local cat = CATEGORIES[r]
      local left_txt
      local left_spans = {}
      if cat then
        local is_cur_cat = (not is_searching) and (r == cat_idx)
        local c_ptr = "  "
        local cnt_s = tostring(cat_counts[cat] or 0)
        local max_c = rail_w - 4 - #cnt_s - 1
        local c_label = cat
        if vim.fn.strdisplaywidth(c_label) > max_c then
          c_label = vim.fn.strcharpart(c_label, 0, math.max(3, max_c - 1)) .. "…"
        end
        local c_gap = math.max(1, rail_w - 1 - vim.fn.strdisplaywidth(c_ptr .. c_label) - #cnt_s)
        left_txt = c_ptr .. c_label .. string.rep(" ", c_gap) .. cnt_s .. " "
        local b_cnt = #c_ptr + #c_label + c_gap
        cat_row_map[lnum] = r
        if is_cur_cat then
          table.insert(left_spans, { 0, #left_txt - 1, "MinimalMenuSelBg" })
          table.insert(left_spans, { 0, #c_ptr, "MinimalMenuSelBar" })
          table.insert(left_spans, { #c_ptr, #c_ptr + #c_label, "MinimalMenuSelLabel" })
          table.insert(left_spans, { b_cnt, b_cnt + #cnt_s, "MinimalMenuSelVal" })
        else
          table.insert(left_spans, { #c_ptr, #c_ptr + #c_label, "Comment" })
          table.insert(left_spans, { b_cnt, b_cnt + #cnt_s, "MinimalMenuSection" })
        end
      else
        left_txt = string.rep(" ", rail_w)
      end

      -- Right setting row cell (fixed right_w display cols)
      local item_idx = scroll_top + r - 1
      local it = (#filtered > 0 and item_idx <= last_i) and filtered[item_idx] or nil
      local right_txt
      local right_spans = {}
      if #filtered == 0 and r == 2 then
        local empty = "  No matching settings"
        right_txt = empty .. string.rep(" ", math.max(0, right_w - vim.fn.strdisplaywidth(empty)))
        table.insert(right_spans, { 2, #empty, "Comment" })
      elseif it then
        local is_sel = (item_idx == selected)
        local is_mod = it.is_modified and it.is_modified()
        local val_str = format_value(it)
        local val_pill
        local is_bool = (it.kind == "bool")
        local bool_on = is_bool and (it.get() == true)
        if is_bool then
          val_pill = bool_on and "● On" or "○ Off"
        elseif it.kind == "font" or it.kind == "theme" then
          val_pill = val_str .. " ›"
        else
          val_pill = val_str
        end
        if is_mod then
          val_pill = "· " .. val_pill
        end

        local sel_marker = "   "
        local inner_right_pad = 1
        local max_title_w = math.max(12, right_w - 4 - vim.fn.strdisplaywidth(val_pill) - 2)
        local title_txt = it.label
        if vim.fn.strdisplaywidth(title_txt) > max_title_w then
          title_txt = vim.fn.strcharpart(title_txt, 0, max_title_w - 1) .. "…"
        end
        local pad_mid = math.max(2, right_w - inner_right_pad - 3 - vim.fn.strdisplaywidth(title_txt) - vim.fn.strdisplaywidth(val_pill))
        right_txt = sel_marker .. title_txt .. string.rep(" ", pad_mid) .. val_pill .. string.rep(" ", inner_right_pad)

        local val_start = #sel_marker + #title_txt + pad_mid
        local val_end = #right_txt - inner_right_pad
        row_item_map[lnum] = { idx = item_idx, val_col = pad_side + rail_w + 1 + val_start }

        if is_sel then
          table.insert(right_spans, { 1, #right_txt, "MinimalMenuSelBg" })
          table.insert(right_spans, { 1, #sel_marker, "MinimalMenuSelBar" })
          table.insert(right_spans, { #sel_marker, #sel_marker + #title_txt, "MinimalMenuSelLabel" })
          table.insert(right_spans, { val_start, val_end, "MinimalMenuSelVal" })
        else
          table.insert(right_spans, { #sel_marker, #sel_marker + #title_txt, "Normal" })
          local val_hl = "Special"
          if is_bool then
            val_hl = bool_on and "DiagnosticOk" or "Comment"
          end
          table.insert(right_spans, { val_start, val_end, val_hl })
        end
      else
        right_txt = string.rep(" ", right_w)
      end

      local div_ch = " "
      local full_line = margin .. left_txt .. div_ch .. right_txt
      table.insert(lines, full_line)
      local base_l = pad_side
      for _, ls in ipairs(left_spans) do
        table.insert(spans, { lnum, base_l + ls[1], base_l + ls[2], ls[3] })
      end
      local div_b0 = base_l + #left_txt
      local base_r = div_b0 + #div_ch
      for _, rs in ipairs(right_spans) do
        table.insert(spans, { lnum, base_r + rs[1], base_r + rs[2], rs[3] })
      end
    end

    local base_line = #lines
    for _, fl in ipairs(footer_lines) do
      table.insert(lines, fl)
    end
    for _, fs in ipairs(footer_spans) do
      table.insert(spans, { base_line + fs[1], fs[2], fs[3], fs[4] })
    end

    vim.bo[buf].modifiable = true
    vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
    vim.bo[buf].modifiable = false

    local ns = vim.api.nvim_create_namespace("MinimalSettingsUI")
    vim.api.nvim_buf_clear_namespace(buf, ns, 0, -1)
    for _, sp in ipairs(spans) do
      pcall(vim.api.nvim_buf_add_highlight, buf, ns, sp[4], sp[1] - 1, sp[2], sp[3])
    end

    if _G.refresh_floating_window_border then
      pcall(_G.refresh_floating_window_border, win)
    elseif chrome.style_minimal_float_win then
      pcall(chrome.style_minimal_float_win, win)
    end
  end

  local pickers = require("minimal_pickers")
  sb = pickers.make_searchbar("", function()
    refilter()
    render()
  end)
  pickers.bind_searchbar_keys(buf, sb)

  local function step_sel(delta)
    if #filtered == 0 then return end
    selected = ((selected - 1 + delta) % #filtered) + 1
    render()
  end

  local function scroll_view(delta)
    if #filtered == 0 then return end
    local max_top = math.max(1, #filtered - visible_slots + 1)
    scroll_top = math.max(1, math.min(max_top, scroll_top + delta))
    if selected < scroll_top then
      selected = scroll_top
    elseif selected > scroll_top + visible_slots - 1 then
      selected = scroll_top + visible_slots - 1
    end
    render()
  end

  local function modify_sel(dir)
    local item = filtered[selected]
    if not item then return end
    adjust_item(item, dir, close_and_run_picker)
    if not closed then
      render()
    end
  end

  local function switch_category(delta)
    if sb and sb.text ~= "" then
      sb.text = ""
      sb.pos = 1
    end
    cat_idx = ((cat_idx - 1 + delta) % #CATEGORIES) + 1
    refilter()
    render()
  end

  local modes = { "n", "i", "s", "v" }
  vim.keymap.set(modes, "<Up>", function() step_sel(-1) end, { buffer = buf, nowait = true })
  vim.keymap.set(modes, "<C-p>", function() step_sel(-1) end, { buffer = buf, nowait = true })
  vim.keymap.set(modes, "<Down>", function() step_sel(1) end, { buffer = buf, nowait = true })
  vim.keymap.set(modes, "<C-n>", function() step_sel(1) end, { buffer = buf, nowait = true })
  vim.keymap.set(modes, "<PageUp>", function() step_sel(-visible_slots) end, { buffer = buf, nowait = true })
  vim.keymap.set(modes, "<PageDown>", function() step_sel(visible_slots) end, { buffer = buf, nowait = true })

  vim.keymap.set(modes, "<Left>", function() modify_sel(-1) end, { buffer = buf, nowait = true })
  vim.keymap.set(modes, "<Right>", function() modify_sel(1) end, { buffer = buf, nowait = true })
  vim.keymap.set(modes, "<CR>", function() modify_sel(0) end, { buffer = buf, nowait = true })
  vim.keymap.set(modes, "<C-Space>", function() modify_sel(0) end, { buffer = buf, nowait = true })

  vim.keymap.set(modes, "<Tab>", function() switch_category(1) end, { buffer = buf, nowait = true })
  vim.keymap.set(modes, "<S-Tab>", function() switch_category(-1) end, { buffer = buf, nowait = true })
  for i = 1, #CATEGORIES do
    vim.keymap.set(modes, "<M-" .. i .. ">", function()
      if sb and sb.text ~= "" then
        sb.text = ""
        sb.pos = 1
      end
      cat_idx = i
      refilter()
      render()
    end, { buffer = buf, nowait = true })
  end

  vim.keymap.set(modes, "<M-r>", function()
    local item = filtered[selected]
    if item and item.reset then
      item.reset()
      render()
      vim.notify("Reset " .. item.label .. " to default", vim.log.levels.INFO)
    end
  end, { buffer = buf, nowait = true })

  vim.keymap.set(modes, "<M-S-r>", function()
    M.reset_all()
    refilter()
    render()
  end, { buffer = buf, nowait = true })

  vim.keymap.set(modes, "<LeftMouse>", function()
    local ok_m, mp = pcall(vim.fn.getmousepos)
    if not ok_m or not mp then return end
    if mp.winid ~= win then
      close_fn()
      return
    end
    local col0 = math.max(0, (mp.column or 1) - 1)
    local clicked_cat = cat_row_map[mp.line]
    if clicked_cat and col0 < (2 + rail_w) then
      if sb and sb.text ~= "" then
        sb.text = ""
        sb.pos = 1
      end
      cat_idx = clicked_cat
      refilter()
      render()
      return
    end
    local info = row_item_map[mp.line]
    if info then
      selected = info.idx
      if col0 >= info.val_col then
        local item = filtered[selected]
        if item and (item.kind == "number" or item.kind == "enum" or item.kind == "theme") and not item.open_picker then
          modify_sel(col0 < info.val_col + 4 and -1 or 1)
        elseif item and item.kind == "theme" then
          modify_sel(col0 < info.val_col + 4 and -1 or 0)
        elseif item and item.kind == "bool" then
          -- Mouse click toggles bool (direct action).
          item.set(not item.get())
          render()
        else
          modify_sel(0)
        end
      else
        render()
      end
    end
  end, { buffer = buf, nowait = true })

  vim.keymap.set(modes, "<2-LeftMouse>", function()
    local ok_m, mp = pcall(vim.fn.getmousepos)
    if ok_m and mp and mp.winid == win and row_item_map[mp.line] then
      selected = row_item_map[mp.line].idx
      modify_sel(0)
    end
  end, { buffer = buf, nowait = true })

  vim.keymap.set(modes, "<ScrollWheelUp>", function() scroll_view(-1) end, { buffer = buf, nowait = true })
  vim.keymap.set(modes, "<ScrollWheelDown>", function() scroll_view(1) end, { buffer = buf, nowait = true })

  vim.keymap.set(modes, "<Esc>", close_fn, { buffer = buf, nowait = true })
  vim.keymap.set(modes, "<C-c>", close_fn, { buffer = buf, nowait = true })
  vim.keymap.set(modes, "<C-,>", close_fn, { buffer = buf, nowait = true })
  vim.keymap.set(modes, "<M-,>", close_fn, { buffer = buf, nowait = true })
  vim.api.nvim_create_autocmd("WinLeave", { buffer = buf, once = true, callback = close_fn })

  refilter()
  render()

  M._last_instance = {
    get_filtered = function() return filtered end,
    get_selected = function() return selected, filtered[selected] end,
    get_category = function() return CATEGORIES[cat_idx] end,
    set_category = function(idx_or_name)
      if sb and sb.text ~= "" then
        sb.text = ""
        sb.pos = 1
      end
      if type(idx_or_name) == "number" then
        cat_idx = math.max(1, math.min(#CATEGORIES, idx_or_name))
      elseif type(idx_or_name) == "string" then
        for i, c in ipairs(CATEGORIES) do
          if c:lower() == idx_or_name:lower() then cat_idx = i break end
        end
      end
      refilter()
      render()
    end,
    set_query = function(q)
      if sb then
        sb.set_text(q or "")
      else
        refilter()
        render()
      end
    end,
    select_id = function(id)
      for i, it in ipairs(filtered) do
        if it.id == id then
          selected = i
          render()
          return it
        end
      end
      return nil
    end,
    adjust = modify_sel,
    scroll = scroll_view,
    close = close_fn,
    buf = buf,
    win = win,
  }
end

return M