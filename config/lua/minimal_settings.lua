-- =============================================================================
-- MINIMAL CODE EDITOR - SETTINGS MENU
-- Big, airy, single-list Settings UI with clean category tabs & live search
-- =============================================================================
local M = {}

local CATEGORIES = {
  "Editor",
  "Formatting",
  "Intelligence",
  "Files",
  "Explorer",
  "Terminal",
  "Appearance",
  "All",
}

local function restore_editor_focus(ed)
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
    local fallback = _G.find_editor_win and _G.find_editor_win()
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
    get = function()
      local p = _G.minimal_prefs or _G.minimal_default_prefs or {}
      return p[key]
    end,
    set = function(val)
      _G.minimal_prefs = _G.minimal_prefs or {}
      if is_num and spec.round then
        val = spec.round(val)
      end
      _G.minimal_prefs[key] = val
      if key == "lineNumbers" then
        _G.minimal_prefs.relativenumber = (val == "relative")
      end
      if _G.save_minimal_prefs then _G.save_minimal_prefs() end
      if _G.apply_minimal_prefs then _G.apply_minimal_prefs(apply_opts) end
      local msg_val = val
      if type(val) == "boolean" then msg_val = val and "ON" or "OFF" end
      vim.notify(string.format("%s: %s", spec.label or key, tostring(msg_val)), vim.log.levels.INFO)
    end,
    is_modified = function()
      local defs = _G.minimal_default_prefs or {}
      local cur = (_G.minimal_prefs or defs)[key]
      local def_v = defs[key]
      if def_v == nil or cur == nil then return false end
      if is_num then
        return math.abs((tonumber(cur) or 0) - (tonumber(def_v) or 0)) > 0.001
      end
      return cur ~= def_v
    end,
    reset = function()
      if _G.reset_minimal_prefs then
        _G.reset_minimal_prefs(key)
      end
    end,
  }
end

local function font_cfg()
  if _G.FontEngine and _G.FontEngine.get_config then
    return _G.FontEngine.get_config()
  end
  return {
    target = 1,
    editor = { family = "CaskaydiaCove Nerd Font", size = "11.5", weight = "regular", bold = false, line_space = 0 },
    sidebar = { scale = 2, width = 24, icon_padding = " ", indent_width = 2, chevron_style = 1, git_badge = 1 },
    terminal = { height = 24, shell = "auto", line_space = 0 },
  }
end

local function save_font_cfg(cfg)
  if not _G.FontEngine then return end
  _G._minimal_settings_applying = true
  pcall(function()
    if _G.FontEngine.save_config then _G.FontEngine.save_config(cfg) end
    if _G.FontEngine.apply_config then _G.FontEngine.apply_config(cfg) end
  end)
  _G._minimal_settings_applying = false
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
        { value = "on", label = "Absolute Number Lines", desc = "Shows standard 1, 2, 3... line numbers in the left gutter." },
        { value = "relative", label = "Relative Number Lines", desc = "Shows distance from the cursor line (and current line number) for fast jumps." },
        { value = "off", label = "Off", desc = "Hides all line numbers from the gutter for a distraction-free view." },
      },
      pref_key = "lineNumbers",
    }),
    pref_item({
      id = "editor.cursorStyle",
      category = "Editor",
      label = "Cursor Style",
      desc = "Choose vertical bar, solid block, or underline cursor.",
      kind = "enum",
      options = {
        { value = "line", label = "Line", desc = "Thin vertical bar cursor (standard modern editor feel)." },
        { value = "block", label = "Block", desc = "Full-character solid block cursor." },
        { value = "underline", label = "Underline", desc = "Horizontal underline cursor beneath the current character." },
      },
      pref_key = "cursorStyle",
    }),
    pref_item({
      id = "editor.cursorBlinking",
      category = "Editor",
      label = "Cursor Blinking",
      desc = "Animate cursor blinking while editing.",
      kind = "bool",
      pref_key = "cursorBlinking",
      on_desc = "Cursor blinks smoothly while idle.",
      off_desc = "Cursor stays steady without blinking.",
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
      desc = "Use Smart Esc or Alt+; to enter real Neovim Normal mode with motions and commands. Default stays insert-only.",
      kind = "bool",
      pref_key = "modalVimMode",
      on_desc = "Smart Esc toggles Insert <-> Normal mode (after closing popups/selections); Alt+; also toggles.",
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
        return string.format("Keeps at least %d %s visible above and below the cursor while scrolling.", n, n == 1 and "line" or "lines")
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
      kind = "bool",
      pref_key = "indent_guides",
      on_desc = "Renders vertical indent guide lines at each indentation level.",
      off_desc = "Hides vertical indent guide lines.",
    }),
    pref_item({
      id = "editor.rainbowIndentBlocks",
      category = "Editor",
      label = "7-Color Rainbow Indent Blocks",
      desc = "Highlight the 7 indentation levels with tinted background blocks.",
      kind = "bool",
      pref_key = "rainbowIndentBlocks",
      on_desc = "Applies subtle 7-color tinted guides across nested indentation levels.",
      off_desc = "Uses monochrome indent guides instead of rainbow colors.",
    }),
    pref_item({
      id = "editor.rainbowBrackets",
      category = "Editor",
      label = "Rainbow Bracket Pairs",
      desc = "Colorize matching parentheses, brackets, and braces by depth.",
      kind = "bool",
      pref_key = "rainbowBrackets",
      on_desc = "Colors matching (), [], {} pairs by nesting depth.",
      off_desc = "Renders brackets in standard theme syntax colors.",
    }),
    pref_item({
      id = "editor.breadcrumbs",
      category = "Editor",
      label = "Breadcrumbs",
      desc = "Show current file and symbol path above editor windows.",
      kind = "bool",
      pref_key = "breadcrumbs",
      on_desc = "Shows clickable file path + enclosing symbol in the top bar of each editor window.",
      off_desc = "Hides the breadcrumb path bar above editor windows.",
    }),
    pref_item({
      id = "editor.stickyScope",
      category = "Editor",
      label = "Sticky Scope Header",
      desc = "Display enclosing function or class name at top when Breadcrumbs are off.",
      kind = "bool",
      pref_key = "stickyScope",
      on_desc = "Shows the enclosing function/class name at the top when Breadcrumbs are Off.",
      off_desc = "Does not display a sticky enclosing scope header.",
    }),
    pref_item({
      id = "editor.debugAdapter",
      category = "Editor",
      label = "Debug Adapter (DAP)",
      desc = "Enable in-editor debugging with breakpoints, stepping, and variable inspection.",
      kind = "bool",
      pref_key = "debugAdapter",
      on_desc = "Loads nvim-dap on demand so breakpoints and debugging commands work.",
      off_desc = "Keeps Debug Adapter disabled to minimize memory and startup overhead.",
    }),
    pref_item({
      id = "editor.testRunner",
      category = "Editor",
      label = "Test Runner",
      desc = "Enable running the nearest test in a terminal.",
      kind = "bool",
      pref_key = "testRunner",
      on_desc = "Enables Leader+tn / Leader+tN to run the nearest test.",
      off_desc = "Disables built-in test runner shortcuts.",
    }),
    pref_item({
      id = "editor.fileWatcher",
      category = "Editor",
      label = "File Watcher (Auto-reload)",
      desc = "Automatically reload files changed on disk.",
      kind = "bool",
      pref_key = "fileWatcher",
      on_desc = "Reloads unmodified files automatically when changed on disk (warns if modified).",
      off_desc = "Ignores external disk changes until you reload manually.",
    }),
    pref_item({
      id = "editor.autoPairsFallback",
      category = "Editor",
      label = "Auto-pairs Fallback",
      desc = "Insert matching brackets/quotes when nvim-autopairs is unavailable.",
      kind = "bool",
      pref_key = "autoPairsFallback",
      on_desc = "Uses lightweight built-in bracket/quote pairing if nvim-autopairs isn't loaded.",
      off_desc = "Relies solely on nvim-autopairs without fallback mappings.",
    }),
    pref_item({
      id = "editor.clickableBreadcrumbs",
      category = "Editor",
      label = "Clickable Breadcrumbs",
      desc = "Click breadcrumbs to reveal files in the explorer.",
      kind = "bool",
      pref_key = "clickableBreadcrumbs",
      on_desc = "Clicking the breadcrumb bar reveals the current file in the sidebar explorer.",
      off_desc = "Breadcrumbs are display-only and ignore mouse clicks.",
    }),
    pref_item({
      id = "editor.restoreCursorPosition",
      category = "Editor",
      label = "Restore Last Cursor Position",
      desc = "Reopen files at the last edited cursor position.",
      kind = "bool",
      pref_key = "restoreCursorPosition",
      on_desc = "Jumps back to your last edited line and column when reopening a file.",
      off_desc = "Always opens files with the cursor at line 1, column 1.",
    }),
    pref_item({
      id = "editor.spellCheckCode",
      category = "Editor",
      label = "Spell Check in Comments",
      desc = "Check spelling inside code comments while ignoring identifiers.",
      kind = "bool",
      pref_key = "spell_in_code",
      on_desc = "Underlines spelling mistakes inside code comments while ignoring identifiers.",
      off_desc = "Does not spell-check code files.",
    }),
    pref_item({
      id = "editor.spellCheckProse",
      category = "Editor",
      label = "Spell Check in Prose",
      desc = "Automatically check spelling in Markdown and text documents.",
      kind = "bool",
      pref_key = "spell_in_prose",
      on_desc = "Underlines spelling mistakes in Markdown, text, and commit messages.",
      off_desc = "Disables spell-checking in prose documents.",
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
      id = "editor.formatOnType",
      category = "Formatting",
      label = "Format On Type",
      desc = "Format the current line/region as you type (when supported).",
      kind = "bool",
      pref_key = "formatOnType",
      on_desc = "Triggers LSP on-type formatting on newline/semicolon/brace when supported.",
      off_desc = "Does not reformat automatically while typing.",
    }),
    pref_item({
      id = "editor.formatOnPaste",
      category = "Formatting",
      label = "Format On Paste",
      desc = "Format pasted text to match the document.",
      kind = "bool",
      pref_key = "formatOnPaste",
      on_desc = "Re-indents pasted code blocks to match surrounding indentation.",
      off_desc = "Pastes text verbatim without re-indenting.",
    }),
    pref_item({
      id = "editor.formatUseEditorIndent",
      category = "Editor",
      label = "Use Editor Indent in Formatters",
      desc = "Force formatters (Prettier, Stylua, shfmt) to use the current tab size/spaces even without a project config.",
      kind = "bool",
      pref_key = "formatUseEditorIndent",
      apply_opts = { apply_indent_open = true },
      on_desc = "Passes your current Tab Size & Insert Spaces to formatters lacking project configs.",
      off_desc = "Lets formatters use their own defaults unless a project config exists.",
    }),
    pref_item({
      id = "editor.autoImportsOnSave",
      category = "Formatting",
      label = "Organize Imports On Save",
      desc = "Add missing imports and sort import statements on save.",
      kind = "bool",
      pref_key = "autoImportsOnSave",
      on_desc = "Organizes and adds missing imports via LSP before saving.",
      off_desc = "Leaves imports untouched when saving.",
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
    pref_item({
      id = "editor.surroundSelection",
      category = "Formatting",
      label = "Surround Selection",
      desc = "Wrap selected text when pressing quotes or bracket keys.",
      kind = "bool",
      pref_key = "surroundSelection",
      on_desc = "Pressing quotes or brackets while text is selected wraps the selection.",
      off_desc = "Pressing quotes or brackets replaces the selected text normally.",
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
      on_desc = "Displays diagnostic messages in the editor using your selected Inline Diagnostic Style.",
      off_desc = "Hides inline/virtual diagnostic messages (signs/underlines still follow Diagnostic Severity).",
    }),
    pref_item({
      id = "diagnostics.inlineStyle",
      category = "Intelligence",
      label = "Inline Diagnostic Style",
      desc = "Choose how inline errors and warnings are displayed in code.",
      kind = "enum",
      options = {
        { value = "virtual_lines", label = "Arrows & Multiline", desc = "Points arrows to the exact error column and displays the full wrapped message cleanly below the line." },
        { value = "current_line", label = "Arrows (Current Line)", desc = "Shows full multiline arrow diagnostics below the cursor line only, keeping other lines uncluttered." },
        { value = "inline", label = "Inline (End of Line)", desc = "Shows the complete diagnostic message at the end of affected lines without truncation." },
        { value = "inline_current", label = "Inline (Current Line)", desc = "Shows the complete diagnostic message at the end of the cursor line only." },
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
        { value = "warn", label = "Warnings & Errors", desc = "Shows Errors and Warnings; hides Info and Hints." },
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
        { value = "yes:1", label = "1 Column", desc = "Always reserves 1 gutter column for Git/LSP signs so code never shifts." },
        { value = "yes:2", label = "2 Columns", desc = "Always reserves 2 gutter columns for simultaneous Git and diagnostic signs." },
        { value = "auto", label = "Auto", desc = "Shows the sign column only when signs exist; hides it otherwise." },
        { value = "no", label = "Hidden", desc = "Hides the sign column completely." },
      },
      pref_key = "signColumn",
    }),

    -- FILES
    pref_item({
      id = "files.autoSave",
      category = "Files",
      label = "Auto Save",
      desc = "Save named files automatically after delay, focus change, or off.",
      kind = "enum",
      options = {
        { value = "afterDelay", label = "After Delay", desc = "Automatically saves modified named files after the configured Auto Save Delay." },
        { value = "onFocusChange", label = "On Focus Change", desc = "Automatically saves modified files when switching windows or leaving Minimal." },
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
        return string.format("Waits %d ms after typing stops before auto-saving (active when Auto Save = After Delay).", tonumber(v) or 1000)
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
        return string.format("Files larger than %.1f MB open in fast mode (syntax, LSP, folding, and undofile disabled).", tonumber(v) or 1.5)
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
      desc = "Display bottom status bar with line/col, encoding, file size, and git branch.",
      kind = "bool",
      pref_key = "showStatusBar",
      on_desc = "Displays the bottom status bar (mode, cursor position, encoding, git branch).",
      off_desc = "Hides the bottom status bar for maximum vertical code space.",
    }),
    pref_item({
      id = "explorer.compactIcons",
      category = "Explorer",
      label = "Compact File & Folder Icons",
      desc = "Use compact Nerd Font Mono icons instead of oversized proportional glyphs.",
      kind = "bool",
      pref_key = "compactIcons",
      apply_opts = { apply_font = true },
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
      on_desc = "Allows opening the bottom integrated terminal drawer via Ctrl+` / Ctrl+J.",
      off_desc = "Disables the integrated terminal drawer.",
    }),
    {
      id = "explorer.scalePreset",
      category = "Explorer",
      label = "Sidebar Density Preset",
      desc = "Quickly adjust sidebar width, icon padding, and tree indentation together.",
      kind = "enum",
      options = function()
        local out = {}
        local presets = (_G.FontEngine and _G.FontEngine.scale_presets) or { { id = "standard", name = "Standard", width = 24, padding = " ", indent = 2 } }
        for idx, sc in ipairs(presets) do
          local pad_n = #(sc.padding or " ")
          table.insert(out, {
            value = idx,
            label = sc.id:sub(1, 1):upper() .. sc.id:sub(2),
            desc = string.format("Sets sidebar width to %d cols, icon padding to %d space(s), and tree indent to %d.", sc.width or 24, pad_n, sc.indent or 2),
          })
        end
        return out
      end,
      get = function() return tonumber(font_cfg().sidebar.scale) or 2 end,
      set = function(val)
        local c = font_cfg()
        local presets = _G.FontEngine and _G.FontEngine.scale_presets or {}
        local p = presets[val]
        c.sidebar.scale = val
        if p then
          c.sidebar.width = p.width
          c.sidebar.icon_padding = p.padding
          c.sidebar.indent_width = p.indent
        end
        save_font_cfg(c)
      end,
      is_modified = function() return (tonumber(font_cfg().sidebar.scale) or 2) ~= 2 end,
      reset = function()
        local c = font_cfg()
        c.sidebar.scale = 2
        c.sidebar.width = 24
        c.sidebar.icon_padding = " "
        c.sidebar.indent_width = 2
        save_font_cfg(c)
      end,
    },
    {
      id = "explorer.iconPadding",
      category = "Explorer",
      label = "Icon Padding",
      desc = "Space between file/folder icons and names in the sidebar.",
      kind = "enum",
      options = {
        { value = "", label = "None", desc = "Places file and folder names directly next to their icons." },
        { value = " ", label = "1 Space", desc = "Adds 1 space between icons and file/folder names." },
        { value = "  ", label = "2 Spaces", desc = "Adds 2 spaces between icons and file/folder names." },
        { value = "   ", label = "3 Spaces", desc = "Adds 3 spaces between icons and file/folder names." },
      },
      get = function() return tostring(font_cfg().sidebar.icon_padding or " ") end,
      set = function(val)
        local c = font_cfg()
        c.sidebar.icon_padding = tostring(val)
        save_font_cfg(c)
      end,
      is_modified = function() return tostring(font_cfg().sidebar.icon_padding or " ") ~= " " end,
      reset = function()
        local c = font_cfg()
        c.sidebar.icon_padding = " "
        save_font_cfg(c)
      end,
    },
    {
      id = "explorer.width",
      category = "Explorer",
      label = "Sidebar Width",
      desc = "Width of the file explorer sidebar.",
      kind = "number",
      min = 16,
      max = 50,
      step = 2,
      unit = "cols",
      value_desc = function(v)
        return string.format("Explorer sidebar panel occupies %d columns.", tonumber(v) or 24)
      end,
      get = function() return tonumber(font_cfg().sidebar.width) or 24 end,
      set = function(val)
        local c = font_cfg()
        c.sidebar.width = val
        save_font_cfg(c)
      end,
      is_modified = function() return (tonumber(font_cfg().sidebar.width) or 24) ~= 24 end,
      reset = function()
        local c = font_cfg()
        c.sidebar.width = 24
        save_font_cfg(c)
      end,
    },
    {
      id = "explorer.indentWidth",
      category = "Explorer",
      label = "Tree Indent Width",
      desc = "Indentation width per folder level in the sidebar.",
      kind = "number",
      min = 1,
      max = 4,
      step = 1,
      unit = "sp",
      value_desc = function(v)
        local n = tonumber(v) or 2
        return string.format("Each nested folder level in the sidebar indents by %d %s.", n, n == 1 and "space" or "spaces")
      end,
      get = function() return tonumber(font_cfg().sidebar.indent_width) or 2 end,
      set = function(val)
        local c = font_cfg()
        c.sidebar.indent_width = val
        save_font_cfg(c)
      end,
      is_modified = function() return (tonumber(font_cfg().sidebar.indent_width) or 2) ~= 2 end,
      reset = function()
        local c = font_cfg()
        c.sidebar.indent_width = 2
        save_font_cfg(c)
      end,
    },
    {
      id = "explorer.chevronStyle",
      category = "Explorer",
      label = "Folder Arrows",
      desc = "Chevron style used beside folders in the sidebar.",
      kind = "enum",
      options = function()
        local out = {}
        local styles = (_G.FontEngine and _G.FontEngine.chevron_styles) or { { id = "sleek", name = "Minimalist Sleek", closed = "›", open = "⌄" } }
        for idx, s in ipairs(styles) do
          local lbl = s.name:gsub(" %(.*", "")
          table.insert(out, {
            value = idx,
            label = lbl,
            desc = string.format("Uses '%s' (%s / %s) chevrons beside sidebar folders.", lbl, s.closed or "›", s.open or "⌄"),
          })
        end
        return out
      end,
      get = function() return tonumber(font_cfg().sidebar.chevron_style) or 1 end,
      set = function(val)
        local c = font_cfg()
        c.sidebar.chevron_style = val
        save_font_cfg(c)
      end,
      is_modified = function() return (tonumber(font_cfg().sidebar.chevron_style) or 1) ~= 1 end,
      reset = function()
        local c = font_cfg()
        c.sidebar.chevron_style = 1
        save_font_cfg(c)
      end,
    },
    {
      id = "explorer.gitBadgeStyle",
      category = "Explorer",
      label = "Git Status Badges",
      desc = "Indicator style for modified and untracked files in explorer.",
      kind = "enum",
      options = function()
        local out = {}
        local styles = (_G.FontEngine and _G.FontEngine.git_badge_styles) or { { id = "dot", name = "Badge Dot" } }
        for idx, s in ipairs(styles) do
          local lbl = s.name:gsub(" %(.*", "")
          table.insert(out, {
            value = idx,
            label = lbl,
            desc = string.format("Displays sidebar git status indicators using the '%s' style.", lbl),
          })
        end
        return out
      end,
      get = function() return tonumber(font_cfg().sidebar.git_badge) or 1 end,
      set = function(val)
        local c = font_cfg()
        c.sidebar.git_badge = val
        save_font_cfg(c)
      end,
      is_modified = function() return (tonumber(font_cfg().sidebar.git_badge) or 1) ~= 1 end,
      reset = function()
        local c = font_cfg()
        c.sidebar.git_badge = 1
        save_font_cfg(c)
      end,
    },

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
        if _G.FontEngine and _G.FontEngine.apply_config then pcall(_G.FontEngine.apply_config, c) end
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
        local shells = (_G.FontEngine and _G.FontEngine.terminal_shells) or { { id = "auto", name = "Auto-Detect" } }
        for _, sh in ipairs(shells) do
          local d = (sh.id == "auto")
            and "Automatically picks your system shell (bash/zsh/pwsh) for new terminal tabs."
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
        if _G.FontEngine and _G.FontEngine.apply_config then pcall(_G.FontEngine.apply_config, c) end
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
        if _G.FontEngine and _G.FontEngine.apply_config then pcall(_G.FontEngine.apply_config, c) end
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
        local list = (_G.ThemeEngine and _G.ThemeEngine.themes) or {}
        for _, t in ipairs(list) do
          table.insert(out, { value = t.id, label = t.name })
        end
        return out
      end,
      get = function()
        if _G.ThemeEngine and _G.ThemeEngine.get_active_theme then
          return _G.ThemeEngine.get_active_theme()
        end
        return vim.g.colors_name or "onedark"
      end,
      set = function(val)
        if _G.ThemeEngine then
          if _G.ThemeEngine.apply_theme then pcall(_G.ThemeEngine.apply_theme, val) end
          if _G.ThemeEngine.save_active_theme then pcall(_G.ThemeEngine.save_active_theme, val) end
        end
      end,
      open_picker = function()
        if _G.open_theme_picker then _G.open_theme_picker() end
      end,
      is_modified = function() return false end,
      reset = function()
        if _G.ThemeEngine then
          pcall(_G.ThemeEngine.apply_theme, "onedark")
          pcall(_G.ThemeEngine.save_active_theme, "onedark")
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
        if _G.open_font_picker then _G.open_font_picker() end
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
        local wts = (_G.FontEngine and _G.FontEngine.font_weights) or { { id = "regular", name = "Regular" } }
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
        if _G.FontEngine and _G.FontEngine.apply_config then pcall(_G.FontEngine.apply_config, c) end
      end,
      is_modified = function() return (tonumber(font_cfg().editor.line_space) or 0) ~= 0 end,
      reset = function()
        local c = font_cfg()
        c.editor.line_space = 0
        save_font_cfg(c)
      end,
    },
    {
      id = "workbench.iconTheme",
      category = "Appearance",
      label = "Icon Theme",
      desc = "Choose the file icon theme used in the sidebar and tabs.",
      kind = "enum",
      options = {
        { value = "signature", label = "Signature", desc = "Balanced curated colors with clean contrast across dark & light themes." },
        { value = "vivid", label = "Vivid", desc = "High-saturation vibrant file and folder icon palette." },
        { value = "aurora", label = "Aurora", desc = "Cool northern-lights cyan, teal, and violet icon palette." },
        { value = "ember", label = "Ember", desc = "Warm amber, coral, and copper icon palette." },
        { value = "ocean", label = "Ocean", desc = "Deep-sea blue, aqua, and slate icon palette." },
        { value = "mono", label = "Mono", desc = "Minimalist monochrome icon palette." },
        { value = "sunset", label = "Sunset", desc = "Warm dusk gold, magenta, and rose icon palette." },
        { value = "forest", label = "Forest", desc = "Earthy emerald, moss, and sage icon palette." },
        { value = "rose", label = "Rose", desc = "Soft blush, mauve, and rose-gold icon palette." },
      },
      get = function()
        local p = _G.minimal_prefs or _G.minimal_default_prefs or {}
        return p.iconTheme or "signature"
      end,
      set = function(val)
        _G.minimal_prefs = _G.minimal_prefs or {}
        _G.minimal_prefs.iconTheme = val
        if _G.save_minimal_prefs then _G.save_minimal_prefs() end
        if _G.FontEngine and _G.FontEngine.apply_config then
          local c = font_cfg()
          _G.FontEngine.apply_config(c)
        end
        if _G.minimal_icons_set_theme then
          _G.minimal_icons_set_theme(val)
        end
        vim.notify("Icon Theme: " .. val, vim.log.levels.INFO)
      end,
      is_modified = function()
        local p = _G.minimal_prefs or _G.minimal_default_prefs or {}
        return (p.iconTheme or "signature") ~= "signature"
      end,
      reset = function()
        _G.minimal_prefs = _G.minimal_prefs or {}
        _G.minimal_prefs.iconTheme = "signature"
        if _G.save_minimal_prefs then _G.save_minimal_prefs() end
        if _G.minimal_icons_set_theme then
          _G.minimal_icons_set_theme("signature")
        end
      end,
    },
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
      id = "workbench.focusMode",
      category = "Appearance",
      label = "Focus Mode",
      desc = "Hide sidebar, tabs, and terminal for a focused writing view.",
      kind = "bool",
      pref_key = "focusMode",
      on_desc = "Hides sidebar, tab bar, and terminal so only your active code is visible.",
      off_desc = "Shows normal layout (sidebar, tabs, and bars per your settings).",
    }),
    pref_item({
      id = "workbench.zenDim",
      category = "Appearance",
      label = "Zen Dim",
      desc = "Dim inactive editor windows for focus.",
      kind = "bool",
      pref_key = "zenDim",
      on_desc = "Dims inactive split windows so the focused split stands out.",
      off_desc = "Keeps all split windows at full brightness.",
    }),
    pref_item({
      id = "neovide.opacity",
      category = "Appearance",
      label = "Window Opacity",
      desc = "Frosted background transparency when using Neovide.",
      kind = "number",
      min = 0.4,
      max = 1.0,
      step = 0.05,
      round = function(v) return math.floor(v * 100 + 0.5) / 100 end,
      pref_key = "neovideOpacity",
      value_desc = function(v)
        local n = tonumber(v) or 1.0
        if n >= 0.999 then return "Neovide window is fully opaque (1.00)." end
        return string.format("Neovide window renders translucent at %.0f%% opacity.", n * 100)
      end,
    }),
    pref_item({
      id = "appearance.liquidGlass",
      category = "Appearance",
      label = "Liquid Glass",
      desc = "Transform the entire app into frosted translucent glass with luminous borders and theme-tinted pills while keeping all builtin themes.",
      kind = "bool",
      pref_key = "liquidGlass",
      on_desc = "Enables frosted glass transparency, luminous float borders, and theme-tinted glass surfaces across all panes and builtin themes.",
      off_desc = "Uses standard solid or opacity-configured theme surfaces.",
    }),
    pref_item({
      id = "workbench.smoothMotion",
      category = "Appearance",
      label = "Smooth Motion",
      desc = "Let the cursor glide and the viewport ease between positions for a flowing feel (Neovide).",
      kind = "bool",
      pref_key = "smoothMotion",
      on_desc = "Animates cursor gliding and viewport scrolling in Neovide.",
      off_desc = "Snaps cursor and viewport immediately without motion animation.",
    }),
    pref_item({
      id = "workbench.smoothMotionStrength",
      category = "Appearance",
      label = "Smooth Motion Strength",
      desc = "Tune the gliding intensity: Subtle, Flowing, or Instant (off).",
      kind = "enum",
      options = {
        { value = "subtle", label = "Subtle", desc = "Short, crisp cursor and scroll animations." },
        { value = "flowing", label = "Flowing", desc = "Smooth, fluid cursor glide and viewport easing." },
        { value = "instant", label = "Instant", desc = "Disables motion smoothing for zero animation delay." },
      },
      pref_key = "smoothMotionStrength",
    }),
    pref_item({
      id = "workbench.reducedMotion",
      category = "Appearance",
      label = "Reduced Motion",
      desc = "Disable all cursor/scroll animations for accessibility or minimal feel.",
      kind = "bool",
      pref_key = "reducedMotion",
      on_desc = "Turns off cursor and scroll animations globally.",
      off_desc = "Allows configured cursor and scroll animations.",
    }),
    pref_item({
      id = "workbench.screenReaderMode",
      category = "Appearance",
      label = "Screen Reader Mode",
      desc = "Optimize UI for screen readers: disable animations, use plain text labels, avoid decorative glyphs.",
      kind = "bool",
      pref_key = "screenReaderMode",
      on_desc = "Disables animations and uses screen-reader-friendly plain text labels.",
      off_desc = "Uses standard visual icons and animations.",
    }),
    pref_item({
      id = "workbench.disableAltShortcuts",
      category = "Appearance",
      label = "Disable Alt Shortcuts",
      desc = "Turn off Alt-based keybinds when your OS/WM grabs them (Alt+Tab, Alt+F4, etc.). Restart required. See :AltShortcuts for the sacrificed keys and Ctrl+Shift+P / Ctrl+P for fallbacks.",
      kind = "bool",
      pref_key = "disableAltShortcuts",
      on_desc = "Disables Alt-key shortcuts on next restart to avoid OS/WM conflicts.",
      off_desc = "Enables Alt-based shortcuts (Alt+;, Alt+Up/Down, etc.).",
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
      id = "workbench.instantPickerScroll",
      category = "Appearance",
      label = "Instant Picker Scroll",
      desc = "Disable scroll animation inside menus/panels to avoid trailing selection.",
      kind = "bool",
      pref_key = "instantPickerScroll",
      on_desc = "Jumps immediately inside menus/pickers without scroll animation lag.",
      off_desc = "Applies Neovide smooth scrolling inside menus/pickers too.",
    }),
    pref_item({
      id = "workbench.cursorVfx",
      category = "Appearance",
      label = "Cursor VFX",
      desc = "Particle trail effect on cursor movement (Neovide).",
      kind = "enum",
      options = {
        { value = "", label = "None", desc = "No particle trail effect on cursor movement." },
        { value = "sonicboom", label = "Sonic Boom", desc = "Expanding shockwave ring on cursor jumps (Neovide)." },
        { value = "railgun", label = "Railgun", desc = "High-speed energy beam particles trailing the cursor (Neovide)." },
        { value = "pixiedust", label = "Pixie Dust", desc = "Sparkling dust particles around cursor movement (Neovide)." },
        { value = "torpedo", label = "Torpedo", desc = "Directional streak particles behind cursor jumps (Neovide)." },
        { value = "ripple", label = "Ripple", desc = "Soft ripple ring at the cursor landing position (Neovide)." },
        { value = "wireframe", label = "Wireframe", desc = "Wireframe outline trail on cursor jumps (Neovide)." },
      },
      pref_key = "cursorVfxMode",
    }),

    -- Editor extras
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
      on_desc = "Enables code folding (collapse/expand blocks with arrows or Leader+za/zc/zM/zR).",
      off_desc = "Disables code folding; all blocks stay expanded.",
    }),
    pref_item({
      id = "editor.foldMethod",
      category = "Editor",
      label = "Fold Method",
      desc = "How folds are detected.",
      kind = "enum",
      options = {
        { value = "indent", label = "Indent", desc = "Folds indented blocks (>= 2 lines per block; shows arrows in all languages)." },
        { value = "syntax", label = "Syntax", desc = "Uses Vim legacy syntax fold rules (shows arrows only if the syntax file defines folds)." },
        { value = "marker", label = "Marker", desc = "Only folds regions marked with {{{ and }}} in comments (no arrows otherwise)." },
        { value = "manual", label = "Manual", desc = "No automatic folds or arrows; create and toggle folds manually with zf / za." },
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
        { value = "0", label = "Off", desc = "Hides the fold gutter column (keyboard fold shortcuts still work when Folding is On)." },
        { value = "1", label = "On", desc = "Shows a padded fold gutter with ▼ / ▶ arrows spaced away from line numbers." },
        { value = "2", label = "Wide", desc = "Shows a wider padded fold gutter with extra breathing room." },
      },
      pref_key = "foldColumn",
    }),
    pref_item({
      id = "editor.confirmUnsavedOnQuit",
      category = "Editor",
      label = "Confirm Unsaved on Quit",
      desc = "Prompt before closing with unsaved changes.",
      kind = "bool",
      pref_key = "confirmUnsavedOnQuit",
      on_desc = "Prompts before closing if any buffer has unsaved changes.",
      off_desc = "Closes immediately without prompting on unsaved buffers.",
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
      id = "editor.smartIndent",
      category = "Editor",
      label = "Smart Indent",
      desc = "Context-aware indentation for code.",
      kind = "bool",
      pref_key = "smartIndent",
      on_desc = "Automatically increases indentation after opening braces/blocks in code.",
      off_desc = "Only copies previous line indentation without block-aware indenting.",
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

    -- Intelligence extras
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
        { value = "tab", label = "Tab", desc = "Press Tab to accept the highlighted completion (Enter inserts a newline)." },
        { value = "enter", label = "Enter", desc = "Press Enter to accept the highlighted completion (Tab indents/navigates)." },
        { value = "both", label = "Both", desc = "Either Tab or Enter accepts the highlighted completion item." },
      },
      pref_key = "completionAcceptKey",
    }),

    -- Explorer & Tabs extras
    pref_item({
      id = "explorer.showFileIcons",
      category = "Explorer",
      label = "Show File Icons",
      desc = "Display file type icons in explorer.",
      kind = "bool",
      pref_key = "showFileIcons",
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
      on_desc = "Shows folder icons next to directories in the sidebar.",
      off_desc = "Hides folder icons (only folder names and chevrons are shown).",
    }),
    pref_item({
      id = "explorer.gitBlameInline",
      category = "Explorer",
      label = "Inline Git Blame",
      desc = "Show last commit author inline.",
      kind = "bool",
      pref_key = "gitBlameInline",
      on_desc = "Shows the last commit author and message inline at the end of the cursor line.",
      off_desc = "Hides inline git blame annotations.",
    }),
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

    -- Appearance extras
    pref_item({
      id = "appearance.cursorSmoothness",
      category = "Appearance",
      label = "Cursor Smoothness",
      desc = "Neovide cursor animation style.",
      kind = "enum",
      options = {
        { value = "instant", label = "Instant", desc = "0 ms animation: cursor snaps immediately (fastest response)." },
        { value = "subtle", label = "Subtle", desc = "0.028 s crisp cursor glide with subtle ribbon trail." },
        { value = "flowing", label = "Flowing", desc = "0.048 s fluid, floating cursor glide with smooth ribbon trail." },
      },
      pref_key = "cursorSmoothness",
    }),
    pref_item({
      id = "appearance.cursorTrail",
      category = "Appearance",
      label = "Cursor Trail VFX",
      desc = "Enable cursor visual effects.",
      kind = "bool",
      pref_key = "cursorTrail",
      on_desc = "Renders the selected Cursor VFX particle trail on movement in Neovide.",
      off_desc = "Disables Cursor VFX particle trails while keeping Cursor Smoothness.",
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
      id = "appearance.tabBarStyle",
      category = "Appearance",
      label = "Tab Bar Style",
      desc = "Slim or full tab bar.",
      kind = "enum",
      options = {
        { value = "slim", label = "Slim", desc = "Compact tab bar without close icons or indicators, using thin separators." },
        { value = "full", label = "Full", desc = "Full tab bar showing close buttons, active indicators, and spacing." },
      },
      pref_key = "tabBarStyle",
    }),
    pref_item({
      id = "appearance.statusBarItems",
      category = "Appearance",
      label = "Status Bar Items",
      desc = "Show all or minimal status items.",
      kind = "enum",
      options = {
        { value = "all", label = "All", desc = "Shows all status bar items (branch, diagnostics, cursor, encoding, file size)." },
        { value = "minimal", label = "Minimal", desc = "Shows a stripped-down minimal status bar." },
      },
      pref_key = "statusBarItems",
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

local function adjust_item(item, dir, close_and_run_picker)
  if not item then return end
  if item.kind == "bool" then
    item.set(dir == 0 and (not item.get()) or (dir > 0))
  elseif item.kind == "number" then
    local step = item.step or 1
    local cur = tonumber(item.get()) or item.min or 0
    local delta = (dir < 0) and -step or step
    local nxt = cur + delta
    if dir == 0 and nxt > item.max then
      nxt = item.min
    else
      nxt = math.max(item.min, math.min(item.max, nxt))
    end
    item.set(nxt)
  elseif item.kind == "enum" or item.kind == "theme" then
    if dir == 0 and item.open_picker then
      close_and_run_picker(item.open_picker)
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
  if _G.reset_minimal_prefs then
    _G.reset_minimal_prefs()
  end
  local c = font_cfg()
  c.editor = { family = "CaskaydiaCove Nerd Font", size = "11.5", weight = "regular", bold = false, line_space = 0 }
  c.sidebar = { scale = 2, width = 24, icon_padding = " ", indent_width = 2, chevron_style = 1, git_badge = 1 }
  c.terminal = { height = 24, shell = "auto", line_space = 0 }
  save_font_cfg(c)
  if _G.ThemeEngine then
    pcall(_G.ThemeEngine.apply_theme, "onedark")
    pcall(_G.ThemeEngine.save_active_theme, "onedark")
  end
  vim.notify("All settings reset to defaults", vim.log.levels.INFO)
end

function M.open(initial_cat)
  if active_close_fn then
    pcall(active_close_fn)
    return
  end

  local ed = _G.find_editor_win and _G.find_editor_win() or vim.api.nvim_get_current_win()
  local schema = build_schema()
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
  local width = math.min(108, math.max(88, math.floor(ui.width * 0.78)))
  if width > ui.width - 4 then width = math.max(60, ui.width - 4) end
  local height = math.min(34, math.max(22, math.floor(ui.height * 0.82)))
  if height > ui.height - 4 then height = math.max(16, ui.height - 4) end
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
    title = " Settings ",
    title_pos = "center",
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
  vim.wo[win].winhighlight = "Normal:NormalFloat,FloatBorder:FloatBorder"
  if _G.style_minimal_float_win then _G.style_minimal_float_win(win) else pcall(function() vim.wo[win].winblend = 6 end) end

  local closed = false
  local function close_fn(opts)
    if closed then return end
    if _G._minimal_settings_applying then
      -- Re-arm close on next real leave (the one-shot autocmd was consumed).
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
    active_close_fn = nil
    if _G.clear_active_menu then _G.clear_active_menu(close_fn) end
    if _G.restore_picker_cursor then pcall(_G.restore_picker_cursor) end
    if win and vim.api.nvim_win_is_valid(win) then
      pcall(vim.api.nvim_win_close, win, true)
    end
    restore_editor_focus(ed)
  end
  active_close_fn = close_fn
  if _G.register_active_menu then _G.register_active_menu(close_fn, win) end
  if _G.set_picker_cursor then pcall(_G.set_picker_cursor, "MenuCursorHidden") end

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

  -- Clean spaced layout:
  -- Line 1: Search input + item count
  -- Line 2: space
  -- Line 3: Category tabs (pure text, no boxes)
  -- Line 4: space
  -- Lines 5 .. (height - 2): Single-line settings rows
  -- Line (height - 1): space above description
  -- Line (height): Quiet 1-line description for focused setting
  local header_rows = 4
  local footer_rows = 2
  local list_rows = math.max(6, height - header_rows - footer_rows)
  local visible_slots = list_rows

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

    local pad_side = 3
    local margin = string.rep(" ", pad_side)
    local inner_w = math.max(36, width - (pad_side * 2))

    if #filtered > 0 then
      selected = math.max(1, math.min(#filtered, selected))
    else
      selected = 1
      scroll_top = 1
    end

    -- Build footer first so list_rows/visible_slots match the exact remaining space
    local sel_item = filtered[selected]
    local footer_lines = {}
    local footer_spans = {} -- { rel_line_idx, s_col, e_col, hl_group }
    local f_div = margin .. string.rep("─", math.max(10, inner_w - 2))
    table.insert(footer_lines, f_div)
    table.insert(footer_spans, { #footer_lines, pad_side, #f_div, "Comment" })

    if sel_item then
      local desc_wrapped = wrap_text(sel_item.desc or "", inner_w)
      for _, wline in ipairs(desc_wrapped) do
        local fl = margin .. wline
        table.insert(footer_lines, fl)
        table.insert(footer_spans, { #footer_lines, pad_side, #fl, "Comment" })
      end

      local val_label, opt_effect = describe_current_option(sel_item)
      local prefix = string.format("Current (%s): ", val_label)
      local eff_wrapped = wrap_text(prefix .. opt_effect, inner_w)
      local prefix_hl = "DiagnosticInfo"
      if sel_item.kind == "bool" then
        prefix_hl = (sel_item.get() == true) and "DiagnosticOk" or "Comment"
      end
      for idx_e, eline in ipairs(eff_wrapped) do
        local fl = margin .. eline
        table.insert(footer_lines, fl)
        if idx_e == 1 then
          table.insert(footer_spans, { #footer_lines, pad_side, pad_side + #prefix, prefix_hl })
          table.insert(footer_spans, { #footer_lines, pad_side + #prefix, #fl, "Normal" })
        else
          table.insert(footer_spans, { #footer_lines, pad_side, #fl, "Normal" })
        end
      end
    end

    list_rows = math.max(5, height - header_rows - #footer_lines)
    visible_slots = list_rows
    clamp_scroll()
    -- Re-fetch sel_item after clamp_scroll in case filtered changed
    if filtered[selected] ~= sel_item then
      sel_item = filtered[selected]
    end

    local lines = {}
    local spans = {}
    tab_bounds = {}
    row_item_map = {}

    -- Line 1: Search + count
    local search_prompt = "❯ "
    local count_right = string.format("%d/%d", selected, #filtered)
    if #filtered == 0 then count_right = "0" end
    local search_text = sb and sb.get_display_line(search_prompt, "Filter...") or (search_prompt .. "▏")
    local max_s_w = math.max(20, inner_w - vim.fn.strdisplaywidth(count_right) - 2)
    if vim.fn.strdisplaywidth(search_text) > max_s_w then
      search_text = vim.fn.strcharpart(search_text, 0, max_s_w - 2) .. ".."
    end
    local h_gap = math.max(2, inner_w - vim.fn.strdisplaywidth(search_text) - vim.fn.strdisplaywidth(count_right))
    local h_line = margin .. search_text .. string.rep(" ", h_gap) .. count_right
    table.insert(lines, h_line)
    table.insert(spans, { #lines, pad_side, pad_side + #search_prompt, "FolderPickerSearch" })
    if sb and sb.text == "" then
      table.insert(spans, { #lines, pad_side + #search_prompt, pad_side + #search_text, "Comment" })
    end
    table.insert(spans, { #lines, #h_line - #count_right, #h_line, "Comment" })

    -- Line 2: space below search
    table.insert(lines, "")

    -- Line 3: Clean category tabs (zero background boxes)
    local is_searching = (sb and sb.text ~= "")
    if is_searching then
      local s_banner = margin .. string.format("Matching %d of %d", #filtered, #schema)
      table.insert(lines, s_banner)
      table.insert(spans, { #lines, pad_side, #s_banner, "Comment" })
    else
      local tab_line = margin
      local tab_hls = {}
      for idx_c, cat in ipairs(CATEGORIES) do
        local is_cur = (idx_c == cat_idx)
        local s_col = #tab_line
        tab_line = tab_line .. cat
        local e_col = #tab_line
        table.insert(tab_bounds, { idx = idx_c, s_col = s_col, e_col = e_col })
        table.insert(tab_hls, { s_col, e_col, is_cur and "FolderPickerSearch" or "Comment" })
        if idx_c < #CATEGORIES then
          tab_line = tab_line .. "   "
        end
      end
      table.insert(lines, tab_line)
      for _, th in ipairs(tab_hls) do
        table.insert(spans, { #lines, th[1], th[2], th[3] })
      end
    end

    -- Line 4: subtle divider below tabs
    local div = margin .. string.rep("─", math.max(10, inner_w - 2))
    table.insert(lines, div)
    table.insert(spans, { #lines, pad_side, #div, "Comment" })

    -- Lines 5 .. height-2: Crisp single-line setting rows
    if #filtered == 0 then
      local empty_msg = margin .. "No matching settings"
      table.insert(lines, empty_msg)
      table.insert(spans, { #lines, pad_side, #empty_msg, "Comment" })
    else
      local last_i = math.min(#filtered, scroll_top + visible_slots - 1)
      for idx_i = scroll_top, last_i do
        local it = filtered[idx_i]
        local is_sel = (idx_i == selected)
        local is_mod = it.is_modified and it.is_modified()

        local val_str = format_value(it)
        local val_pill
        if it.kind == "bool" then
          val_pill = (it.get() == true) and "On" or "Off"
        elseif it.kind == "font" or it.kind == "theme" then
          val_pill = val_str .. " ›"
        else
          val_pill = val_str
        end
        if is_mod then
          val_pill = "● " .. val_pill
        end

        local sel_marker = is_sel and " ▎ " or "   "
        local right_pad = 3
        local max_title_w = math.max(16, inner_w - vim.fn.strdisplaywidth(val_pill) - 3)
        local title_txt = it.label
        if vim.fn.strdisplaywidth(title_txt) > max_title_w then
          title_txt = vim.fn.strcharpart(title_txt, 0, max_title_w - 2) .. ".."
        end
        local pad_mid = math.max(2, width - right_pad - #sel_marker - vim.fn.strdisplaywidth(title_txt) - vim.fn.strdisplaywidth(val_pill))
        local main_line = sel_marker .. title_txt .. string.rep(" ", pad_mid) .. val_pill .. string.rep(" ", right_pad)

        table.insert(lines, main_line)
        local main_lnum = #lines
        local val_col_start = #sel_marker + #title_txt + pad_mid
        row_item_map[main_lnum] = { idx = idx_i, val_col = val_col_start }

        if is_sel then
          table.insert(spans, { main_lnum, 1, #main_line, "FolderPickerSelected" })
        else
          table.insert(spans, { main_lnum, #sel_marker, #sel_marker + #title_txt, "Normal" })
          local val_hl = "Special"
          if it.kind == "bool" then
            val_hl = (it.get() == true) and "DiagnosticOk" or "Comment"
          end
          if is_mod then
            table.insert(spans, { main_lnum, val_col_start, val_col_start + 3, "DiagnosticWarn" })
            table.insert(spans, { main_lnum, val_col_start + 3, #main_line, val_hl })
          else
            table.insert(spans, { main_lnum, val_col_start, #main_line, val_hl })
          end
        end
      end
    end

    while #lines < header_rows + list_rows do
      table.insert(lines, "")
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
    end
  end

  sb = _G.make_searchbar("", function()
    refilter()
    render()
  end)
  _G.bind_searchbar_keys(buf, sb)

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

  vim.keymap.set(modes, "<M-R>", function()
    M.reset_all()
    refilter()
    render()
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
    if mp.line == 3 and not (sb and sb.text ~= "") then
      for _, tb in ipairs(tab_bounds) do
        if col0 >= tb.s_col and col0 < tb.e_col then
          cat_idx = tb.idx
          refilter()
          render()
          return
        end
      end
      return
    end
    local info = row_item_map[mp.line]
    if info then
      selected = info.idx
      if col0 >= info.val_col then
        local item = filtered[selected]
        if item and (item.kind == "number" or item.kind == "enum" or item.kind == "theme") and col0 < info.val_col + 4 then
          modify_sel(-1)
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

-- =============================================================================
-- Export / Import Config
-- =============================================================================
_G.export_minimal_config = function()
  local p = _G.minimal_prefs or _G.minimal_default_prefs or {}
  local theme = vim.g.colors_name or (ThemeEngine and ThemeEngine.get_active_theme and ThemeEngine.get_active_theme()) or ""
  local icon_theme = (_G.minimal_prefs and _G.minimal_prefs.iconTheme) or "signature"
  local font_family = (_G.FontEngine and _G.FontEngine.get_config and (_G.FontEngine.get_config().editor and _G.FontEngine.get_config().editor.family)) or ""
  local font_size = (_G.FontEngine and _G.FontEngine.get_config and (_G.FontEngine.get_config().editor and _G.FontEngine.get_config().editor.size)) or ""

  local data = {
    version = 1,
    exported = os.date("%Y-%m-%d %H:%M:%S"),
    prefs = p,
    theme = theme,
    iconTheme = icon_theme,
    font = { family = font_family, size = font_size },
  }

  local path = vim.fn.stdpath("state") .. "/minimal_config_backup.json"
  local ok, err = pcall(function()
    vim.fn.mkdir(vim.fn.fnamemodify(path, ":p:h"), "p")
    local f = io.open(path, "w")
    if f then
      f:write(vim.fn.json_encode(data))
      f:close()
    end
  end)
  if ok then
    vim.notify("Config exported to " .. path, vim.log.levels.INFO)
  else
    vim.notify("Export failed: " .. tostring(err), vim.log.levels.ERROR)
  end
end

_G.import_minimal_config = function(path)
  path = path or (vim.fn.stdpath("state") .. "/minimal_config_backup.json")
  if vim.fn.filereadable(path) ~= 1 then
    vim.notify("No config backup found at " .. path, vim.log.levels.WARN)
    return
  end
  local f = io.open(path, "r")
  if not f then
    vim.notify("Could not read config backup", vim.log.levels.ERROR)
    return
  end
  local raw = f:read("*a")
  f:close()
  local ok, data = pcall(vim.fn.json_decode, raw)
  if not ok or type(data) ~= "table" then
    vim.notify("Invalid config backup file", vim.log.levels.ERROR)
    return
  end

  if data.prefs then
    for k, v in pairs(data.prefs) do
      _G.minimal_prefs = _G.minimal_prefs or {}
      _G.minimal_prefs[k] = v
    end
  end
  if data.theme then
    pcall(vim.cmd, "colorscheme " .. data.theme)
  end
  if data.iconTheme and _G.minimal_icons_set_theme then
    _G.minimal_icons_set_theme(data.iconTheme)
  end
  if data.font and _G.FontEngine and _G.FontEngine.apply_config then
    local c = _G.FontEngine.get_config and _G.FontEngine.get_config() or {}
    c.editor = c.editor or {}
    c.editor.family = data.font.family or c.editor.family
    c.editor.size = data.font.size or c.editor.size
    c.family = c.editor.family
    c.size = c.editor.size
    _G.FontEngine.save_config(c)
    _G.FontEngine.apply_config(c)
  end

  if _G.apply_minimal_prefs then
    _G.apply_minimal_prefs()
  end
  pcall(vim.cmd, "redrawstatus")
  pcall(vim.cmd, "redrawtabline")
  vim.notify("Config imported from " .. path, vim.log.levels.INFO)
end

return M
