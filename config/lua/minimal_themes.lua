-- =============================================================================
-- MINIMAL CODE EDITOR - THEME & FONT CONFIGURATION ENGINE
-- =============================================================================
local M = {}
if _G._minimal_themes_loaded then return M end
_G._minimal_themes_loaded = true

-- 18. MINIMAL CODE EDITOR THEMES ENGINE & LIVE PREVIEW SELECTOR (Ctrl+K Ctrl+T)
_G.ThemeEngine = {}
local ThemeEngine = _G.ThemeEngine
ThemeEngine.themes = {
  { id = "cyberaurora", name = "Aurora", desc = "High-contrast Electric Aurora on Deep Midnight", is_light = false },
  { id = "daylight", name = "Daylight", desc = "Crisp High-Clarity Light Theme on Clean Porcelain (#fafbfd)", is_light = true },
  { id = "nocturne", name = "Nocturne", desc = "Gothic Black Velvet, Mahogany & Dragon Ruby (#0b0709)", is_light = false },
  { id = "sakura", name = "Sakura", desc = "Velvet Nocturnal Plum & Blooming Cherry Neon (#0c0712)", is_light = false },
  { id = "synthwave", name = "Synthwave", desc = "1984 Arcade Neon Fuchsia, Cyan & Sun Orange (#0d091a)", is_light = false },
  { id = "obsidian_emerald", name = "Obsidian Emerald", desc = "Deep Volcanic Forest & Luminous Emerald Mint (#080d0b)", is_light = false },
  { id = "nordic_frost", name = "Nordic Frost", desc = "Arctic Slate & Polar Aurora Ice Accents (#131720)", is_light = false },
  { id = "warm_latte", name = "Warm Latte", desc = "Glare-Free Warm Parchment Cream & Espresso Ink (#f6f1e7)", is_light = true },
  { id = "mint_breeze", name = "Mint Breeze", desc = "Airy Seafoam Porcelain Light & Ocean Cyan (#f3faf7)", is_light = true },
}

function ThemeEngine.is_light_theme(theme_id)
  for _, t in ipairs(ThemeEngine.themes) do
    if t.id == theme_id then
      return t.is_light == true
    end
  end
  return theme_id == "daylight"
end

local theme_state_file = vim.fn.stdpath("state") .. "/active_theme.txt"

function ThemeEngine.get_active_theme()
  if vim.fn.filereadable(theme_state_file) == 1 then
    local lines = vim.fn.readfile(theme_state_file)
    if lines and lines[1] and lines[1]:match("%S") then
      local saved = vim.trim(lines[1])
      for _, t in ipairs(ThemeEngine.themes) do
        if t.id == saved then return saved end
      end
    end
  end
  return "cyberaurora"
end

function ThemeEngine.save_active_theme(theme_id)
  pcall(vim.fn.mkdir, vim.fn.fnamemodify(theme_state_file, ":p:h"), "p")
  vim.fn.writefile({ theme_id }, theme_state_file)
end

local function apply_theme_picker_highlights()
  local is_light = (vim.o.background == "light")
  local fn_hl = vim.api.nvim_get_hl(0, { name = "Function", link = false })
  local norm_hl = vim.api.nvim_get_hl(0, { name = "Normal", link = false })
  local comm_hl = vim.api.nvim_get_hl(0, { name = "Comment", link = false })
  local arrow_fg = (fn_hl and fn_hl.fg) and string.format("#%06x", fn_hl.fg) or (is_light and "#2468c8" or "#61afef")
  local norm_fg = (norm_hl and norm_hl.fg) and string.format("#%06x", norm_hl.fg) or (is_light and "#2c313c" or "#abb2bf")
  local desc_fg = (comm_hl and comm_hl.fg) and string.format("#%06x", comm_hl.fg) or (is_light and "#7b8294" or "#5c6370")

  vim.api.nvim_set_hl(0, "ThemeItemArrow", { fg = arrow_fg, bold = true })
  vim.api.nvim_set_hl(0, "ThemeItemActive", { fg = is_light and "#161a22" or "#ffffff", bold = true })
  vim.api.nvim_set_hl(0, "ThemeItemName", { fg = norm_fg })
  vim.api.nvim_set_hl(0, "ThemeItemDesc", { fg = desc_fg, italic = true })
end

function ThemeEngine.apply_theme(theme_id)
  local want_bg = ThemeEngine.is_light_theme(theme_id) and "light" or "dark"
  if vim.o.background ~= want_bg then
    vim.o.background = want_bg
  end
  if vim.g.colors_name ~= theme_id then
    pcall(vim.cmd, "colorscheme " .. theme_id)
  end

  local is_light = (vim.o.background == "light")

  -- Subtle slim separation border line matching theme
  local border_hl = vim.api.nvim_get_hl(0, { name = "FloatBorder", link = false })
  local subtle_grey = (border_hl and border_hl.fg) and string.format("#%06x", border_hl.fg) or (is_light and "#dcd7cc" or "#2c313c")
  vim.api.nvim_set_hl(0, "WinSeparator", { fg = subtle_grey, bg = "NONE", bold = false })
  vim.api.nvim_set_hl(0, "VertSplit", { fg = subtle_grey, bg = "NONE", bold = false })
  vim.api.nvim_set_hl(0, "NvimTreeWinSeparator", { fg = subtle_grey, bg = "NONE", bold = false })

  -- Minimal Homescreen Highlights matching theme accents
  local fn_hl = vim.api.nvim_get_hl(0, { name = "Function", link = false })
  local fn_fg = (fn_hl and fn_hl.fg) and string.format("#%06x", fn_hl.fg) or (is_light and "#2468c8" or "#61afef")
  local kw_hl = vim.api.nvim_get_hl(0, { name = "Keyword", link = false })
  local kw_fg = (kw_hl and kw_hl.fg) and string.format("#%06x", kw_hl.fg) or (is_light and "#7c47c2" or "#e5c07b")
  local norm_hl = vim.api.nvim_get_hl(0, { name = "Normal", link = false })
  local norm_fg = (norm_hl and norm_hl.fg) and string.format("#%06x", norm_hl.fg) or (is_light and "#2c313c" or "#abb2bf")
  local norm_bg = (norm_hl and norm_hl.bg) and string.format("#%06x", norm_hl.bg) or (is_light and "#f6f4ef" or "#1e222a")
  local comm_hl = vim.api.nvim_get_hl(0, { name = "Comment", link = false })
  local comm_fg = (comm_hl and comm_hl.fg) and string.format("#%06x", comm_hl.fg) or (is_light and "#7b8294" or "#7f848e")
  local float_hl = vim.api.nvim_get_hl(0, { name = "NormalFloat", link = false })
  local float_bg = (float_hl and float_hl.bg) and string.format("#%06x", float_hl.bg) or (is_light and "#f0ede6" or "#1e222a")
  local vis_hl = vim.api.nvim_get_hl(0, { name = "Visual", link = false })
  local vis_bg = (vis_hl and vis_hl.bg) and string.format("#%06x", vis_hl.bg) or (is_light and "#dce4f0" or "#3e4451")

  vim.api.nvim_set_hl(0, "MinimalHomeBanner", { fg = fn_fg, bold = true })
  vim.api.nvim_set_hl(0, "MinimalHomeTagline", { fg = comm_fg, italic = true })
  vim.api.nvim_set_hl(0, "MinimalHomeSubtitle", { fg = comm_fg, italic = true })
  vim.api.nvim_set_hl(0, "MinimalHomeKey", { fg = kw_fg, bold = true })
  vim.api.nvim_set_hl(0, "MinimalHomeDesc", { fg = norm_fg })
  vim.api.nvim_set_hl(0, "MinimalHomeHint", { fg = comm_fg })
  vim.api.nvim_set_hl(0, "MinimalHomeHeader", { fg = fn_fg, bold = true })
  vim.api.nvim_set_hl(0, "MinimalHomeRecent", { fg = fn_fg })
  vim.api.nvim_set_hl(0, "MinimalHomeArrow", { fg = fn_fg, bold = true })

  -- Multi-Cursor & Menu Picker Highlights
  vim.api.nvim_set_hl(0, "MultipleCursorsCursor", { bg = fn_fg, fg = norm_bg, bold = true })
  vim.api.nvim_set_hl(0, "MultipleCursorsLockedCursor", { bg = kw_fg, fg = norm_bg, bold = true })
  vim.api.nvim_set_hl(0, "MultipleCursorsVisual", { bg = vis_bg })
  vim.api.nvim_set_hl(0, "MenuCursorHidden", { blend = 100, fg = float_bg, bg = float_bg })
  vim.api.nvim_set_hl(0, "FolderCursorHidden", { blend = 100, fg = vis_bg, bg = vis_bg })
  vim.api.nvim_set_hl(0, "FolderPickerSelected", { fg = is_light and norm_fg or "#ffffff", bg = vis_bg, bold = true })
  apply_theme_picker_highlights()

  if _G.apply_menu_theme_highlights then
    _G.apply_menu_theme_highlights()
  end
  if _G.apply_nvimtree_theme_highlights then
    _G.apply_nvimtree_theme_highlights()
  end
  if _G.apply_bufferline_theme_highlights then
    _G.apply_bufferline_theme_highlights()
  end
  if _G.reapply_all_icon_colors then
    _G.reapply_all_icon_colors()
  end
  if _G.apply_markdown_highlights then
    _G.apply_markdown_highlights()
  end
  if _G.apply_rainbow_hls then
    _G.apply_rainbow_hls()
  end
  if _G.apply_breadcrumb_highlights then
    _G.apply_breadcrumb_highlights()
  end
  if _G.apply_statusline_capsule_highlights then
    _G.apply_statusline_capsule_highlights()
  end
  if _G.apply_spell_highlights then
    _G.apply_spell_highlights()
  end

  -- Zero-animation, instant cursor & window movement for Neovide GUI
  if _G.apply_neovide_instant_settings then
    _G.apply_neovide_instant_settings()
  end
end

_G.open_theme_picker = function()
  local prev_theme = vim.g.colors_name or ThemeEngine.get_active_theme()
  local active_id = prev_theme
  local active_sel = 1
  local filtered = {}

  local buf = vim.api.nvim_create_buf(false, true)
  vim.b[buf].is_picker = true
  vim.bo[buf].buftype = "nofile"
  vim.bo[buf].bufhidden = "wipe"
  vim.bo[buf].undolevels = -1

  for i, t in ipairs(ThemeEngine.themes) do
    if t.id == active_id then
      active_sel = i
      break
    end
  end

  local ui = vim.api.nvim_list_uis()[1] or { width = 120, height = 40 }
  local width = math.min(38, ui.width - 6)
  local height = math.min(ui.height - 6, #ThemeEngine.themes + 2)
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
    title = " Themes ",
    title_pos = "center",
  })

  vim.cmd("stopinsert")
  vim.wo[win].cursorline = false
  vim.wo[win].wrap = false
  vim.wo[win].winhighlight = "Normal:NormalFloat,FloatBorder:FloatBorder"
  pcall(function() vim.wo[win].winblend = 6 end)

  local confirmed = false

  local function cancel_selection()
    if not confirmed then
      ThemeEngine.apply_theme(prev_theme)
    end
    pcall(vim.api.nvim_win_close, win, true)
    local ed = _G.find_editor_win()
    if ed and vim.api.nvim_win_is_valid(ed) then
      vim.api.nvim_set_current_win(ed)
    end
    vim.cmd("startinsert")
    _G.clear_active_menu(cancel_selection)
  end

  _G.register_active_menu(cancel_selection, win)

  apply_theme_picker_highlights()

  local sb = nil

  local function render(update_preview)
    if not vim.api.nvim_buf_is_valid(buf) then return end
    local query = sb and sb.get_text() or ""
    filtered = {}
    for _, t in ipairs(ThemeEngine.themes) do
      if query == "" or t.name:lower():find(query:lower(), 1, true) or t.id:lower():find(query:lower(), 1, true) then
        table.insert(filtered, t)
      end
    end

    local search_line = sb and sb.get_display_line(" ❯ ", "Filter themes...") or " ❯ ▏"
    local lines = {
      search_line,
      "",
    }

    local hl_ops = {
      { group = "FolderPickerSearch", line = 0, s = 0, e = 5 },
    }
    if #filtered == 0 then
      table.insert(lines, "   No matching themes")
    else
      if active_sel > #filtered then active_sel = #filtered end
      if active_sel < 1 then active_sel = 1 end
      for i, t in ipairs(filtered) do
        local prefix = (i == active_sel) and " ▎ " or "   "
        local row_str = prefix .. t.name
        if vim.fn.strdisplaywidth(row_str) > width - 2 then
          row_str = vim.fn.strcharpart(row_str, 0, width - 5) .. "..."
        end
        table.insert(lines, row_str)
        local l_idx = #lines - 1
        if i == active_sel then
          table.insert(hl_ops, { group = "ThemeItemArrow", line = l_idx, s = 1, e = 4 })
          table.insert(hl_ops, { group = "ThemeItemActive", line = l_idx, s = 4, e = #row_str })
        else
          table.insert(hl_ops, { group = "ThemeItemName", line = l_idx, s = 3, e = #row_str })
        end
      end
    end

    vim.bo[buf].modifiable = true
    vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
    vim.bo[buf].modifiable = false

    local ns_id = vim.api.nvim_create_namespace("theme_picker_hl")
    vim.api.nvim_buf_clear_namespace(buf, ns_id, 0, -1)
    for _, op in ipairs(hl_ops) do
      pcall(vim.api.nvim_buf_add_highlight, buf, ns_id, op.group, op.line, op.s, op.e)
    end

    if #filtered > 0 and vim.api.nvim_win_is_valid(win) then
      pcall(vim.api.nvim_win_set_cursor, win, { 2 + active_sel, 1 })
      if update_preview ~= false then
        local sel = filtered[active_sel]
        if sel then
          ThemeEngine.apply_theme(sel.id)
        end
      end
    end
  end

  sb = _G.make_searchbar("", function()
    active_sel = 1
    render(true)
  end)

  _G.bind_searchbar_keys(buf, sb)

  render(false)

  local function confirm_selection()
    confirmed = true
    if #filtered > 0 then
      local sel = filtered[active_sel] or filtered[1]
      ThemeEngine.apply_theme(sel.id)
      ThemeEngine.save_active_theme(sel.id)
    else
      ThemeEngine.apply_theme(prev_theme)
    end
    pcall(vim.api.nvim_win_close, win, true)
    local ed = _G.find_editor_win()
    if ed and vim.api.nvim_win_is_valid(ed) then
      vim.api.nvim_set_current_win(ed)
    end
    vim.cmd("startinsert")
    _G.clear_active_menu(cancel_selection)
  end

  local function move_up()
    if #filtered == 0 then return end
    active_sel = active_sel - 1
    if active_sel < 1 then active_sel = #filtered end
    render(true)
  end

  local function move_down()
    if #filtered == 0 then return end
    active_sel = active_sel + 1
    if active_sel > #filtered then active_sel = 1 end
    render(true)
  end

  vim.api.nvim_create_autocmd("WinLeave", {
    buffer = buf,
    once = true,
    callback = cancel_selection,
  })

  vim.keymap.set({ "n", "i", "s", "v" }, "<CR>", confirm_selection, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "<Esc>", cancel_selection, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "<C-c>", cancel_selection, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "q", cancel_selection, { buffer = buf, nowait = true })

  vim.keymap.set({ "n", "i", "s", "v" }, "<Up>", move_up, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "<C-p>", move_up, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "<Down>", move_down, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "<C-n>", move_down, { buffer = buf, nowait = true })
end

-- =============================================================================
-- UNIFIED APPEARANCE & FONT CONFIGURATION ENGINE (Ctrl+Shift+K+T)
-- Multi-target control:
--   1: Editor   -> Family (live filter), Size (9..24pt), Weight (b/w500/w600), Spacing
--   2: Sidebar  -> Combined Scale Presets, Width, Icon Padding, Indent Depth, Chevrons, Git Badges
--   3: Terminal -> Drawer Height, Shell Profile, Line Spacing
-- =============================================================================
_G.FontEngine = {}
local FontEngine = _G.FontEngine
FontEngine.config_file = vim.fn.stdpath("state") .. "/font_config.json"
FontEngine.legacy_file = vim.fn.stdpath("state") .. "/active_font.txt"
FontEngine.cached_fonts = nil

FontEngine.font_sizes = { "9", "9.5", "10", "10.5", "11", "11.5", "12", "12.5", "13", "14", "15", "16", "18", "20", "24" }
FontEngine.font_weights = {
  { id = "regular", name = "Regular", bold = false },
  { id = "bold", name = "Bold (:b)", bold = true },
  { id = "w500", name = "Medium (:w500)", bold = false },
  { id = "w600", name = "SemiBold (:w600)", bold = false },
}
FontEngine.line_spacings = {
  { val = -2, name = "Compact (-2 px)" },
  { val = 0, name = "Standard (0 px)" },
  { val = 2, name = "Relaxed (+2 px)" },
  { val = 4, name = "Spacious (+4 px)" },
}

FontEngine.scale_presets = {
  { id = "compact", name = "Compact (20 cols, 1-sp icon, 1-sp indent)", width = 20, padding = " ", indent = 1 },
  { id = "standard", name = "Standard (24 cols, 1-sp icon, 2-sp indent)", width = 24, padding = " ", indent = 2 },
  { id = "comfortable", name = "Comfortable (28 cols, 2-sp icon, 2-sp indent)", width = 28, padding = "  ", indent = 2 },
  { id = "spacious", name = "Spacious (32 cols, 2-sp icon, 3-sp indent)", width = 32, padding = "  ", indent = 3 },
  { id = "expanded", name = "Expanded (36 cols, 3-sp icon, 4-sp indent)", width = 36, padding = "   ", indent = 4 },
  { id = "roomy", name = "Roomy (40 cols, 3-sp icon, 4-sp indent)", width = 40, padding = "   ", indent = 4 },
}

FontEngine.sidebar_widths = {
  { val = 20, name = "20 columns (Ultra-compact)" },
  { val = 24, name = "24 columns (Standard compact)" },
  { val = 28, name = "28 columns (Medium comfortable)" },
  { val = 32, name = "32 columns (Spacious wide)" },
  { val = 36, name = "36 columns (Expanded wide)" },
  { val = 40, name = "40 columns (Extra roomy)" },
}

FontEngine.icon_paddings = {
  { val = "", name = "None (0 spaces - flush with folder arrows)" },
  { val = " ", name = "Compact (1 space - clean standard)" },
  { val = "  ", name = "Spacious (2 spaces - distinct separation)" },
  { val = "   ", name = "Expanded (3 spaces - wide layout)" },
}

FontEngine.indent_widths = {
  { val = 1, name = "1 space (Tight tree)" },
  { val = 2, name = "2 spaces (Standard clean tree)" },
  { val = 3, name = "3 spaces (Spacious stepped tree)" },
  { val = 4, name = "4 spaces (Deep indented hierarchy)" },
}

FontEngine.chevron_styles = {
  { id = "sleek", name = "Minimalist Sleek (› / ⌄)", closed = "›", open = "⌄" },
  { id = "nerd", name = "Nerd Font Angles ( / )", closed = "", open = "" },
  { id = "arrows", name = "Solid Triangles (▶ / ▼)", closed = "▶", open = "▼" },
  { id = "plusminus", name = "Plus / Minus (+ / -)", closed = "+", open = "-" },
  { id = "hidden", name = "Hidden (No arrows, folder icons only)", closed = " ", open = " " },
}

FontEngine.git_badge_styles = {
  { id = "dot", name = "Subtle Badge Dot (●)", placement = "after", show = true, style = "dot" },
  { id = "after", name = "After Filename (Clean ASCII: M, A, U, !)", placement = "after", show = true, style = "letters" },
  { id = "hidden", name = "Hidden (Distraction-Free, no git clutter)", placement = "after", show = false, style = "none" },
}

FontEngine.terminal_heights = {
  { val = 10, name = "10 rows (Compact drawer)" },
  { val = 14, name = "14 rows (Small drawer)" },
  { val = 18, name = "18 rows (Standard balanced)" },
  { val = 22, name = "22 rows (Medium comfort)" },
  { val = 26, name = "26 rows (Large workstation)" },
  { val = 30, name = "30 rows (Expanded drawer)" },
}

FontEngine.terminal_shells = (vim.fn.has("win32") == 1)
  and {
    { id = "auto", name = "Auto-Detect Default Shell" },
    { id = "pwsh", name = "PowerShell 7 (pwsh.exe)" },
    { id = "powershell", name = "Windows PowerShell (powershell.exe)" },
    { id = "cmd", name = "Command Prompt (cmd.exe)" },
    { id = "bash", name = "Git Bash (bash.exe)" },
  }
  or {
    { id = "auto", name = "Auto-Detect Default Shell" },
    { id = "bash", name = "Bash (/bin/bash)" },
    { id = "zsh", name = "Zsh (/usr/bin/zsh)" },
    { id = "sh", name = "Standard POSIX Shell (/bin/sh)" },
  }

FontEngine.terminal_line_spacings = {
  { val = -2, name = "Compact (-2 px)" },
  { val = 0, name = "Standard (0 px)" },
  { val = 2, name = "Relaxed (+2 px)" },
}

function FontEngine.refresh_installed_fonts()
  local list
  if vim.fn.has("win32") == 1 then
    -- Prefer Windows PowerShell 5.1 (.NET System.Drawing built-in); fall back to fast registry query on pwsh 7
    if vim.fn.executable("powershell.exe") == 1 then
      list = vim.fn.systemlist({
        "powershell.exe", "-NoLogo", "-NoProfile", "-Command",
        "Add-Type -AssemblyName System.Drawing; (New-Object System.Drawing.Text.InstalledFontCollection).Families | ForEach-Object { $_.Name }",
      })
    else
      local ps_cmd = (vim.fn.executable("pwsh.exe") == 1) and "pwsh.exe" or "powershell"
      list = vim.fn.systemlist({
        ps_cmd, "-NoLogo", "-NoProfile", "-Command",
        "Get-ItemProperty 'HKLM:\\SOFTWARE\\Microsoft\\Windows NT\\CurrentVersion\\Fonts','HKCU:\\SOFTWARE\\Microsoft\\Windows NT\\CurrentVersion\\Fonts' -ErrorAction SilentlyContinue | ForEach-Object { $_.PSObject.Properties } | Where-Object { $_.Name -notmatch '^PS' } | ForEach-Object { ($_.Name -replace '\\s*\\([^)]*\\)$','').Trim() } | Sort-Object -Unique",
      })
    end
  else
    list = vim.fn.systemlist("fc-list : family | tr ',' '\n' | sed 's/^[ \t]*//' | grep -v '^[.]' | grep -v '^$' | sort -u")
  end
  local filtered = {}
  for _, f in ipairs(list) do
    f = vim.trim(f)
    if f ~= "" and not f:match("^[%.@]") then
      table.insert(filtered, f)
    end
  end
  if #filtered == 0 then
    filtered = { "CaskaydiaCove Nerd Font", "FiraCode Nerd Font", "JetBrainsMono Nerd Font", "Monospace" }
  end
  FontEngine.cached_fonts = filtered
  local cache_path = vim.fn.stdpath("state") .. "/font_cache.json"
  pcall(vim.fn.mkdir, vim.fn.fnamemodify(cache_path, ":p:h"), "p")
  pcall(vim.fn.writefile, { vim.fn.json_encode(filtered) }, cache_path)
  return filtered
end

function FontEngine.get_installed_fonts()
  if FontEngine.cached_fonts then return FontEngine.cached_fonts end
  local cache_path = vim.fn.stdpath("state") .. "/font_cache.json"
  if vim.fn.filereadable(cache_path) == 1 then
    local lines = vim.fn.readfile(cache_path)
    if lines and #lines > 0 then
      local ok, data = pcall(vim.fn.json_decode, table.concat(lines, "\n"))
      if ok and type(data) == "table" and #data > 0 then
        FontEngine.cached_fonts = data
        return data
      end
    end
  end
  return FontEngine.refresh_installed_fonts()
end

function FontEngine.get_config()
  local legacy_name = "CaskaydiaCove Nerd Font"
  if vim.fn.filereadable(FontEngine.legacy_file) == 1 then
    local l = vim.fn.readfile(FontEngine.legacy_file)
    if l and l[1] and l[1]:match("%S") then
      legacy_name = vim.trim(l[1])
    end
  end

  local cfg = {
    target = 1,
    editor = {
      family = legacy_name,
      size = "11.5",
      bold = false,
      weight = "regular",
      line_space = 0,
    },
    sidebar = {
      scale = 2,
      width = 24,
      icon_padding = " ",
      indent_width = 2,
      chevron_style = 1,
      git_badge = 1,
    },
    terminal = {
      height = 24,
      shell = "auto",
      line_space = 0,
    },
  }

  if vim.fn.filereadable(FontEngine.config_file) == 1 then
    local content = vim.fn.readfile(FontEngine.config_file)
    if content and #content > 0 then
      local ok, data = pcall(vim.fn.json_decode, table.concat(content, "\n"))
      if ok and type(data) == "table" then
        if data.editor and type(data.editor) == "table" then
          cfg.editor.family = tostring(data.editor.family or cfg.editor.family)
          cfg.editor.size = tostring(data.editor.size or cfg.editor.size)
          cfg.editor.weight = tostring(data.editor.weight or cfg.editor.weight)
          cfg.editor.bold = (data.editor.bold == true or cfg.editor.weight == "bold")
          cfg.editor.line_space = tonumber(data.editor.line_space) or 0
        elseif data.family then
          cfg.editor.family = tostring(data.family)
          cfg.editor.size = tostring(data.size or "11.5")
          cfg.editor.weight = tostring(data.weight or "regular")
          cfg.editor.bold = (data.bold == true or cfg.editor.weight == "bold")
          cfg.editor.line_space = tonumber(data.line_space) or 0
        end

        if data.sidebar and type(data.sidebar) == "table" then
          cfg.sidebar.scale = tonumber(data.sidebar.scale) or cfg.sidebar.scale
          cfg.sidebar.width = tonumber(data.sidebar.width) or cfg.sidebar.width
          if data.sidebar.icon_padding ~= nil then cfg.sidebar.icon_padding = data.sidebar.icon_padding end
          cfg.sidebar.indent_width = tonumber(data.sidebar.indent_width) or cfg.sidebar.indent_width
          cfg.sidebar.chevron_style = tonumber(data.sidebar.chevron_style) or cfg.sidebar.chevron_style
          cfg.sidebar.git_badge = tonumber(data.sidebar.git_badge) or cfg.sidebar.git_badge
        end

        if data.terminal and type(data.terminal) == "table" then
          cfg.terminal.height = tonumber(data.terminal.height) or cfg.terminal.height
          if data.terminal.shell then cfg.terminal.shell = tostring(data.terminal.shell) end
          cfg.terminal.line_space = tonumber(data.terminal.line_space) or cfg.terminal.line_space
        end

        cfg.target = tonumber(data.target) or 1
      end
    end
  end

  cfg.family = cfg.editor.family
  cfg.size = cfg.editor.size
  cfg.weight = cfg.editor.weight
  cfg.bold = cfg.editor.bold
  cfg.line_space = cfg.editor.line_space

  return cfg
end

function FontEngine.save_config(cfg)
  if not cfg then return end
  pcall(vim.fn.mkdir, vim.fn.fnamemodify(FontEngine.config_file, ":p:h"), "p")
  local ed = cfg.editor or {
    family = cfg.family or "CaskaydiaCove Nerd Font",
    size = cfg.size or "11.5",
    weight = cfg.weight or "regular",
    bold = cfg.bold or false,
    line_space = cfg.line_space or 0,
  }
  local out = {
    target = cfg.target or 1,
    editor = ed,
    sidebar = cfg.sidebar or {
      scale = 2,
      width = 24,
      icon_padding = " ",
      indent_width = 2,
      chevron_style = 1,
      git_badge = 1,
    },
    terminal = cfg.terminal or {
      height = 24,
      shell = "auto",
      line_space = 0,
    },
  }
  local encoded = vim.fn.json_encode(out)
  vim.fn.writefile({ encoded }, FontEngine.config_file)
  pcall(vim.fn.writefile, { ed.family }, FontEngine.legacy_file)
end

function FontEngine.apply_config(cfg)
  if not cfg then return end
  local ed = cfg.editor or cfg
  if ed and ed.family and ed.family ~= "" then
    local fam = ed.family
    local compact_icons = (_G.minimal_prefs == nil or _G.minimal_prefs.compactIcons ~= false)
    if compact_icons then
      fam = fam:gsub("Nerd Font Propo", "Nerd Font Mono"):gsub("NFP", "NFM")
      if not fam:lower():find("nerd") and not fam:lower():find("nf") then
        fam = fam .. ",CaskaydiaCove Nerd Font Mono,BlexMono Nerd Font Mono,JetBrainsMono Nerd Font Mono"
      elseif not fam:lower():find("mono") and not fam:lower():find("nfm") then
        fam = fam .. ",CaskaydiaCove Nerd Font Mono,BlexMono Nerd Font Mono"
      end
    else
      if not fam:lower():find("nerd") and not fam:lower():find("nf") then
        fam = fam .. ",CaskaydiaCove Nerd Font Propo,JetBrainsMono Nerd Font Propo"
      end
    end
    local font_str = fam .. ":h" .. (ed.size or "11.5")
    if ed.bold or ed.weight == "bold" then
      font_str = font_str .. ":b"
    elseif ed.weight and ed.weight ~= "regular" and ed.weight ~= "" then
      font_str = font_str .. ":" .. ed.weight
    end
    pcall(function()
      vim.o.guifont = font_str
    end)
    if vim.g.neovide then
      pcall(function()
        vim.g.neovide_line_space = tonumber(ed.line_space) or 0
      end)
    end
  end

  local sb = cfg.sidebar
  if sb then
    if sb.width then
      _G.sidebar_width = tonumber(sb.width) or 24
    end
    local sb_sig = table.concat({
      tostring(_G.sidebar_width),
      tostring(sb.indent_width or 2),
      tostring(sb.icon_padding or " "),
      tostring(sb.chevron_style or 1),
      tostring(sb.git_badge or 1),
    }, "|")
    local tree_loaded = package.loaded["nvim-tree"]
    if tree_loaded and FontEngine._last_sidebar_sig ~= sb_sig then
      FontEngine._last_sidebar_sig = sb_sig
      local ok_api, api = pcall(require, "nvim-tree.api")
      local was_visible = ok_api and api.tree and pcall(api.tree.is_visible) and api.tree.is_visible() or false
      local prev_win = vim.api.nvim_get_current_win()
      local prev_buf = vim.api.nvim_win_is_valid(prev_win) and vim.api.nvim_win_get_buf(prev_win) or nil
      local was_tree_focused = prev_buf and vim.api.nvim_buf_is_valid(prev_buf) and vim.bo[prev_buf].filetype == "NvimTree" or false
      local chev = FontEngine.chevron_styles[sb.chevron_style] or FontEngine.chevron_styles[1]
      local git_opt = FontEngine.git_badge_styles[sb.git_badge] or FontEngine.git_badge_styles[1]
      local git_glyphs = {
        unstaged = (git_opt.style == "dot") and "●" or "M",
        staged = (git_opt.style == "dot") and "●" or "A",
        unmerged = "!",
        renamed = "R",
        untracked = (git_opt.style == "dot") and "●" or "U",
        deleted = "D",
        ignored = "·",
      }
      local decorators = _G.minimal_icon_decorator and {
        "Git", "Open", "Hidden", "Modified", "Bookmark", "Diagnostics", "Copied", _G.minimal_icon_decorator, "Cut"
      } or nil

      pcall(function()
        local ok_nt_cfg, nt_cfg = pcall(require, "nvim-tree.config")
        local prev_u = (ok_nt_cfg and nt_cfg.u_clone and nt_cfg.u_clone()) or {}
        tree_loaded.setup(vim.tbl_deep_extend("force", prev_u, {
          sort = _G.minimal_tree_sort,
          git = {
            enable = true,
            ignore = false,
            show_on_dirs = true,
            show_on_open_dirs = false,
            timeout = 400,
          },
          view = {
            width = _G.sidebar_width,
            side = "left",
            signcolumn = "no",
            cursorline = true,
            preserve_window_proportions = true,
          },
          renderer = {
            root_folder_label = false,     -- Completely hides root folder / path from sidebar
            indent_width = tonumber(sb.indent_width) or 2,
            decorators = decorators,
            icons = {
              padding = sb.icon_padding or " ",
              git_placement = git_opt.placement or "after",
              modified_placement = "after",
              show = {
                file = true,
                folder = true,
                folder_arrow = (chev.id ~= "hidden"),
                git = git_opt.show,
                modified = true,
                diagnostics = true,
              },
              glyphs = {
                folder = {
                  arrow_closed = chev.closed or "›",
                  arrow_open = chev.open or "⌄",
                },
                git = git_glyphs,
              },
            },
          },
        }))
        if ok_api and api.tree then
          if was_visible and not api.tree.is_visible() then
            pcall(api.tree.open, { focus = was_tree_focused })
          end
          if api.tree.is_visible() then
            pcall(api.tree.resize, { width = _G.sidebar_width })
            pcall(api.tree.reload)
          end
          if not was_tree_focused and prev_win and vim.api.nvim_win_is_valid(prev_win) then
            pcall(vim.api.nvim_set_current_win, prev_win)
          end
        end
      end)
    end
  end

  local tm = cfg.terminal
  if tm and tm.height then
    local th = tonumber(tm.height) or 24
    if _G.set_term_height then _G.set_term_height(th) else _G.term_height = th end
    local tw = _G.get_term_win and _G.get_term_win()
    if tw and vim.api.nvim_win_is_valid(tw) then
      pcall(vim.api.nvim_win_set_height, tw, th)
    end
  end
end

function FontEngine.get_active_font()
  return FontEngine.get_config().family
end

function FontEngine.apply_font(font_name)
  local cfg = FontEngine.get_config()
  cfg.editor.family = font_name
  cfg.family = font_name
  FontEngine.apply_config(cfg)
end

function FontEngine.save_active_font(font_name)
  local cfg = FontEngine.get_config()
  cfg.editor.family = font_name
  cfg.family = font_name
  FontEngine.save_config(cfg)
end

function FontEngine.adjust_size(delta)
  local cfg = FontEngine.get_config()
  if delta == 0 then
    cfg.editor.size = "11.5"
  else
    local cur = tonumber(cfg.editor.size) or 11.5
    local new_sz = math.max(8.0, math.min(30.0, cur + delta))
    cfg.editor.size = string.format(new_sz % 1 == 0 and "%.0f" or "%.1f", new_sz)
  end
  cfg.size = cfg.editor.size
  FontEngine.save_config(cfg)
  FontEngine.apply_config(cfg)
  vim.notify("⚡ Font size: " .. cfg.editor.size .. "pt", vim.log.levels.INFO)
end

function FontEngine.apply_preset(font_name)
  local cfg = FontEngine.get_config()
  cfg.editor.family = font_name
  cfg.family = font_name
  FontEngine.save_config(cfg)
  FontEngine.apply_config(cfg)
  vim.notify("⚡ Active Font: " .. font_name, vim.log.levels.INFO)
end

-- Live Font Size Scaler Keymaps: Ctrl+= (Zoom In), Ctrl+- (Zoom Out), Ctrl+0 (Reset)
vim.keymap.set({ "n", "i", "v", "s" }, "<C-=>", function() FontEngine.adjust_size(1) end, { desc = "Zoom In Font Size" })
vim.keymap.set({ "n", "i", "v", "s" }, "<C-+>", function() FontEngine.adjust_size(1) end, { desc = "Zoom In Font Size" })
vim.keymap.set({ "n", "i", "v", "s" }, "<C-->", function() FontEngine.adjust_size(-1) end, { desc = "Zoom Out Font Size" })
vim.keymap.set({ "n", "i", "v", "s" }, "<C-_>", function() FontEngine.adjust_size(-1) end, { desc = "Zoom Out Font Size" })
vim.keymap.set({ "n", "i", "v", "s" }, "<C-0>", function() FontEngine.adjust_size(0) end, { desc = "Reset Font Size" })

vim.api.nvim_create_user_command("FontSize", function(opts)
  local arg = tonumber(opts.args)
  if arg then
    local cfg = FontEngine.get_config()
    cfg.editor.size = tostring(arg)
    cfg.size = tostring(arg)
    FontEngine.save_config(cfg)
    FontEngine.apply_config(cfg)
    vim.notify("⚡ Font size: " .. cfg.editor.size .. "pt", vim.log.levels.INFO)
  end
end, { nargs = 1 })

vim.api.nvim_create_user_command("FontPreset", function(opts)
  if opts.args and opts.args ~= "" then
    FontEngine.apply_preset(opts.args)
  end
end, { nargs = 1 })

_G.open_font_picker = function()
  require("minimal_panels").open_font_family_picker()
end

M.ThemeEngine = _G.ThemeEngine
M.FontEngine = _G.FontEngine
return M
