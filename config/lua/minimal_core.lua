-- =============================================================================
-- Minimal Code Editor Core (Modular Architecture)
-- =============================================================================

-- ERROR SUPPRESSION LAYER (narrow: only known noisy classes are hidden;
-- every hidden message is kept in :MinimalLogs, see below)
local _minimal_suppressed = {}
_G._minimal_suppressed = _minimal_suppressed
local function _minimal_log_suppressed(msg, level)
  _minimal_suppressed[#_minimal_suppressed + 1] = {
    msg = tostring(msg),
    level = level or vim.log.levels.WARN,
    at = os.date("%H:%M:%S"),
  }
  if #_minimal_suppressed > 200 then
    table.remove(_minimal_suppressed, 1)
  end
end
local function _is_noisy_suppressed(msg)
  if type(msg) ~= "string" then return false end
  -- E486: "Pattern not found" (search with no match in silent maps)
  if msg:match("E486") then return true end
  -- E21: "Cannot make changes, 'modifiable' is off" (read-only UI buffers)
  if msg:match("E21") and msg:find("modifiable", 1, true) then return true end
  if msg:find("ID already taken", 1, true) then return true end
  return false
end
local _orig_notify = vim.notify
vim.notify = function(msg, level, opts)
  if _is_noisy_suppressed(msg) then
    _minimal_log_suppressed(msg, level)
    return
  end
  return _orig_notify(msg, level, opts)
end
-- :MinimalLogs - view suppressed messages (bug reports, support)
if vim.api.nvim_create_user_command then
  pcall(vim.api.nvim_create_user_command, "MinimalLogs", function()
    local lines = { "Minimal suppressed messages (hidden from normal view)", "" }
    if #_minimal_suppressed == 0 then
      table.insert(lines, "(none)")
    else
      for i, e in ipairs(_minimal_suppressed) do
        lines[#lines + 1] = string.format("%d. [%s] %s", i, e.at or "", e.msg)
      end
    end
    local buf = vim.api.nvim_create_buf(false, true)
    vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
    vim.bo[buf].modifiable = false
    vim.bo[buf].buftype = "nofile"
    vim.bo[buf].filetype = "text"
    local w = vim.api.nvim_open_win(buf, true, {
      relative = "editor",
      width = math.min(90, math.max(40, (vim.o.columns or 120) - 8)),
      height = math.min(30, math.max(8, (vim.o.lines or 40) - 8)),
      row = 2, col = 2, style = "minimal", border = "rounded",
      title = " Minimal Logs ", title_pos = "center",
    })
    vim.keymap.set({ "n", "i", "s", "v", "x" }, "q", function()
      if vim.api.nvim_win_is_valid(w) then pcall(vim.api.nvim_win_close, w, true) end
    end, { buffer = buf, nowait = true })
    vim.keymap.set({ "n", "i", "s", "v", "x" }, "<Esc>", function()
      if vim.api.nvim_win_is_valid(w) then pcall(vim.api.nvim_win_close, w, true) end
    end, { buffer = buf, nowait = true })
  end, { desc = "Show suppressed messages" })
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
vim.opt.termguicolors = true             -- True color support (main parity; missing set caused '&termguicolors must be set' and 256-color hl)

-- Base editor options (main-bundle parity: clipboard/fillchars/latency opts were never set in modular split)
-- Over SSH in TUI, use OSC52 for copy so yanking works back to the local machine.
-- Paste stays local to avoid slow/unreliable OSC52 paste prompts.
do
  local is_ssh = (vim.env.SSH_TTY and vim.env.SSH_TTY ~= "") or (vim.env.SSH_CONNECTION and vim.env.SSH_CONNECTION ~= "")
  local is_gui = (vim.g.neovide == true)
  if is_ssh and not is_gui then
    local ok, osc52 = pcall(require, "vim.ui.clipboard.osc52")
    if ok and type(osc52) == "table" and osc52.copy then
      local copy_plus = osc52.copy("+")
      local copy_star = osc52.copy("*")
      vim.g.clipboard = {
        name = "osc52-ssh",
        copy = { ["+"] = copy_plus, ["*"] = copy_star },
        paste = { ["+"] = function() return { vim.fn.split(vim.fn.getreg(""), "\n"), vim.fn.getregtype("") } end,
                  ["*"] = function() return { vim.fn.split(vim.fn.getreg(""), "\n"), vim.fn.getregtype("") } end },
      }
    end
  end
end
vim.opt.clipboard = "unnamedplus"
vim.opt.numberwidth = 3
vim.opt.breakindent = true
vim.opt.linespace = 3
vim.opt.signcolumn = "auto:1"
vim.opt.breakindentopt = "shift:2,min:40"
vim.opt.linebreak = true
vim.opt.showbreak = "↳ "
vim.opt.equalalways = false
vim.opt.splitright = true
vim.opt.splitbelow = true
vim.opt.undofile = true
vim.opt.ignorecase = true
vim.opt.smartcase = true
vim.opt.hidden = true
vim.opt.confirm = true
vim.opt.cursorline = true
vim.opt.sidescrolloff = 8
vim.opt.swapfile = false
vim.opt.backup = false
vim.opt.autowrite = false
vim.opt.autowriteall = false
vim.opt.mousehide = false
-- mousemoveevent off: every mouse move woke a full redraw in each split.
vim.opt.mousemoveevent = false
vim.opt.mousescroll = "ver:1,hor:3"
vim.opt.lazyredraw = false
pcall(function() vim.opt.completeopt = { "menu", "menuone", "noselect" } end)
vim.opt.showcmd = false
vim.opt.updatetime = 750
vim.opt.ttimeoutlen = 50
vim.opt.timeoutlen = 300
vim.opt.redrawtime = 1500
vim.opt.synmaxcol = 300
vim.opt.virtualedit = "onemore"
vim.opt.fillchars = {
  vert = "│", vertleft = "│", vertright = "│", verthoriz = "│",
  horiz = "─", horizup = "┴", horizdown = "┬", stl = "─", stlnc = "─",
  eob = " ", foldopen = "▼", foldclose = "▶", foldsep = " ",
}
vim.g.python_recommended_style = 0
vim.g.rust_recommended_style = 0
vim.g.markdown_recommended_style = 0
vim.g.minimal_semantic_tokens = vim.g.minimal_semantic_tokens
-- Shell: main forces /bin/bash on non-Windows ("instead of parent terminal shell e.g. Zsh")
if vim.fn.has("win32") == 0 then
  vim.opt.shell = "/bin/bash"
end

-- Seed saved sidebar width before theme/font apply, so the first
-- layout uses the right width and does not jump wide then narrow.
do
  local _sf = io.open(vim.fn.stdpath("state") .. "/last_session.json", "r")
  if _sf then
    local _raw = _sf:read("*a")
    _sf:close()
    local _okj, _dj = pcall(vim.fn.json_decode, _raw)
    if _okj and type(_dj) == "table" then
      local _w = tonumber(_dj.sidebar_width)
      if _w and _w >= 16 and _w <= 60 then vim.g._minimal_saved_sidebar_width = _w end
    end
  end
end
-- Pre-paint saved theme (main bundle parity): backup never set
-- _G._minimal_boot_theme_applied, so the runtime fallback re-applied late
-- (colors_name stayed nil at boot; theme looked unpersisted).
do
  local theme_state_file = vim.fn.stdpath("state") .. "/active_theme.txt"
  local active_id = "cyberaurora"
  local tf = io.open(theme_state_file, "r")
  if tf then
    local raw = tf:read("*l")
    tf:close()
    if raw and raw:match("%S") then active_id = vim.trim(raw) end
  end
  local ok_themes_pre, themes_pre = pcall(require, "minimal_themes")
  if ok_themes_pre and themes_pre.ThemeEngine then
    pcall(themes_pre.ThemeEngine.apply_theme, active_id, { skip_redraw = true })
    if themes_pre.FontEngine then
      if vim.o.guifont ~= "" then
        vim.schedule(function()
          pcall(themes_pre.FontEngine.apply_config, themes_pre.FontEngine.get_config(), { skip_redraw = true })
        end)
      else
        pcall(themes_pre.FontEngine.apply_config, themes_pre.FontEngine.get_config(), { skip_redraw = true })
      end
    end
    _G._minimal_boot_theme_applied = true
  else
    local light_themes = { daylight = true, mint_breeze = true, noctis_lux = true }
    vim.o.background = light_themes[active_id] and "light" or "dark"
    pcall(vim.cmd, "colorscheme " .. active_id)
  end
end

local core_utils = require("minimal_core_utils")
local safe_autocmd = core_utils.safe_autocmd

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

-- Some state files are written before the first frame. Make sure the state
-- directory exists even on a fresh install where nothing created it yet.
pcall(vim.fn.mkdir, vim.fn.stdpath("state"), "p")

-- Load modules defensively: one broken optional module must not stop the whole
-- editor from starting. The failure is logged to startup_error.log and kept in
-- :MinimalLogs so it can still be diagnosed.
local function _safe_require_mod(name)
  local ok, mod = pcall(require, name)
  if ok then
    return mod
  end
  local msg = "Minimal: module '" .. name .. "' failed to load: " .. tostring(mod)
  local state_dir = vim.fn.stdpath("state")
  pcall(vim.fn.mkdir, state_dir, "p")
  local fh = io.open(state_dir .. "/startup_error.log", "a")
  if fh then
    fh:write(os.date("%Y-%m-%d %H:%M:%S") .. " " .. msg .. "\n")
    fh:close()
  end
  if type(_minimal_log_suppressed) == "function" then
    _minimal_log_suppressed(msg, vim.log.levels.WARN)
  end
  vim.schedule(function()
    pcall(vim.notify, msg, vim.log.levels.WARN)
  end)
  return {}
end

_safe_require_mod("minimal_core_utils")
_safe_require_mod("minimal_prefs")
local minimal_chrome = _safe_require_mod("minimal_chrome")
_safe_require_mod("minimal_folding")
_safe_require_mod("minimal_diagnostics")
_safe_require_mod("minimal_terminal_colors")
local _ui_state_mod = _safe_require_mod("minimal_ui_state")
_safe_require_mod("minimal_statusline")

-- Reload app (Ctrl+Shift+R) + :MinimalReload. Registered here, before
-- VimEnter boot, because minimal_runtime (and minimal_keys) load only
-- on VimEnter; registering in core makes the key live at once. True
-- restart via :restart (session saved/restored by Neovim). Timer state
-- is saved first so Focus/stopwatch survive the restart.
if not _G._minimal_reload_registered then
  _G._minimal_reload_registered = true
  local function _minimal_reload_app()
    local sm = package.loaded["minimal_settings"]
    if sm and sm.flush_pending then pcall(sm.flush_pending) end
    local ok_p, mp = pcall(require, "minimal_prefs")
    if ok_p and mp and mp.save then pcall(mp.save) end
    local ok_ch, ch = pcall(require, "minimal_chrome")
    if ok_ch and ch.save_focus_state then pcall(ch.save_focus_state) end
    if ok_ch and ch.save_stopwatch_state then pcall(ch.save_stopwatch_state) end
    -- Flush current terminal drawer height before :restart so resized
    -- heights (including compact <12 rows) survive reload.
    local term_mod = package.loaded["minimal_terminal"]
    if term_mod and term_mod.get_term_win and term_mod.persist_terminal_height then
      local tw = term_mod.get_term_win()
      if tw and vim.api.nvim_win_is_valid(tw) then
        local cur_h = vim.api.nvim_win_get_height(tw)
        if cur_h and cur_h >= 4 then
          pcall(term_mod.persist_terminal_height, cur_h)
        end
      end
    end
    -- Save the session + mark this as a reload restart before :restart.
    -- :restart does not fire VimLeavePre in every case, and restore
    -- treats a plain project-folder start as "no session": without
    -- this the first reload lost the file and showed an empty buffer.
    do
      local ok_s, sess = pcall(require, "minimal_session")
      if ok_s and sess then
        if sess.save_session then pcall(sess.save_session) end
        if sess.mark_reload_pending then pcall(sess.mark_reload_pending) end
      end
    end
    -- Prevent VimLeavePre / TreeClose from overwriting the saved session
    -- with the closed state after we tear down sidebar/terminal for :restart.
    vim.g.minimal_is_quitting = true
    vim.g._minimal_reloading = true

    local function finish_restart()
      -- Close NvimTree and the terminal drawer before :restart so Neovim's
      -- built-in mksession does not snapshot a ghost NvimTree_1 plain window
      -- (which caused sidebar width to jump to 60 on Reload 1 and back to 24
      -- on Reload 2) or an untracked dead terminal window.
      if term_mod and term_mod.close_terminal_drawer and #vim.api.nvim_list_wins() > 1 then
        pcall(term_mod.close_terminal_drawer)
      end
      local ok_t, t_api = pcall(require, "nvim-tree.api")
      if ok_t and t_api and t_api.tree and pcall(t_api.tree.is_visible) and t_api.tree.is_visible() and #vim.api.nvim_list_wins() > 1 then
        pcall(t_api.tree.close)
      end
      -- Also detach/wipe any Homescreen buffer named "minimal" before :restart so
      -- mksession never writes `badd +0 minimal` / `edit minimal` (which spawns a
      -- phantom empty "minimal" file buffer on alternating reloads).
      for _, b in ipairs(vim.api.nvim_list_bufs()) do
        if vim.api.nvim_buf_is_valid(b) then
          local nm = vim.api.nvim_buf_get_name(b)
          local is_home = vim.b[b].is_homescreen or vim.bo[b].filetype == "minimal_home"
          if is_home or (vim.bo[b].buftype == "" and vim.fn.fnamemodify(nm, ":t") == "minimal" and vim.fn.filereadable(nm) ~= 1 and not vim.bo[b].modified) then
            local wins_using = vim.fn.win_findbuf(b)
            if #wins_using > 0 then
              -- Prefer a real listed file buffer if one exists so mksession restores
              -- the editor window with a real file rather than an empty unnamed buffer.
              local replacement = nil
              for _, rb in ipairs(vim.api.nvim_list_bufs()) do
                if rb ~= b and vim.api.nvim_buf_is_valid(rb) and vim.bo[rb].buflisted and vim.bo[rb].buftype == "" then
                  local rnm = vim.api.nvim_buf_get_name(rb)
                  if rnm ~= "" and vim.fn.filereadable(rnm) == 1 then
                    replacement = rb
                    break
                  end
                end
              end
              if not replacement then
                replacement = vim.api.nvim_create_buf(false, true)
                vim.bo[replacement].buftype = "nofile"
                vim.bo[replacement].bufhidden = "wipe"
                vim.bo[replacement].buflisted = false
              end
              for _, w in ipairs(wins_using) do
                if vim.api.nvim_win_is_valid(w) then
                  pcall(vim.api.nvim_win_set_buf, w, replacement)
                end
              end
            end
            pcall(vim.api.nvim_buf_delete, b, { force = true })
          end
        end
      end
      -- Save modified buffers before restart so :restart does not block on
      -- :confirm prompts that are hard to see in the UI.
      for _, b in ipairs(vim.api.nvim_list_bufs()) do
        if vim.api.nvim_buf_is_valid(b) and vim.bo[b].buflisted and vim.bo[b].buftype == "" and vim.bo[b].modified then
          local name = vim.api.nvim_buf_get_name(b)
          if name ~= "" then
            pcall(vim.api.nvim_buf_call, b, function() vim.cmd("silent! write") end)
          end
        end
      end
      if vim.fn.exists(":restart") == 2 then
        vim.cmd("restart!")
      else
        vim.cmd("qall!")
      end
    end

    local ok_u, ui_m = pcall(require, "minimal_ui")
    if ok_u and ui_m and ui_m.animate_reload_out then
      ui_m.animate_reload_out(finish_restart)
    else
      finish_restart()
    end
  end
  _G._minimal_reload_app = _minimal_reload_app
  -- Reload goes through the shared global so every registration site
  -- (core / runtime / keys) runs the same save + mark + restart.
  local function _minimal_reload_dispatch()
    if _G._minimal_reload_app and _G._minimal_reload_app ~= _minimal_reload_dispatch then
      pcall(_G._minimal_reload_app)
    end
  end
  _G._minimal_reload_dispatch = _minimal_reload_dispatch
  vim.keymap.set({ "n", "i", "v", "s", "t" }, "<C-S-r>", _minimal_reload_dispatch, { desc = "Reload App" })
  vim.api.nvim_create_user_command("MinimalReload", _minimal_reload_dispatch, { desc = "Reload App" })
end

-- UI chrome (nvim-tree, bufferline, devicons, gitsigns) is initialized lazily
-- after UIEnter first paint (line ~1143), on sidebar toggle, or during session
-- restore — removing the eager sync call here cuts ~100ms off cold boot.
pcall(function() if _G.apply_menu_theme_highlights then _G.apply_menu_theme_highlights() end end)
pcall(function() if _G.apply_neovide_instant_settings then _G.apply_neovide_instant_settings() end end)
pcall(function() if vim.g.neovide then vim.g.neovide_padding_top = 8; vim.g.neovide_padding_bottom = 2; vim.g.neovide_padding_left = 10; vim.g.neovide_padding_right = 10; vim.g.neovide_remember_window_size = true end end)

-- Natural screen-line navigation across wrapped lines in normal & visual mode
-- (main-bundle parity: without these, j/k/Arrows jump logical lines when wrapped)
vim.keymap.set({ "n", "x" }, "<Up>", function()
  return vim.v.count == 0 and "g<Up>" or "<Up>"
end, { expr = true, silent = true, desc = "Visual Line Up" })
vim.keymap.set({ "n", "x" }, "<Down>", function()
  return vim.v.count == 0 and "g<Down>" or "<Down>"
end, { expr = true, silent = true, desc = "Visual Line Down" })
vim.keymap.set({ "n", "x" }, "k", function()
  return vim.v.count == 0 and "gk" or "k"
end, { expr = true, silent = true, desc = "Relative Line Up" })
vim.keymap.set({ "n", "x" }, "j", function()
  return vim.v.count == 0 and "gj" or "j"
end, { expr = true, silent = true, desc = "Relative Line Down" })

-- Prose spell filetypes
local prose_spell_fts = {
  "markdown", "text", "gitcommit", "gitrebase", "mail", "asciidoc",
  "org", "rst", "tex", "plaintex", "typst", "latex", "context", "norg",
}
_G._prose_spell_fts = prose_spell_fts
_G.ensure_code_spell = _ui_state_mod.ensure_code_spell or function() end

-- Highlight appliers (main-bundle parity; were only referenced via _G and
-- via chrome/themes which never defined them in the modular split).
_G.apply_spell_highlights = function()
  local is_light = (vim.o.background == "light")
  pcall(vim.api.nvim_set_hl, 0, "SpellBad", { undercurl = true, sp = is_light and "#c93048" or "#f38ba8" })
  pcall(vim.api.nvim_set_hl, 0, "SpellCap", { undercurl = true, sp = is_light and "#b06d09" or "#fab387" })
  pcall(vim.api.nvim_set_hl, 0, "SpellLocal", { undercurl = true, sp = is_light and "#2468c8" or "#61afef" })
  pcall(vim.api.nvim_set_hl, 0, "SpellRare", { undercurl = true, sp = is_light and "#7c47c2" or "#cba6f7" })
end
local function _apply_breadcrumb_highlights()
  local is_light = (vim.o.background == "light")
  local function hex_of(name, fallback)
    local h = vim.api.nvim_get_hl(0, { name = name, link = false })
    return (h and h.fg) and string.format("#%06x", h.fg) or fallback
  end
  local dir_fg = hex_of("Comment", is_light and "#5f6672" or "#5c6370")
  local sep_fg = hex_of("FloatBorder", is_light and "#9a948a" or "#3e4451")
  local file_fg = hex_of("Normal", is_light and "#2c313c" or "#abb2bf")
  local sym_fg = hex_of("Function", is_light and "#2468c8" or "#61afef")
  local mod_fg = hex_of("WarningMsg", is_light and "#b06d09" or "#fab387")
  pcall(vim.api.nvim_set_hl, 0, "BreadcrumbDir", { fg = dir_fg })
  pcall(vim.api.nvim_set_hl, 0, "BreadcrumbSep", { fg = sep_fg })
  pcall(vim.api.nvim_set_hl, 0, "BreadcrumbFile", { fg = file_fg, bold = true })
  pcall(vim.api.nvim_set_hl, 0, "BreadcrumbModified", { fg = mod_fg, bold = true })
  pcall(vim.api.nvim_set_hl, 0, "BreadcrumbSymbol", { fg = sym_fg, bold = true })
  pcall(vim.api.nvim_set_hl, 0, "WinBar", { fg = file_fg, bg = "NONE" })
  pcall(vim.api.nvim_set_hl, 0, "WinBarNC", { fg = dir_fg, bg = "NONE" })
end
_G.apply_breadcrumb_highlights = _apply_breadcrumb_highlights
_G.apply_statusline_capsule_highlights = function()
  local is_light = (vim.o.background == "light")
  local sl = vim.api.nvim_get_hl(0, { name = "StatusLine", link = false })
  local fg_bar = (sl and sl.fg) and string.format("#%06x", sl.fg) or (is_light and "#2c313c" or "#abb2bf")
  local cm = vim.api.nvim_get_hl(0, { name = "Comment", link = false })
  local muted_fg = (cm and cm.fg) and string.format("#%06x", cm.fg) or (is_light and "#5f6672" or "#5c6370")
  pcall(vim.api.nvim_set_hl, 0, "StatusLine", { bg = "NONE", fg = fg_bar, reverse = false })
  pcall(vim.api.nvim_set_hl, 0, "StatusLineNC", { bg = "NONE", fg = muted_fg, reverse = false })
  pcall(vim.api.nvim_set_hl, 0, "StatusLineTerm", { bg = "NONE", fg = fg_bar, reverse = false })
  pcall(vim.api.nvim_set_hl, 0, "StatusLineTermNC", { bg = "NONE", fg = muted_fg, reverse = false })
  pcall(vim.api.nvim_set_hl, 0, "StatusLineSep", { fg = muted_fg, bg = "NONE" })
  pcall(vim.api.nvim_set_hl, 0, "StatusLineAccent", { fg = fg_bar, bg = "NONE", bold = true })
  -- Logo colours survive capsule transparent pass: cyan Insert, blue Normal,
  -- bright file name, purple language. Set AFTER the plain groups so they win.
  local _sl_dark = not is_light
  local tg = (type(core_utils) == "table" and core_utils.get_theme_gradient) and core_utils.get_theme_gradient(6) or nil
  local a1 = tg and tg.stops[1] or (_sl_dark and 0x61afef or 0x1e5bb8)
  local a2 = tg and tg.stops[3] or (_sl_dark and 0xc792ea or 0x7c47c2)
  local a3 = tg and tg.stops[6] or (_sl_dark and 0x00d9ff or 0x0090b8)
  pcall(vim.api.nvim_set_hl, 0, "StatusLineModeInsert", { fg = a3, bg = "NONE", bold = true })
  pcall(vim.api.nvim_set_hl, 0, "StatusLineModeNormal", { fg = a1, bg = "NONE", bold = true })
  pcall(vim.api.nvim_set_hl, 0, "StatusLineFileName", { fg = fg_bar, bg = "NONE", bold = true })
  pcall(vim.api.nvim_set_hl, 0, "StatusLineLang", { fg = a2, bg = "NONE", bold = true })
  if tg and tg.stops then
    for i = 1, 6 do
      pcall(vim.api.nvim_set_hl, 0, "StatusLineGrad" .. i, { fg = tg.stops[i], bg = "NONE", bold = true })
    end
  end
  pcall(vim.api.nvim_set_hl, 0, "StatusLineFocus", { fg = fg_bar, bg = "NONE", bold = true })
  pcall(vim.api.nvim_set_hl, 0, "StatusLineMuted", { fg = muted_fg, bg = "NONE" })
  pcall(vim.api.nvim_set_hl, 0, "StatusLineGit", { fg = "#e5c07b", bg = "NONE", bold = true })
  pcall(vim.api.nvim_set_hl, 0, "StatusLineModified", { fg = "#fab387", bg = "NONE", bold = true })
  local de = vim.api.nvim_get_hl(0, { name = "DiagnosticError", link = false })
  local rec_fg = (de and de.fg) and string.format("#%06x", de.fg) or (is_light and "#b52a35" or "#e06c75")
  pcall(vim.api.nvim_set_hl, 0, "StatusLineRec", { fg = rec_fg, bg = "NONE", bold = true })
  -- Focus timer colours: theme gradient when plenty, amber = half, red = last minutes.
  local dark = not is_light
  pcall(vim.api.nvim_set_hl, 0, "FocusTimerGood", { fg = a3, bg = "NONE", bold = true })
  pcall(vim.api.nvim_set_hl, 0, "FocusTimerMid", { fg = dark and "#e5c07b" or "#9a6b00", bg = "NONE", bold = true })
  pcall(vim.api.nvim_set_hl, 0, "FocusTimerLow", { fg = dark and "#e06c75" or "#b52a35", bg = "NONE", bold = true })
  pcall(vim.api.nvim_set_hl, 0, "FocusTimerBreak", { fg = a1, bg = "NONE", bold = true })
  for i = 1, 4 do
    local col = (tg and tg.stops) and tg.stops[math.min(6, i + 1)] or a1
    pcall(vim.api.nvim_set_hl, 0, "FocusBarGrad" .. i, { fg = col, bg = "NONE", bold = true })
  end
  _apply_breadcrumb_highlights()
end
-- Apply immediately (main parity: monolith calls it right after defining it).
-- The pre-paint theme apply above runs before this definition exists, so
-- without this the theme-picker bg-filled StatusLine* groups (bg=sl_bg)
-- stay final and the bar renders as a gray band instead of transparent.
_G.apply_statusline_capsule_highlights()
_G.apply_terminal_ansi_colors = function() pcall(require("minimal_terminal_colors").apply) end
_G.update_window_winbar = function(win)
  if not win or not vim.api.nvim_win_is_valid(win) then return end
  pcall(function() vim.wo[win].winbar = "" end)
end
-- _G.enforce_buffer_mode published below after the real local def (ui_state stub only toggles modifiable)
_G.hide_sidebar_cursor = _ui_state_mod.hide_sidebar_cursor or function() end
_G.restore_sidebar_cursor = _ui_state_mod.restore_sidebar_cursor or function() end

-- Main-bundle parity: menu theme highlights + Neovide instant settings (ported, strength->cursor_smooth)
local _parity_is_win = (vim.fn.has("win32") == 1)
_G.apply_menu_theme_highlights = function()
  local is_light = (vim.o.background == "light")
  local norm_hl = vim.api.nvim_get_hl(0, { name = "Normal", link = false })
  local float_hl = vim.api.nvim_get_hl(0, { name = "NormalFloat", link = false })
  local border_hl = vim.api.nvim_get_hl(0, { name = "FloatBorder", link = false })
  local comm_hl = vim.api.nvim_get_hl(0, { name = "Comment", link = false })
  local fn_hl = vim.api.nvim_get_hl(0, { name = "Function", link = false })
  local kw_hl = vim.api.nvim_get_hl(0, { name = "Keyword", link = false })
  local vis_hl = vim.api.nvim_get_hl(0, { name = "Visual", link = false })
  local pmenu_hl = vim.api.nvim_get_hl(0, { name = "Pmenu", link = false })

  local hex = function(h, key, fallback)
    return (h and h[key]) and string.format("#%06x", h[key]) or fallback
  end

  local norm_fg = hex(norm_hl, "fg", is_light and "#16191f" or "#abb2bf")
  local float_bg = hex(float_hl, "bg", is_light and "#f3f5fa" or "#1e222a")
  local border_fg = hex(border_hl, "fg", is_light and "#a8b3c8" or "#3e4451")
  local comm_fg = hex(comm_hl, "fg", is_light and "#3f4754" or "#5c6370")
  local fn_fg = hex(fn_hl, "fg", is_light and "#0052cc" or "#61afef")
  local kw_fg = hex(kw_hl, "fg", is_light and "#944a00" or "#e5c07b")
  local vis_bg = hex(vis_hl, "bg", is_light and "#d6e6ff" or "#2d3545")
  local pmenu_bg = hex(pmenu_hl, "bg", float_bg)
  local pill_bg = is_light and "#e6ebf4" or "#21252b"
  local active_pill_bg = is_light and fn_fg or "#2b5278"
  local inactive_fg = is_light and "#3f4754" or "#9da5b4"

  vim.api.nvim_set_hl(0, "PmenuBorder", { bg = pmenu_bg, fg = border_fg })
  vim.api.nvim_set_hl(0, "QuickFixSep", { fg = border_fg })
  -- Light themes need a clearly dark backdrop, else dim is invisible.
  vim.api.nvim_set_hl(0, "SpotlightBackdrop", { bg = is_light and "#7d8aa0" or "#000000" })
  vim.api.nvim_set_hl(0, "MenuCursorHidden", { blend = 100, fg = float_bg, bg = float_bg })
  vim.api.nvim_set_hl(0, "FolderCursorHidden", { blend = 100, fg = vis_bg, bg = vis_bg })

  vim.api.nvim_set_hl(0, "FontTargetActive", { fg = "#ffffff", bg = active_pill_bg, bold = true, blend = 0 })
  vim.api.nvim_set_hl(0, "FontTargetInactive", { fg = comm_fg, bg = pill_bg, blend = 0 })
  vim.api.nvim_set_hl(0, "FontSubtabActive", { fg = fn_fg, bold = true, underline = true })
  vim.api.nvim_set_hl(0, "FontSubtabInactive", { fg = norm_fg })
  vim.api.nvim_set_hl(0, "FontItemArrow", { fg = fn_fg, bold = true })
  vim.api.nvim_set_hl(0, "FontItemActive", { fg = is_light and norm_fg or "#ffffff", bold = true })
  vim.api.nvim_set_hl(0, "FontItemInactive", { fg = inactive_fg })
  vim.api.nvim_set_hl(0, "FontDivider", { fg = border_fg })
  vim.api.nvim_set_hl(0, "FontSearchPrompt", { fg = fn_fg, bold = true })
  vim.api.nvim_set_hl(0, "FontSearchPlaceholder", { fg = comm_fg, italic = false })

  vim.api.nvim_set_hl(0, "KeybindCatHeader", { fg = fn_fg, bold = true })
  vim.api.nvim_set_hl(0, "KeybindKey", { fg = kw_fg, bold = true })
  vim.api.nvim_set_hl(0, "KeybindDesc", { fg = norm_fg })
  vim.api.nvim_set_hl(0, "KeybindSep", { fg = border_fg })

  vim.api.nvim_set_hl(0, "FolderPickerSelected", { fg = is_light and norm_fg or "#ffffff", bg = vis_bg, bold = true, blend = 0 })
  vim.api.nvim_set_hl(0, "FolderPickerAction", { fg = fn_fg, bold = true })
  vim.api.nvim_set_hl(0, "FolderPickerDir", { fg = kw_fg })
  vim.api.nvim_set_hl(0, "FolderPickerMuted", { fg = comm_fg, italic = false })
  vim.api.nvim_set_hl(0, "FolderPickerSearch", { fg = fn_fg, bold = true })
  vim.api.nvim_set_hl(0, "FolderPickerSep", { fg = border_fg })
end

_G.spotlight_dimmer_enabled = false

local spotlight_dim_win = nil
local spotlight_dim_buf = nil
local function show_spotlight_dimmer(current_win)
  if not _G.spotlight_dimmer_enabled then
    if spotlight_dim_win and vim.api.nvim_win_is_valid(spotlight_dim_win) then
      pcall(vim.api.nvim_win_close, spotlight_dim_win, true)
      spotlight_dim_win = nil
    end
    return
  end
  if spotlight_dim_win and vim.api.nvim_win_is_valid(spotlight_dim_win) then
    pcall(vim.api.nvim_win_close, spotlight_dim_win, true)
    spotlight_dim_win = nil
  end
  if not spotlight_dim_buf or not vim.api.nvim_buf_is_valid(spotlight_dim_buf) then
    spotlight_dim_buf = vim.api.nvim_create_buf(false, true)
    vim.bo[spotlight_dim_buf].buftype = "nofile"
    vim.bo[spotlight_dim_buf].bufhidden = "hide"
    vim.b[spotlight_dim_buf].is_spotlight_dimmer = true
  end

  local ui = vim.api.nvim_list_uis()[1] or { width = vim.o.columns or 120, height = vim.o.lines or 40 }
  local h = math.max(40, ui.height or 40)
  local w = math.max(120, ui.width or 120)
  local blank_lines = {}
  local row_str = string.rep(" ", w)
  for _ = 1, h do table.insert(blank_lines, row_str) end
  vim.bo[spotlight_dim_buf].modifiable = true
  vim.api.nvim_buf_set_lines(spotlight_dim_buf, 0, -1, false, blank_lines)
  vim.bo[spotlight_dim_buf].modifiable = false

  local ok_w, dwin = pcall(vim.api.nvim_open_win, spotlight_dim_buf, false, {
    relative = "editor",
    row = 0,
    col = 0,
    width = w,
    height = h,
    style = "minimal",
    focusable = false,
    zindex = 45,
  })
  if ok_w and dwin and vim.api.nvim_win_is_valid(dwin) then
    spotlight_dim_win = dwin
    vim.wo[dwin].winhighlight = "Normal:SpotlightBackdrop,EndOfBuffer:SpotlightBackdrop"
    -- winblend 40 = 60% backdrop shows through; too weak on light themes.
    pcall(function() vim.wo[dwin].winblend = 10 end)
  end
end

local function hide_spotlight_dimmer()
  if spotlight_dim_win and vim.api.nvim_win_is_valid(spotlight_dim_win) then
    pcall(vim.api.nvim_win_close, spotlight_dim_win, true)
    spotlight_dim_win = nil
  end
end

-- Royal cursor VFX preset: imperial gold tint + 5-point diamond aura
-- (±2 horizontal wings + row-1/row+1 crown points) + swirling gold stardust
-- VFX in Neovide. Works on both Line and Block cursor styles. Zero text shift.
local _royal_aura_ns = vim.api.nvim_create_namespace("MinimalCursorRoyalAura")
local _royal_aura_buf = nil

local _sig_vfx_presets = {
  royal = {
    hl = "MinimalCursorRoyal",
    base_dark = 0xe8c468,
    base_light = 0x9c6b12,
    vfx = "pixiedust",
    opacity = 220.0,
    density = 14.0,
    lifetime = 0.9,
    speed = 9.0,
    curl = 1.6,
  },
}

local function _active_sig_vfx(p)
  p = p or _G.minimal_prefs
  if not p or p.cursorTrail == false or p.reducedMotion == true or p.cursorSmoothness == "instant" then
    return nil
  end
  return _sig_vfx_presets[p.cursorVfxMode]
end

local function _blend_hex(bg_int, fg_int, alpha)
  local br = math.floor(bg_int / 65536) % 256
  local bg = math.floor(bg_int / 256) % 256
  local bb = bg_int % 256
  local fr = math.floor(fg_int / 65536) % 256
  local fg = math.floor(fg_int / 256) % 256
  local fb = fg_int % 256
  local r = math.floor(br + (fr - br) * alpha + 0.5)
  local g = math.floor(bg + (fg - bg) * alpha + 0.5)
  local b = math.floor(bb + (fb - bb) * alpha + 0.5)
  return string.format("#%02x%02x%02x", r, g, b)
end

local function _clear_royal_aura()
  if _royal_aura_buf and vim.api.nvim_buf_is_valid(_royal_aura_buf) then
    pcall(vim.api.nvim_buf_clear_namespace, _royal_aura_buf, _royal_aura_ns, 0, -1)
  end
  _royal_aura_buf = nil
end

local function _refresh_royal_cursor_hl()
  local is_light = (vim.o.background == "light")
  local norm = vim.api.nvim_get_hl(0, { name = "Normal", link = false }) or {}
  local bg = norm.bg or (is_light and 0xf6f4ef or 0x16181d)
  local accent = nil
  for _, name in ipairs({ "Title", "MoreMsg", "Function", "Keyword", "Special", "Cursor" }) do
    local h = vim.api.nvim_get_hl(0, { name = name, link = false })
    if h and h.fg and h.fg ~= bg then
      accent = h.fg
      break
    end
  end
  local crest_fg = is_light and "#fbf9f5" or string.format("#%06x", bg)
  -- Populate all 3 signature preset cursor highlights (royal/ember/frost).
  for _, preset in pairs(_sig_vfx_presets) do
    local base_c = is_light and preset.base_light or preset.base_dark
    local c_hex = accent and _blend_hex(base_c, accent, 0.20) or string.format("#%06x", base_c)
    pcall(vim.api.nvim_set_hl, 0, preset.hl, {
      fg = crest_fg,
      bg = c_hex,
      bold = true,
      nocombine = true,
    })
  end
  -- Active aura rings follow the active signature preset (defaulting to royal).
  local active = _active_sig_vfx() or _sig_vfx_presets.royal
  local base_gold = is_light and active.base_light or active.base_dark
  local gold_hex = accent and _blend_hex(base_gold, accent, 0.20) or string.format("#%06x", base_gold)
  local gold_int = tonumber(gold_hex:sub(2), 16) or base_gold
  local core_bg = _blend_hex(bg, gold_int, is_light and 0.26 or 0.30)
  local inner_bg = _blend_hex(bg, gold_int, is_light and 0.16 or 0.20)
  local outer_bg = _blend_hex(bg, gold_int, is_light and 0.08 or 0.10)
  local crown_bg = _blend_hex(bg, gold_int, is_light and 0.10 or 0.13)
  pcall(vim.api.nvim_set_hl, 0, "MinimalCursorRoyalCore", { bg = core_bg, nocombine = false })
  pcall(vim.api.nvim_set_hl, 0, "MinimalCursorRoyalInner", { bg = inner_bg, nocombine = false })
  pcall(vim.api.nvim_set_hl, 0, "MinimalCursorRoyalOuter", { bg = outer_bg, nocombine = false })
  pcall(vim.api.nvim_set_hl, 0, "MinimalCursorRoyalCrown", { bg = crown_bg, nocombine = false })
end

local function _apply_royal_vfx(p)
  p = p or _G.minimal_prefs or {}
  local smooth = p.cursorSmoothness or "flowing"
  if p.reducedMotion == true or smooth == "instant" or p.cursorTrail == false then
    return
  end
  local preset = _active_sig_vfx(p)
  if preset then
    vim.g.neovide_cursor_vfx_mode = preset.vfx
    vim.g.neovide_cursor_vfx_opacity = preset.opacity
    vim.g.neovide_cursor_vfx_particle_density = preset.density
    vim.g.neovide_cursor_vfx_particle_lifetime = preset.lifetime
    vim.g.neovide_cursor_vfx_particle_speed = preset.speed
    vim.g.neovide_cursor_vfx_particle_curl = preset.curl
    vim.g.neovide_cursor_trail_size = 1.0
    vim.g.neovide_cursor_animation_length = 0.18
    vim.g.neovide_cursor_short_animation_length = 0.09
  else
    vim.g.neovide_cursor_vfx_mode = p.cursorVfxMode or ""
    vim.g.neovide_cursor_vfx_opacity = 200.0
    vim.g.neovide_cursor_vfx_particle_density = 7.0
    vim.g.neovide_cursor_vfx_particle_lifetime = 0.6
    vim.g.neovide_cursor_vfx_particle_speed = 10.0
    vim.g.neovide_cursor_vfx_particle_curl = 1.0
  end
end

local function _mark_utf8_cell(buf, row0, line, char_idx, hl)
  if char_idx < 0 then return end
  local ok_s, c_start = pcall(vim.str_byteindex, line, char_idx)
  if not ok_s or not c_start or c_start >= #line then return end
  local ok_e, c_end = pcall(vim.str_byteindex, line, char_idx + 1)
  local ce = (ok_e and c_end and c_end > c_start) and c_end or (c_start + 1)
  if ce > #line then ce = #line end
  pcall(vim.api.nvim_buf_set_extmark, buf, _royal_aura_ns, row0, c_start, {
    end_col = ce,
    hl_group = hl,
    priority = 95,
  })
end

local function _update_royal_aura()
  local p = _G.minimal_prefs
  if not _active_sig_vfx(p) then
    _clear_royal_aura()
    return
  end
  if _G.active_menu_close_fn ~= nil then
    _clear_royal_aura()
    return
  end
  local win = vim.api.nvim_get_current_win()
  if not win or not vim.api.nvim_win_is_valid(win) then
    _clear_royal_aura()
    return
  end
  local cfg = vim.api.nvim_win_get_config(win)
  if cfg and (cfg.relative or "") ~= "" then
    _clear_royal_aura()
    return
  end
  local buf = vim.api.nvim_win_get_buf(win)
  if not buf or not vim.api.nvim_buf_is_valid(buf) then
    _clear_royal_aura()
    return
  end
  local bt = vim.bo[buf].buftype
  local ft = vim.bo[buf].filetype
  if
    bt ~= ""
    or ft == "NvimTree"
    or ft == "minimal_home"
    or ft == "color-picker"
    or vim.b[buf].is_homescreen
    or vim.b[buf].is_picker
    or vim.b[buf].is_renaming
  then
    _clear_royal_aura()
    return
  end
  local m = vim.fn.mode()
  if m:match("[vVsS\22\19]") then
    _clear_royal_aura()
    return
  end
  if _royal_aura_buf and _royal_aura_buf ~= buf and vim.api.nvim_buf_is_valid(_royal_aura_buf) then
    pcall(vim.api.nvim_buf_clear_namespace, _royal_aura_buf, _royal_aura_ns, 0, -1)
  end
  pcall(vim.api.nvim_buf_clear_namespace, buf, _royal_aura_ns, 0, -1)
  _royal_aura_buf = buf

  local cur = vim.api.nvim_win_get_cursor(win)
  local row0 = cur[1] - 1
  local col = cur[2]
  local total_lines = vim.api.nvim_buf_line_count(buf)
  local line = vim.api.nvim_buf_get_lines(buf, row0, row0 + 1, false)[1] or ""
  local virtcol = vim.fn.virtcol(".") - 1
  if #line > 0 then
    local core_byte = math.min(col, #line - 1)
    local ok_idx, cidx = pcall(vim.str_utfindex, line, core_byte)
    if ok_idx and cidx then
      -- 5-point horizontal wings: center core + ±1 velvet + ±2 champagne shimmer
      _mark_utf8_cell(buf, row0, line, cidx, "MinimalCursorRoyalCore")
      _mark_utf8_cell(buf, row0, line, cidx - 1, "MinimalCursorRoyalInner")
      _mark_utf8_cell(buf, row0, line, cidx + 1, "MinimalCursorRoyalInner")
      _mark_utf8_cell(buf, row0, line, cidx - 2, "MinimalCursorRoyalOuter")
      _mark_utf8_cell(buf, row0, line, cidx + 2, "MinimalCursorRoyalOuter")
    end
  end
  -- Vertical diamond crown points (row - 1 and row + 1 aligned at cursor column)
  for _, nr in ipairs({ row0 - 1, row0 + 1 }) do
    if nr >= 0 and nr < total_lines then
      local nline = vim.api.nvim_buf_get_lines(buf, nr, nr + 1, false)[1] or ""
      if #nline > 0 then
        local ok_i, nidx = pcall(vim.str_utfindex, nline, math.min(virtcol, #nline - 1))
        if ok_i and nidx and virtcol < vim.fn.strdisplaywidth(nline) then
          _mark_utf8_cell(buf, nr, nline, nidx, "MinimalCursorRoyalCrown")
        end
      end
    end
  end
end

_G.refresh_royal_cursor_hl = _refresh_royal_cursor_hl
_G.update_royal_aura = _update_royal_aura
_refresh_royal_cursor_hl()

safe_autocmd({ "CursorMoved", "CursorMovedI", "ModeChanged", "BufEnter", "WinEnter", "InsertEnter", "InsertLeave" }, {
  pattern = "*",
  callback = function()
    _update_royal_aura()
  end,
})
safe_autocmd("WinLeave", {
  pattern = "*",
  callback = function()
    _clear_royal_aura()
  end,
})
safe_autocmd("ColorScheme", {
  pattern = "*",
  callback = function()
    vim.schedule(function()
      _refresh_royal_cursor_hl()
      _update_royal_aura()
    end)
  end,
})

-- Terminal-mode part of guicursor taken from the user's default cursor so an
-- invisible picker/homescreen cursor never hides the terminal cursor.
local function _term_guicursor_entry()
  local def = _G.get_default_guicursor and _G.get_default_guicursor() or nil
  if type(def) == "string" then
    local t = def:match("(t:[^,]*)")
    if t and t ~= "" then
      return t
    end
  end
  return "t:ver25-blinkoff0"
end

_G.set_picker_cursor = function(hl_group)
  pcall(function()
    local hl = hl_group or "MenuCursorHidden"
    local is_light = (vim.o.background == "light")
    local norm_hl = vim.api.nvim_get_hl(0, { name = "Normal", link = false })
    local norm_bg = (norm_hl and norm_hl.bg) and string.format("#%06x", norm_hl.bg) or (is_light and "#f6f4ef" or "#1e222a")
    local float_hl = vim.api.nvim_get_hl(0, { name = "NormalFloat", link = false })
    local float_bg = (float_hl and float_hl.bg) and string.format("#%06x", float_hl.bg) or (is_light and "#f0ede6" or "#1e222a")
    local vis_hl = vim.api.nvim_get_hl(0, { name = "Visual", link = false })
    local vis_bg = (vis_hl and vis_hl.bg) and string.format("#%06x", vis_hl.bg) or (is_light and "#dce4f0" or "#2d3545")
    -- Menus, sidebar, pickers, and homescreen all draw their own selection bar/row.
    -- Hide the real cursor consistently so only that selection indicator shows.
    -- blend=100 alone still shows a block in Neovide, so fg/bg must match the row bg.
    if hl == "FolderCursorHidden" then
      vim.api.nvim_set_hl(0, "FolderCursorHidden", { blend = 100, nocombine = true, fg = float_bg, bg = float_bg })
    elseif hl == "HomescreenCursorHidden" then
      local sel_hl = vim.api.nvim_get_hl(0, { name = "MinimalHomeSelBg", link = false })
      local h_bg = (sel_hl and sel_hl.bg) and string.format("#%06x", sel_hl.bg) or norm_bg
      vim.api.nvim_set_hl(0, "HomescreenCursorHidden", { blend = 100, nocombine = true, fg = h_bg, bg = h_bg })
    elseif hl == "SidebarCursorHidden" then
      local nt_cl = vim.api.nvim_get_hl(0, { name = "NvimTreeCursorLine", link = false })
      local sb_bg = (nt_cl and nt_cl.bg) and string.format("#%06x", nt_cl.bg) or _G._sidebar_sel_bg_focused or vis_bg
      vim.api.nvim_set_hl(0, "SidebarCursorHidden", { blend = 100, nocombine = true, fg = sb_bg, bg = sb_bg })
      vim.api.nvim_set_hl(0, "CursorHidden", { blend = 100, nocombine = true, fg = sb_bg, bg = sb_bg })
    else
      vim.api.nvim_set_hl(0, "MenuCursorHidden", { blend = 100, nocombine = true, fg = float_bg, bg = float_bg })
    end
    -- Hide the cursor in editor/picker modes but keep terminal mode visible.
    vim.opt.guicursor = "n-v-c-sm-i-ci-ve-r-cr-o:hor1-blinkoff0-" .. hl .. "," .. _term_guicursor_entry()
  end)
end

-- Hide the top tabline when on the homescreen (no listed file tabs) or in
-- Zen/Focus mode so BufferLineFill/TabLineFill never paints an empty bar on top.
_G.sync_top_tabline = function()
  local p = _G.minimal_prefs or _G.minimal_default_prefs or {}
  local focus_on = ((_G._minimal_focus and _G._minimal_focus.active == true) or p.focusMode == true)
  local zen_on = (_G.is_zen_active == true)
  if p.showTopTabBar == false or focus_on or zen_on then
    vim.opt_global.showtabline = 0
    vim.opt.showtabline = 0
    return
  end
  local cb = vim.api.nvim_get_current_buf()
  local cft = (cb and vim.api.nvim_buf_is_valid(cb)) and vim.bo[cb].filetype or ""
  local on_home = (cb and vim.api.nvim_buf_is_valid(cb)) and (cft == "minimal_home" or vim.b[cb].is_homescreen == true)
  local listed = _G.get_listed_editor_bufs and _G.get_listed_editor_bufs() or {}
  local has_untitled = false
  if #listed == 0 then
    for _, b in ipairs(vim.api.nvim_list_bufs()) do
      if vim.api.nvim_buf_is_valid(b) and vim.bo[b].buflisted and vim.bo[b].buftype == "" then
        local ft_b = vim.bo[b].filetype
        local nm_b = vim.api.nvim_buf_get_name(b)
        if ft_b ~= "NvimTree" and ft_b ~= "minimal_home" and not vim.b[b].is_homescreen and not vim.b[b].is_picker and nm_b ~= "minimal" then
          has_untitled = true
          break
        end
      end
    end
  end
  -- Single-Tab Zen Rule: hide the tabline on the homescreen or when only 1 file is open
  local target = (on_home or #listed <= 1) and 0 or 2
  vim.opt_global.showtabline = target
  vim.opt.showtabline = target
end

_G.restore_picker_cursor = function()
  if _G.active_menu_close_fn ~= nil then return end
  local cb = vim.api.nvim_get_current_buf()
  if cb and vim.api.nvim_buf_is_valid(cb) then
    local ft = vim.bo[cb].filetype
    if ft == "minimal_home" or vim.b[cb].is_homescreen then
      _G.set_picker_cursor("HomescreenCursorHidden")
      return
    elseif ft == "NvimTree" and _G.hide_sidebar_cursor then
      _G.hide_sidebar_cursor()
      return
    end
  end
  pcall(function()
    vim.opt.guicursor = _G.get_default_guicursor()
  end)
end

_G.register_active_menu = function(close_fn, current_win)
  local prev = _G.active_menu_close_fn
  -- Set the incoming menu BEFORE closing the previous one so the old menu's
  -- cleanup sees a replacement is active and won't reset cursor/mode.
  _G.active_menu_close_fn = close_fn
  if prev and prev ~= close_fn then
    pcall(prev)
  end
  for _, w in ipairs(vim.api.nvim_list_wins()) do
    if vim.api.nvim_win_is_valid(w) and w ~= current_win and w ~= spotlight_dim_win then
      local cfg = vim.api.nvim_win_get_config(w)
      if cfg.relative ~= "" then
        local b = vim.api.nvim_win_get_buf(w)
        if vim.b[b].is_picker or vim.bo[b].buftype == "nofile" then
          pcall(vim.api.nvim_win_close, w, true)
        end
      end
    end
  end
  -- Restore focus to the newly opened menu window in case prev() jumped back to ed
  _G.active_menu_close_fn = close_fn
  if current_win and vim.api.nvim_win_is_valid(current_win) then
    pcall(vim.api.nvim_set_current_win, current_win)
    pcall(vim.cmd, "stopinsert")
  end
  _G.set_picker_cursor()
  show_spotlight_dimmer(current_win)
end

_G.clear_active_menu = function(caller_fn)
  if caller_fn and _G.active_menu_close_fn and _G.active_menu_close_fn ~= caller_fn then
    return
  end
  _G.active_menu_close_fn = nil
  _G.restore_picker_cursor()
  hide_spotlight_dimmer()
end

local is_win = _parity_is_win
local strength = (_G.minimal_prefs and _G.minimal_prefs.cursorSmoothness) or nil
_G.apply_neovide_instant_settings = function()
  if not vim.g.neovide then return end
  local p = _G.minimal_prefs or {}
  local cursor_smooth = p.cursorSmoothness or "flowing"
  -- In Neovide the main window background gets `neovide_opacity`, while floating
  -- windows render at (1 - winblend) alpha. When the window is translucent,
  -- opaque floats show up as a solid slab over the blurred editor; making the
  -- float background fully transparent keeps only border + content visible.
  do
    local wb = (_G.minimal_float_winblend and _G.minimal_float_winblend()) or 14
    pcall(function() vim.o.winblend = wb end)
    pcall(function() vim.o.pumblend = wb end)
  end
  -- Keep GPU cursor glide & trail enabled across all panes and splits.
  local op = 1.0
  if p and p.neovideOpacity then
    op = math.max(0.3, math.min(1.0, tonumber(p.neovideOpacity) or 1.0))
  end
  if not is_win or op < 0.999 then
    vim.g.neovide_opacity = op
  end
  vim.g.neovide_window_blurred = (op < 0.999)
  -- Real GPU floating drop-shadow & frosted glass blur with sharp corners
  -- on every borderless panel and menu (suggestions, Ctrl+., hover, palettes, settings).
  vim.g.neovide_floating_shadow = true
  vim.g.neovide_floating_z_height = 20
  vim.g.neovide_light_angle_degrees = 45
  vim.g.neovide_light_radius = 12
  vim.g.neovide_floating_blur_amount_x = 6.0
  vim.g.neovide_floating_blur_amount_y = 6.0
  vim.g.neovide_floating_corner_radius = 0.0
  pcall(function() vim.o.pumblend = 18 end)

  -- Reduced motion / instant mode: disable all cursor animation and VFX
  if p.reducedMotion == true or cursor_smooth == "instant" then
    vim.g.neovide_cursor_animation_length = 0
    vim.g.neovide_cursor_short_animation_length = 0
    vim.g.neovide_cursor_trail_size = 0
    vim.g.neovide_cursor_vfx_mode = ""
    vim.g.neovide_cursor_animate_in_insert_mode = false
    vim.g.neovide_cursor_animate_command_line = false
    vim.g.neovide_position_animation_length = 0
    vim.g.neovide_hide_mouse_when_typing = false
  else
    -- Smooth, visibly noticeable GPU cursor glide & flowing comet tail on all
    -- cursor movements (normal, insert, arrows, jumps, command line, splits).
    local c_subtle = (cursor_smooth == "subtle")
    vim.g.neovide_cursor_animation_length = c_subtle and 0.11 or 0.18
    vim.g.neovide_cursor_short_animation_length = c_subtle and 0.05 or 0.09
    vim.g.neovide_cursor_trail_size = (p.cursorTrail == false) and 0 or (c_subtle and 0.65 or 1.0)
    vim.g.neovide_cursor_animate_in_insert_mode = true
    vim.g.neovide_cursor_animate_command_line = true
    vim.g.neovide_cursor_vfx_mode = (p.cursorTrail == false) and "" or (p.cursorVfxMode or "")
    vim.g.neovide_cursor_antialiasing = true
    vim.g.neovide_cursor_smooth_blink = true
    pcall(_apply_royal_vfx, p)

    -- Viewport position animation (scroll glide); keep 0 until boot/reload layout settles
    -- so NvimTree/tabline/terminal opening never slides the editor across the screen.
    if vim.g._minimal_boot_settled then
      vim.g.neovide_position_animation_length = is_win and 0 or (c_subtle and 0.04 or 0.06)
    else
      vim.g.neovide_position_animation_length = 0
    end
    vim.g.neovide_hide_mouse_when_typing = false
  end

  -- Scroll animation is input decoupling, not cosmetic motion: with length 0
  -- every wheel tick forces a full nvim redraw before the next tick is even
  -- read, so touchpad floods queue up hundreds of ms behind (heavy, laggy
  -- scrolling). Keep a short glide at every strength; only Reduced Motion /
  -- Smooth Motion off may zero it. far_lines huge at instant so flings
  -- always take the animated (decoupled) path instead of far-jump redraws.
  if p.reducedMotion == true then
    vim.g.neovide_scroll_animation_length = 0
    vim.g.neovide_scroll_animation_far_lines = 0
  elseif cursor_smooth == "instant" then
    vim.g.neovide_scroll_animation_length = 0.045
    vim.g.neovide_scroll_animation_far_lines = 100000
  elseif cursor_smooth == "subtle" then
    vim.g.neovide_scroll_animation_length = 0.055
    vim.g.neovide_scroll_animation_far_lines = 30
  else
    vim.g.neovide_scroll_animation_length = 0.085
    vim.g.neovide_scroll_animation_far_lines = is_win and 30 or 120
  end
end

if vim.g.neovide then
  local _last_neovide_applied_at = 0
  local function apply_neovide_once_debounced()
    local now = (vim.uv or vim.loop).now()
    if (now - _last_neovide_applied_at) < 250 then return end
    _last_neovide_applied_at = now
    pcall(_G.apply_neovide_instant_settings)
  end
  safe_autocmd({ "WinEnter", "WinClosed" }, {
    callback = apply_neovide_once_debounced,
  })
  _G.apply_neovide_instant_settings()
  vim.g.neovide_padding_top = 8
  vim.g.neovide_padding_bottom = 2
  vim.g.neovide_padding_left = 10
  vim.g.neovide_padding_right = 10

  -- Remember window position
  vim.g.neovide_remember_window_size = true

  -- Windows: keep the GUI responsive. Long cursor/position animations and
  -- blur/transparency are markedly more expensive on Win32/D3D than on Wayland.
  if is_win then
    vim.g.neovide_cursor_animation_length = math.min(tonumber(vim.g.neovide_cursor_animation_length) or 0.12, 0.12)
    vim.g.neovide_scroll_animation_far_lines = math.min(tonumber(vim.g.neovide_scroll_animation_far_lines) or 30, 30)
  end
end

pcall(_G.apply_minimal_prefs)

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
_G.set_vim_mode = _ui_state_mod.set_vim_mode or function() end
_G.toggle_vim_mode = _ui_state_mod.toggle_vim_mode or function() end
-- Lazy homescreen entry points so :Home/:Minimal/<C-M-h> work at boot without
-- eagerly parsing minimal_homescreen/minimal_panels/minimal_terminal when opening files.
local function _open_homescreen_safe()
  local ok, hs = pcall(require, "minimal_homescreen")
  if ok and hs and hs.open_homescreen then
    pcall(hs.open_homescreen)
  else
    pcall(vim.notify, "Homescreen module failed to load", vim.log.levels.WARN)
  end
end
vim.api.nvim_create_user_command("Minimal", _open_homescreen_safe, {})
vim.api.nvim_create_user_command("Home", _open_homescreen_safe, {})
vim.keymap.set({ "n", "i", "v", "s" }, "<C-M-h>", _open_homescreen_safe, { desc = "Go to Minimal Homescreen" })

local M = {}
pcall(function()
  local folding = require("minimal_folding")
  _G.save_fold_view = folding.save_fold_view
  _G.capture_closed_folds = folding.capture_closed_folds
  _G.sync_window_editor_options = folding.sync_window_editor_options
end)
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
  _G.sync_top_tabline()
  local term_open = false
  if _G.get_term_win then
    local tw = _G.get_term_win()
    term_open = (tw ~= nil and vim.api.nvim_win_is_valid(tw))
  end
  local ls = (p.showStatusBar == false) and 0 or 2
  if term_open then ls = 0 end
  if p.focusMode == true and not term_open then ls = 2 end
  if _G._minimal_stopwatch and _G._minimal_stopwatch.running == true and not term_open then ls = 2 end
  vim.opt_global.laststatus = ls
  vim.opt.laststatus = ls
  _G.sync_top_tabline()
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
  -- Set the backdrop color here too: apply_menu_theme_highlights may not
  -- run again after boot, leaving SpotlightBackdrop undefined (= no dim).
  pcall(vim.api.nvim_set_hl, 0, "SpotlightBackdrop", { bg = (vim.o.background == "light") and "#7d8aa0" or "#000000" })
  if _G.minimal_last_oled ~= nil then
    if (_G.minimal_last_oled ~= (p.oledBlack == true)) then
      local ok_th, th = pcall(require, "minimal_themes")
      local te = (ok_th and th.ThemeEngine) or _G.ThemeEngine
      if te and te.apply_theme then
        local t = (te.get_active_theme and te.get_active_theme()) or p.colorTheme or vim.g.colors_name or "nocturne"
        pcall(te.apply_theme, t)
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
  -- High contrast: re-apply theme on toggle, then boost fg/bg contrast.
  if _G.minimal_last_highcontrast ~= nil then
    if (_G.minimal_last_highcontrast ~= (p.highContrast == true)) then
      local ok_th, th = pcall(require, "minimal_themes")
      local te = (ok_th and th.ThemeEngine) or _G.ThemeEngine
      if te and te.apply_theme then
        local t = (te.get_active_theme and te.get_active_theme()) or p.colorTheme or vim.g.colors_name or "nocturne"
        pcall(te.apply_theme, t)
      end
    end
  end
  _G.minimal_last_highcontrast = (p.highContrast == true)
  if p.highContrast == true then
    local hc_bg = (vim.o.background == "light") and "#ffffff" or "#000000"
    local hc_fg = (vim.o.background == "light") and "#000000" or "#ffffff"
    pcall(vim.api.nvim_set_hl, 0, "Normal", { fg = hc_fg, bg = hc_bg })
    pcall(vim.api.nvim_set_hl, 0, "NormalNC", { fg = hc_fg, bg = hc_bg })
    pcall(vim.api.nvim_set_hl, 0, "LineNr", { fg = hc_fg })
    pcall(vim.api.nvim_set_hl, 0, "CursorLineNr", { fg = hc_fg, bold = true })
    pcall(vim.api.nvim_set_hl, 0, "WinSeparator", { fg = hc_fg })
    pcall(vim.api.nvim_set_hl, 0, "SignColumn", { bg = hc_bg })
    pcall(vim.api.nvim_set_hl, 0, "EndOfBuffer", { bg = hc_bg })
  end
  -- Highlighted comments: instant snapshot/restore + lazy viewport cards/bars/pills.
  if _G.apply_highlighted_comments_highlights then
    pcall(_G.apply_highlighted_comments_highlights)
  end
  if _G.active_menu_close_fn == nil and _G.restore_picker_cursor then
    pcall(_G.restore_picker_cursor)
  end

  vim.opt_global.listchars = { tab = "→ ", trail = "·", nbsp = "␣", space = "·", extends = "›", precedes = "‹" }

  vim.opt_global.confirm = false
  vim.opt_global.autoindent = (p.autoIndent ~= false)
  vim.opt_global.smoothscroll = (p.smoothScroll ~= false)
  _G.minimal_autosave_enabled = (p.autoSave ~= "off")

  -- Neovide font ligatures preference (main parity; was dead in backup)
  if vim.g.neovide then
    pcall(function()
      if p.fontLigatures == false then
        vim.g.neovide_font_features = {}
      else
        vim.g.neovide_font_features = { "liga", "calt" }
      end
    end)
    if _G.apply_neovide_instant_settings then
      pcall(_G.apply_neovide_instant_settings)
    end
  end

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
      local ig = (p.indentGuides or "off")
      pcall(ibl.update, { enabled = (ig ~= "off") })
    end
  end
  if _G.apply_terminal_ansi_colors then pcall(_G.apply_terminal_ansi_colors) end
  pcall(function() require("minimal_diagnostics").apply_config() end)
  pcall(function()
    if package.loaded["vim.lsp"] and vim.lsp.inlay_hint and vim.lsp.inlay_hint.enable then
      local want_ih = (p.inlayHints == true)
      for _, b in ipairs(vim.api.nvim_list_bufs()) do
        if vim.api.nvim_buf_is_valid(b) and vim.bo[b].buftype == "" then
          pcall(vim.lsp.inlay_hint.enable, want_ih, { bufnr = b })
        end
      end
    end
  end)
  if opts.apply_font then
    local _okf, _ft = pcall(require, "minimal_themes")
    if _okf and _ft.FontEngine and _ft.FontEngine.apply_config then
      _ft.FontEngine.apply_config(_ft.FontEngine.get_config())
    end
  end
  if opts.apply_explorer then
    pcall(function()
      local _okc, _chi = pcall(require, "minimal_chrome")
      if _okc and _chi.apply_explorer_prefs then _chi.apply_explorer_prefs() end
    end)
  end
  if _G.apply_focus_mode then pcall(_G.apply_focus_mode, p.focusMode) end
  do
    local ok_ch, ch = pcall(require, "minimal_chrome")
    if ok_ch and ch.restore_stopwatch_state then pcall(ch.restore_stopwatch_state) end
  end
  if _G.apply_spell_highlights then pcall(_G.apply_spell_highlights) end
  -- LIVE spell (spellCheck) + cursorStyle/terminal blink + statusline in place
  pcall(function() local _u = require("minimal_ui_state"); if _u and _u.apply_spell_windows then _u.apply_spell_windows() end end)
  pcall(_refresh_royal_cursor_hl)
  pcall(_apply_royal_vfx, p)
  pcall(function() local _pr = require("minimal_prefs"); if _pr and _pr.get_default_guicursor then vim.opt.guicursor = _pr.get_default_guicursor() end end)
  pcall(_update_royal_aura)
  pcall(function()
    if _G.minimal_polish then
      if _G.minimal_polish.update_scope_glow then _G.minimal_polish.update_scope_glow() end
      if _G.minimal_polish.update_scrollbar then _G.minimal_polish.update_scrollbar() end
    end
  end)
  do
    local wb = (_G.minimal_float_winblend and _G.minimal_float_winblend()) or 14
    pcall(function() vim.o.winblend = wb end)
    pcall(function() vim.o.pumblend = wb end)
  end
  pcall(vim.cmd, "redrawstatus")
  pcall(vim.cmd, "redrawtabline")
end

-- Boot after paint (load LSP, chrome, etc.)
local function bootstrap_after_paint()
  pcall(_G.apply_minimal_prefs)
  if _G.apply_minimal_diagnostic_config then pcall(_G.apply_minimal_diagnostic_config) end
  if _G.apply_terminal_ansi_colors then pcall(_G.apply_terminal_ansi_colors) end
  pcall(function() require("minimal_diagnostics").apply_config() end)
  pcall(function()
    local prefs_now = require("minimal_prefs").prefs or {}
    if package.loaded["vim.lsp"] and vim.lsp.inlay_hint and vim.lsp.inlay_hint.enable then
      local want_ih = (prefs_now.inlayHints == true)
      for _, b in ipairs(vim.api.nvim_list_bufs()) do
        if vim.api.nvim_buf_is_valid(b) and vim.bo[b].buftype == "" then
          pcall(vim.lsp.inlay_hint.enable, want_ih, { bufnr = b })
        end
      end
    end
  end)

  local is_win = (vim.fn.has("win32") == 1)
  safe_autocmd({ "UIEnter", "InsertEnter" }, {
    once = true,
    callback = function(ev)
      local rt = package.loaded["minimal_runtime"]
      local already_booted = (type(rt) == "table" and rt._booted == true)
      if vim.v.vim_did_enter == 0 then
        vim.defer_fn(require("minimal_lsp").bootstrap_once, 25)
        if not already_booted then
          vim.defer_fn(function() if minimal_chrome.ensure_ui_chrome then minimal_chrome.ensure_ui_chrome() end end, 50)
          vim.defer_fn(function() if minimal_chrome.init then minimal_chrome.init() end end, 100)
        end
      elseif ev.event == "InsertEnter" or is_win then
        vim.schedule(require("minimal_lsp").bootstrap_once)
        if not already_booted then
          vim.schedule(function() if minimal_chrome.ensure_ui_chrome then minimal_chrome.ensure_ui_chrome() end end)
          vim.schedule(function() if minimal_chrome.init then minimal_chrome.init() end end)
        end
      else
        require("minimal_lsp").bootstrap_once()
        if not already_booted then
          if minimal_chrome.ensure_ui_chrome then minimal_chrome.ensure_ui_chrome() end
          if minimal_chrome.init then minimal_chrome.init() end
        end
      end
    end,
  })

  -- Clear stale fold state
  safe_autocmd({ "BufDelete", "BufWipeout" }, {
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
  safe_autocmd("BufDelete", {
    callback = function(ev)
      local p = _G.minimal_prefs or _G.minimal_default_prefs or {}
      if p.closeEmptyTabs == false or vim.g._minimal_suppress_close_empty then return end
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

-- Lazy Markdown suite + file watcher: register at load time (main parity).
-- They lived inside bootstrap_after_paint (UIEnter-gated), so the Markdown
-- hook could miss the first file opened before UIEnter and headless/server
-- instances never got CursorHold/FileChangedShell handling at all.
safe_autocmd("FileType", {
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
do
  local is_win_fw = (vim.fn.has("win32") == 1)
  safe_autocmd(is_win_fw and { "FocusGained", "BufEnter" } or { "FocusGained", "BufEnter", "CursorHold" }, {
    callback = function()
      if vim.fn.getcmdwintype() == "" then vim.cmd("checktime") end
    end,
  })
end
safe_autocmd("FileChangedShell", {
  callback = function(args)
    local buf = args.buf
    if buf and vim.api.nvim_buf_is_valid(buf) and vim.bo[buf].modified then
      vim.v.fcs_choice = ""
      vim.notify("File changed on disk", vim.log.levels.WARN)
    else
      vim.v.fcs_choice = "reload"
    end
  end,
})

safe_autocmd("UIEnter", { once = true, callback = bootstrap_after_paint })

-- One-click update
local minimal_paths = function()
  local is_win = (vim.fn.has("win32") == 1)
  local mr = vim.env.MINIMAL_ROOT
  local repo_dir, cfg_dir, site_dir, assets_dir, luac_dir, is_bundle
  local appname = (vim.env.NVIM_APPNAME and vim.env.NVIM_APPNAME ~= "") and vim.env.NVIM_APPNAME or "minimal"
  if mr and mr ~= "" and vim.fn.isdirectory(mr .. "/.git") == 1 then
    repo_dir = mr
    cfg_dir = mr .. "/config"
    if vim.fn.isdirectory(mr .. "/site") == 1 then
      site_dir = mr .. "/site"
    else
      site_dir = vim.fn.stdpath("data") .. "/site"
    end
    assets_dir = mr .. "/assets"
    luac_dir = vim.fn.stdpath("cache") .. "/luac"
    is_bundle = false
  else
    repo_dir = ""
    if is_win then
      cfg_dir = vim.fn.stdpath("config")
      local win_data_site = vim.fn.stdpath("data") .. "\\site"
      local win_gui_site = ((vim.env.LOCALAPPDATA or vim.fn.expand("~")) .. "\\minimal-gui\\site")
      if vim.fn.isdirectory(win_data_site .. "\\pack") == 1 then
        site_dir = win_data_site
      elseif vim.fn.isdirectory(win_gui_site) == 1 then
        site_dir = win_gui_site
      else
        site_dir = win_data_site
      end
      assets_dir = vim.fn.stdpath("data") .. "\\minimal-assets"
      local win_repo = vim.fn.stdpath("data") .. "\\repo"
      if vim.fn.isdirectory(win_repo .. "\\.git") == 1 then
        repo_dir = win_repo
        is_bundle = false
      else
        is_bundle = true
      end
      luac_dir = vim.fn.stdpath("cache") .. "\\luac"
    else
      cfg_dir = vim.fn.stdpath("config")
      -- Resolve the plugin site the same way init.lua does (it may live in the
      -- GUI bundle, not under stdpath("data")). Otherwise :MinimalCheck and
      -- :MinimalUpdate look in the wrong place and report every plugin missing.
      local data_site = vim.fn.stdpath("data") .. "/site"
      local gui_site = vim.fn.expand("~/.local/share/minimal-gui/site")
      if vim.fn.isdirectory(data_site .. "/pack") == 1 then
        site_dir = data_site
      elseif vim.fn.isdirectory(gui_site) == 1 then
        site_dir = gui_site
      else
        site_dir = data_site
      end
      assets_dir = vim.fn.stdpath("data") .. "/minimal-assets"
      luac_dir = vim.fn.stdpath("cache") .. "/luac"
      is_bundle = true
    end
  end
  return { is_bundle = is_bundle, repo_dir = repo_dir, cfg_dir = cfg_dir, site_dir = site_dir, assets_dir = assets_dir, luac_dir = luac_dir }
end

M.run_minimal_update = function()
  if _G._minimal_updating then
    vim.notify("Update already running", vim.log.levels.INFO)
    return
  end
  local paths = minimal_paths()
  local is_win = (vim.fn.has("win32") == 1)
  if is_win then
    if vim.fn.executable("pwsh") == 0 and vim.fn.executable("powershell") == 0 then
      vim.notify("Need PowerShell to update", vim.log.levels.ERROR)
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
    MINIMAL_BUNDLE_CFG = (vim.env.MINIMAL_ROOT and vim.env.MINIMAL_ROOT ~= "" and vim.fn.isdirectory(vim.env.MINIMAL_ROOT .. "/config/lua") == 1) and (vim.env.MINIMAL_ROOT .. "/config") or "",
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
  $rem = 'origin'
  foreach ($cand in @('upstream', 'origin')) {
    $u = (& git -C $repo remote get-url $cand 2>$null)
    if ($u -and ($u -match 'utkarshIsAProgrammer/minimal')) { $rem = $cand; break }
  }
  & git -C $repo fetch --depth 1 $rem main --quiet 2>$null
  & git -C $repo reset --hard "$rem/main" --quiet 2>$null
  $ErrorActionPreference = $prev
  Copy-Item -Path (Join-Path $repo 'config\*') -Destination $cfg -Recurse -Force
  if ($env:MINIMAL_BUNDLE_CFG -and (Test-Path $env:MINIMAL_BUNDLE_CFG) -and ($env:MINIMAL_BUNDLE_CFG -ne $cfg)) {
    Copy-Item -Path (Join-Path $repo 'config\*') -Destination $env:MINIMAL_BUNDLE_CFG -Recurse -Force
  }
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
    if ($env:MINIMAL_BUNDLE_CFG -and (Test-Path $env:MINIMAL_BUNDLE_CFG) -and ($env:MINIMAL_BUNDLE_CFG -ne $cfg)) {
      Copy-Item -Path (Join-Path $src.FullName 'config\*') -Destination $env:MINIMAL_BUNDLE_CFG -Recurse -Force
    }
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
  REMOTE="origin"
  for cand in upstream origin; do
    u="$(git -C "$MINIMAL_REPO_DIR" remote get-url "$cand" 2>/dev/null || true)"
    case "$u" in
      *utkarshIsAProgrammer/minimal*)
        REMOTE="$cand"
        break
        ;;
    esac
  done
  git -C "$MINIMAL_REPO_DIR" fetch --depth 1 "$REMOTE" main --quiet
  git -C "$MINIMAL_REPO_DIR" reset --hard "$REMOTE/main" --quiet
  cp -rf "$MINIMAL_REPO_DIR/config/." "$MINIMAL_TARGET_CFG/"
  if [ -n "${MINIMAL_BUNDLE_CFG:-}" ] && [ "$MINIMAL_BUNDLE_CFG" != "$MINIMAL_TARGET_CFG" ]; then
    mkdir -p "$MINIMAL_BUNDLE_CFG"
    cp -rf "$MINIMAL_REPO_DIR/config/." "$MINIMAL_BUNDLE_CFG/"
  fi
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
  if [ -n "${MINIMAL_BUNDLE_CFG:-}" ] && [ "$MINIMAL_BUNDLE_CFG" != "$MINIMAL_TARGET_CFG" ]; then
    mkdir -p "$MINIMAL_BUNDLE_CFG"
    cp -rf "$TMP/src/config/." "$MINIMAL_BUNDLE_CFG/"
  fi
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
_G.run_minimal_update = M.run_minimal_update
vim.api.nvim_create_user_command("MinimalUpdate", function() _G.run_minimal_update() end, { desc = "Update Minimal config and plugins from GitHub" })

-- Health check (parity with main bundle: :MinimalCheck / :MinimalDoctor)
_G.run_minimal_check = function()
  local paths = minimal_paths()
  local start_dir = paths.site_dir .. "/pack/plugins/start"
  local opt_dir = paths.site_dir .. "/pack/plugins/opt"
  local expected = {
    "bufferline.nvim", "nvim-tree.lua", "nvim-web-devicons", "cmp-buffer", "cmp_luasnip",
    "cmp-nvim-lsp", "cmp-nvim-lua", "cmp-path", "color-picker.nvim", "conform.nvim",
    "emmet-vim", "friendly-snippets", "indent-blankline.nvim", "LuaSnip",
    "multiple-cursors.nvim", "nvim-autopairs", "nvim-cmp", "nvim-colorizer.lua",
    "nvim-lspconfig", "nvim-treesitter", "gitsigns.nvim", "rainbow-delimiters.nvim",
    "lazydev.nvim", "nvim-lint", "ts-comments.nvim", "nvim-ts-autotag",
    "nvim-dap", "nvim-dap-ui", "nvim-nio", "nvim-jdtls",
  }
  local missing = {}
  for _, pname in ipairs(expected) do
    if vim.fn.isdirectory(start_dir .. "/" .. pname) == 0 and vim.fn.isdirectory(opt_dir .. "/" .. pname) == 0 then
      table.insert(missing, "plugin: " .. pname)
    end
  end
  local lsps = { "pyright-langserver", "typescript-language-server", "lua-language-server", "gopls", "rust-analyzer", "vscode-json-language-server", "yaml-language-server", "vscode-html-language-server", "vscode-css-language-server" }
  for _, l in ipairs(lsps) do
    if vim.fn.executable(l) == 0 then table.insert(missing, "lsp: " .. l) end
  end
  local fmts = { "prettier", "stylua", "shfmt", "goimports" }
  for _, f in ipairs(fmts) do
    if vim.fn.executable(f) == 0 then table.insert(missing, "formatter: " .. f) end
  end
  if #missing == 0 then
    vim.notify("Minimal Check: all components present", vim.log.levels.INFO)
  else
    vim.notify("Minimal Check: " .. #missing .. " missing:\n" .. table.concat(missing, "\n"), vim.log.levels.WARN)
  end
end
vim.api.nvim_create_user_command("MinimalCheck", function() _G.run_minimal_check() end, {})
vim.api.nvim_create_user_command("MinimalDoctor", function() _G.run_minimal_check() end, {})

-- Ripgrep-backed project grep -> quickfix (parity with main: :Grep)
_G.run_project_grep = _G.run_project_grep or function(q)
  local pickers = require("minimal_pickers")
  if pickers.run_project_grep then return pickers.run_project_grep(q) end
  local function start_grep(query)
    if not query or query == "" then return end
    vim.fn.setqflist({}, " ")
    vim.fn.jobstart({ "rg", "--vimgrep", "--smart-case", query }, {
      stdout_buffered = true,
      on_stdout = function(_, data)
        if not data then return end
        local items = {}
        for _, line in ipairs(data) do
          local f, l, c, text = line:match("^(.+):(%d+):(%d+):(.*)$")
          if f then table.insert(items, { filename = f, lnum = tonumber(l), col = tonumber(c), text = text }) end
        end
        if #items > 0 then vim.fn.setqflist(items, "a") end
      end,
      on_exit = function() vim.schedule(function() pcall(vim.cmd, "copen") end) end,
    })
  end
  if q and q ~= "" then
    start_grep(q)
  else
    vim.ui.input({ prompt = "Grep: " }, start_grep)
  end
end
vim.api.nvim_create_user_command("Grep", function(opts) _G.run_project_grep(opts.args) end, { nargs = "?" })

-- Keymap reference UI + cold-start profile (parity with main bundle)
_G.show_keymaps = function()
  local lines = { "Minimal Keymaps (read-only)", "" }
  for _, m in ipairs(vim.api.nvim_get_keymap("n")) do
    table.insert(lines, string.format("%-12s %s", m.lhs or "", m.desc or m.rhs or ""))
  end
  local buf = vim.api.nvim_create_buf(false, true)
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
  vim.bo[buf].modifiable = false
  vim.bo[buf].buftype = "nofile"
  local w = vim.api.nvim_open_win(buf, true, { relative = "editor", width = math.min(80, vim.o.columns - 4), height = math.min(30, vim.o.lines - 4), row = 2, col = 2, style = "minimal", border = "rounded" })
  local function close_km()
    if vim.api.nvim_win_is_valid(w) then pcall(vim.api.nvim_win_close, w, true) end
  end
  vim.keymap.set({ "n", "i", "s", "v", "x" }, "q", close_km, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v", "x" }, "<Esc>", close_km, { buffer = buf, nowait = true })
end
vim.api.nvim_create_user_command("Keymaps", function() _G.show_keymaps() end, {})

_G.run_minimal_profile = function()
  local paths = minimal_paths()
  local log = vim.fn.stdpath("cache") .. "/minimal-startup.log"
  pcall(vim.fn.delete, log)
  local nvim_bin = (vim.v.progpath and vim.v.progpath ~= "" and vim.fn.executable(vim.v.progpath) == 1)
    and vim.v.progpath or vim.fn.exepath("nvim")
  if (not nvim_bin or nvim_bin == "") and paths.repo_dir and paths.repo_dir ~= "" then
    local cand = paths.repo_dir .. "/bin/nvim"
    if vim.fn.executable(cand) == 1 then nvim_bin = cand end
  end
  if not nvim_bin or nvim_bin == "" then
    vim.notify("Profile failed: nvim executable not found", vim.log.levels.ERROR)
    return
  end
  local cmd = { nvim_bin, "--headless" }
  local init_lua = paths.cfg_dir .. "/init.lua"
  if vim.fn.filereadable(init_lua) == 1 then table.insert(cmd, "-u"); table.insert(cmd, init_lua) end
  table.insert(cmd, "--startuptime"); table.insert(cmd, log)
  table.insert(cmd, "-c"); table.insert(cmd, "qall!")
  local env = { NVIM_APPNAME = (vim.env.NVIM_APPNAME and vim.env.NVIM_APPNAME ~= "") and vim.env.NVIM_APPNAME or "minimal" }
  if paths.repo_dir and paths.repo_dir ~= "" then env.MINIMAL_ROOT = paths.repo_dir end
  if vim.env.VIMRUNTIME and vim.env.VIMRUNTIME ~= "" then env.VIMRUNTIME = vim.env.VIMRUNTIME end
  vim.fn.jobstart(cmd, {
    env = env,
    on_exit = function(_, code)
      vim.schedule(function()
        local f = io.open(log, "r")
        if not f then vim.notify("Profile failed (exit " .. tostring(code) .. ")", vim.log.levels.WARN); return end
        local total = "?"
        for line in f:lines() do if line:match("NVIM STARTED") then total = line:match("(%d+%.%d+)") or total end end
        f:close()
        vim.notify("Cold start: " .. total .. " ms (see " .. log .. ")", vim.log.levels.INFO)
      end)
    end,
  })
end
vim.api.nvim_create_user_command("MinimalProfile", function() _G.run_minimal_profile() end, {})

-- Bookmarks commands (parity with main bundle)
vim.api.nvim_create_user_command("Bookmark", function() _G.toggle_bookmark() end, {})
vim.api.nvim_create_user_command("Bookmarks", function() _G.open_bookmarks_picker() end, {})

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
  pcall(vim.fn.mkdir, vim.fn.fnamemodify(bm_file, ":p:h"), "p")
  local f = io.open(bm_file, "w")
  if f then
    f:write(vim.fn.json_encode(_G.minimal_bookmarks))
    f:close()
  end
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
    local real = (mod_key and type(mod) == "table" and mod[mod_key])
      or (type(mod) == "table" and mod[gname])
      or rawget(_G, gname)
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
for _, name in ipairs({ "toggle_tree", "toggle_sidebar_focus", "multicursor_add_next", "multicursor_select_all" }) do lazy_global("minimal_keys", name) end
for _, name in ipairs({ "make_searchbar", "bind_searchbar_keys" }) do lazy_global("minimal_pickers", name) end
lazy_global("minimal_markdown", "toggle_markdown_preview")
lazy_global("minimal_markdown", "open_markdown_outline")

-- Real float styling (main bundle defines this in core; backup only had a
-- lazy_global wrapper pointing at chrome, which has no such export, so
-- every floating window/picker fell back to unstyled.)
-- Floating windows draw only their border and content: no separate themed
-- background slab around them. In transparent TUI/opaque Neovide the float bg
-- matches the editor bg; in translucent Neovide the float bg must be see-through
-- so it blends with the editor behind instead of showing as a solid container.
_G.minimal_float_winblend = function()
  return 18
end
_G.style_minimal_float_win = function(win, opts)
  if not win or not vim.api.nvim_win_is_valid(win) then return end
  opts = opts or {}
  local wb = (opts.winblend ~= nil) and opts.winblend or ((_G.minimal_float_winblend and _G.minimal_float_winblend()) or 6)
  local ui_m = package.loaded["minimal_ui"]
  if ui_m and ui_m.set_open_anim_target_blend and ui_m.set_open_anim_target_blend(win, wb, opts) then
    return
  end
  pcall(function() vim.wo[win].winblend = wb end)
end
if type(minimal_chrome) == "table" then
  minimal_chrome.style_minimal_float_win = _G.style_minimal_float_win
end

-- Expose prefs application globally (main bundle does; many modules call
-- _G.apply_minimal_prefs). Backup defined it only as M.apply_minimal_prefs.
_G.apply_minimal_prefs = M.apply_minimal_prefs
-- Boot-apply now that the global is published (the pcall at the top of this
-- file ran before publication and silently no-opped; bootstrap_after_paint
-- re-applies idempotently at UIEnter).
pcall(_G.apply_minimal_prefs)

-- Main parity: publish the real module implementations as _G.* globals.
-- Main's monolith defined these as globals; the modular split kept them
-- module-local (M.*) while callers still invoke the bare globals, so every
-- such call silently no-opped/errored. Wrappers dispatch to the real owner.
for _, name in ipairs({ "format_buffer", "apply_lsp_code_action", "ensure_conform", "ensure_completion_and_snippets", "detect_and_apply_indent" }) do lazy_global("minimal_lsp", name) end
for _, name in ipairs({ "close_buffer", "apply_todo_highlights", "clear_todo_highlights", "apply_bufferline_theme_highlights", "apply_nvimtree_theme_highlights", "apply_focus_mode", "apply_zen_dim", "ensure_dap", "ensure_gitsigns", "invalidate_git_header_cache", "inline_rename" }) do lazy_global("minimal_chrome", name) end
for _, name in ipairs({ "ensure_valid_cwd", "safe_getcwd", "find_nearest_existing_dir", "get_valid_cwd" }) do lazy_global("minimal_core_utils", name) end
for _, name in ipairs({ "get_default_guicursor", "get_input_cursor_glyph" }) do lazy_global("minimal_prefs", name) end
for _, name in ipairs({ "apply_markdown_highlights" }) do lazy_global("minimal_markdown", name) end
for _, name in ipairs({ "duplicate_line_or_selection", "delete_line", "indent_line_or_selection", "git_blame_line", "git_next_hunk", "git_prev_hunk", "git_stage_hunk", "git_preview_hunk", "git_reset_hunk", "git_diff_this", "markdown_toggle_bold", "markdown_toggle_italic", "markdown_toggle_checkbox", "markdown_wrap_code", "markdown_wrap_link", "markdown_open_link", "apply_keybind_overrides", "list_alt_shortcuts", "fold_action", "handle_escape", "dismiss_active_popups" }) do lazy_global("minimal_keys", name) end
for _, name in ipairs({ "close_terminal_by_index", "close_terminal_drawer", "kill_active_terminal", "focus_editor_from_terminal", "handle_alt_up", "handle_alt_down" }) do lazy_global("minimal_terminal", name) end
for _, name in ipairs({ "create_new_folder" }) do lazy_global("minimal_pickers", name) end

-- Main-bundle _G parity: main's monolith defined these as bare globals and
-- external callers still invoke them that way (launcher/terminal_rc
-- remote-send: open_file_from_terminal, sync_buffers_with_disk,
-- focus_editor_from_terminal; user keybind overrides; :MinimalUpdate).
-- Publish module exports under the same _G names.
for _, name in ipairs({ "_fallback_autopairs_setup", "_mc_undo_redo", "_minimal_fallback_autopairs_setup", "_minimal_keymap", "delete_word_backward_str", "minimal_onboard", "move_word_left", "move_word_right", "open_keybindings_editor", "quit_minimal", "run_nearest_test", "run_nearest_test_inline", "save_file", "select_word_left", "select_word_right", "set_autopairs_enabled", "smart_escape", "smart_page_down", "smart_page_up", "snippet_edit", "snippet_file_for_ft", "snippet_new", "snippet_picker", "snippets_list", "surround_with", "toggle_block_comment", "workspace_add", "workspace_list", "workspace_remove", "workspace_switch" }) do lazy_global("minimal_keys", name) end
for _, name in ipairs({ "handle_alt_left", "handle_alt_right", "move_line_down", "move_line_up", "open_file_from_terminal", "persist_terminal_height", "rename_terminal_tab", "resize_sidebar", "resize_terminal", "set_term_height", "term_next", "term_prev" }) do lazy_global("minimal_terminal", name) end
for _, name in ipairs({ "is_unnamed_unsaved", "minimal_icons_set_theme", "move_tab_left", "move_tab_right", "move_tab_to", "notify_lsp_file_deleted", "notify_lsp_watched_file", "reapply_all_icon_colors", "recover_from_deleted_workspace", "refresh_sidebar_header", "setup_bufferline_with_header", "sidebar_delete_node", "sidebar_header_text", "sync_buffers_with_disk", "tab_next", "tab_prev", "toggle_focus_mode", "set_focus_task", "toggle_focus_timer", "reset_focus_timer", "complete_focus_task", "clear_focus_task", "focus_status_segment", "focus_timer_click", "start_stopwatch", "pause_stopwatch", "toggle_stopwatch", "reset_stopwatch", "stopwatch_status_segment", "stopwatch_click", "toggle_zen_mode", "wipe_buffer_for_path" }) do lazy_global("minimal_chrome", name) end
for _, name in ipairs({ "flush_mc_fold_refresh", "minimal_fold_click", "minimal_homescreen_statuscolumn", "minimal_indent_foldexpr", "minimal_statuscolumn", "refresh_folds_preserving_closed" }) do lazy_global("minimal_folding", name) end
lazy_global("minimal_folding", "_minimal_save_fold_view", "save_fold_view")
for _, name in ipairs({ "clear_crash_flag", "minimal_crash_flag_exists", "open_recent_files_picker", "save_session", "sync_tree_hidden_filter", "transparent_auto_save" }) do lazy_global("minimal_session", name) end
for _, name in ipairs({ "organize_lsp_imports", "rename_symbol", "setup_lsp", "show_code_actions", "show_hover_doc" }) do lazy_global("minimal_lsp", name) end
for _, name in ipairs({ "open_folder_picker", "open_keybindings_panel", "open_workspace_folder", "relative_jump" }) do lazy_global("minimal_pickers", name) end
lazy_global("minimal_prefs", "save_minimal_prefs", "save")
lazy_global("minimal_prefs", "reset_minimal_prefs", "reset")

-- Second boot-apply now that lazy _G wrappers (focus/zen/etc.) exist; the
-- first call right after _G.apply_minimal_prefs publication ran before
-- those wrappers were installed, silently skipping focus/zen at boot.
pcall(_G.apply_minimal_prefs)

-- Diagnostic config global (main bundle name; delegates to minimal_diagnostics).
_G.apply_minimal_diagnostic_config = function()
  local ok, d = pcall(require, "minimal_diagnostics")
  if ok and d.apply_config then return d.apply_config() end
end
-- Expose on chrome module too (settings/fresh previously probed chrome.*).
pcall(function()
  local ch = require("minimal_chrome")
  ch.apply_minimal_diagnostic_config = _G.apply_minimal_diagnostic_config
  ch.apply_spell_highlights = _G.apply_spell_highlights
  ch.apply_breadcrumb_highlights = _G.apply_breadcrumb_highlights
  ch.apply_statusline_capsule_highlights = _G.apply_statusline_capsule_highlights
  ch.apply_terminal_ansi_colors = _G.apply_terminal_ansi_colors
  ch.update_window_winbar = _G.update_window_winbar
end)

-- Post-paint runtime boot: fires in both GUI/TUI and --headless cleanly
-- after VimEnter. Mirrors the working main bundle: this is what loads
-- minimal_keys (all keybinds), runs chrome.init/session restore
-- synchronously before first paint, and installs the floating
-- vim.ui.input/select overrides (minimal_ui.install_vim_ui).
safe_autocmd("VimEnter", {
  once = true,
  callback = function()
    -- Synchronous: chrome/session layout must settle before first paint,
    -- otherwise the sidebar appearing shifts the editor horizontally.
    pcall(function() require("minimal_runtime").boot_after_paint() end)
    local uv = vim.uv or vim.loop
    local start = vim.g._minimal_boot_start_hr
    if uv and uv.hrtime and start then
      vim.g._minimal_boot_ms = math.floor(((uv.hrtime() - start) / 1000000) + 0.5)
    end
    vim.defer_fn(function()
      vim.g._minimal_boot_settled = true
      if _G.apply_neovide_instant_settings then
        pcall(_G.apply_neovide_instant_settings)
      end
    end, 220)
    -- Immediately color TODO/FIXME/HACK etc. in editor (capitalized only, no menu needed)
    vim.schedule(function()
      local todo_pats = core_utils.TODO_PATTERNS

      for _, tp in ipairs(todo_pats) do
        pcall(vim.api.nvim_set_hl, 0, tp.hl, { fg = tp.fg, bg = tp.bg, bold = true, blend = 0 })
      end
      local _todo_win_ids = {}
      local _todo_win_buf = {}
      local function clear_todo_win(win)
        local ids = _todo_win_ids[win]
        if ids and vim.api.nvim_win_is_valid(win) then
          vim.api.nvim_win_call(win, function()
            for _, id in ipairs(ids) do pcall(vim.matchdelete, id) end
          end)
        end
        _todo_win_ids[win] = nil
        _todo_win_buf[win] = nil
      end
      local function apply_todos_win(win, force)
        if not win or not vim.api.nvim_win_is_valid(win) then return end
        local buf = vim.api.nvim_win_get_buf(win)
        if not vim.api.nvim_buf_is_valid(buf) or vim.bo[buf].buftype ~= "" then return end
        if not force and _todo_win_ids[win] and _todo_win_buf[win] == buf then return end
        clear_todo_win(win)
        local ids = {}
        vim.api.nvim_win_call(win, function()
          for _, tp in ipairs(todo_pats) do
            local mid = vim.fn.matchadd(tp.hl, tp.pat)
            table.insert(ids, mid)
          end
        end)
        _todo_win_ids[win] = ids
        _todo_win_buf[win] = buf
      end
      local function apply_todos()
        for _, win in ipairs(vim.api.nvim_list_wins()) do
          apply_todos_win(win, true)
        end
      end
      apply_todos()
      safe_autocmd({ "BufEnter", "WinEnter", "BufWinEnter", "WinClosed", "BufReadPost" }, {
        callback = function(ev)
          if ev.event == "WinClosed" and ev.win then
            _todo_win_ids[ev.win] = nil
            _todo_win_buf[ev.win] = nil
            return
          end
          if ev.win and vim.api.nvim_win_is_valid(ev.win) then
            apply_todos_win(ev.win, false)
          elseif ev.buf then
            for _, w in ipairs(vim.fn.win_findbuf(ev.buf)) do
              apply_todos_win(w, false)
            end
          end
        end,
      })
    end)
  end,
})

-- Main parity globals: expose ThemeEngine table (main sets _G.ThemeEngine; backup kept it module-local)
pcall(function()
  local th = require("minimal_themes")
  if th and th.ThemeEngine then _G.ThemeEngine = th.ThemeEngine end
end)
local _fold_expr_cache = {}

-- ===== Main-bundle parity block (breadcrumbs/winbar/diff/mode-snap/large-file) =====
local breadcrumb_sym_cache = {}
local breadcrumb_path_cache = {}
local _sticky_scope_cache = {}
local function get_treesitter_enclosing_symbol(buf, row, col)
  local line_count = vim.api.nvim_buf_line_count(buf)
  if line_count > 3000 then return nil end

  local tick = vim.api.nvim_buf_get_changedtick(buf)
  local sc = breadcrumb_sym_cache[buf]
  if sc and sc.tick == tick and sc.row == row then
    return sc.sym
  end

  local ok, parser = pcall(vim.treesitter.get_parser, buf)
  if not ok or not parser then
    breadcrumb_sym_cache[buf] = { tick = tick, row = row, sym = nil }
    return nil
  end

  local trees = parser:trees()
  local tree = trees and trees[1]
  if not tree and line_count <= 1500 then
    local parsed = parser:parse()
    tree = parsed and parsed[1]
  end
  if not tree then
    breadcrumb_sym_cache[buf] = { tick = tick, row = row, sym = nil }
    return nil
  end

  local sym = nil
  local root = tree:root()
  local node = root:named_descendant_for_range(row, col, row, col)
  while node do
    local t = node:type()
    if t:find("function") or t:find("method") or t:find("class") or t == "arrow_function" then
      local name_node = node:field("name")[1]
      if not name_node then
        for child in node:iter_children() do
          local ct = child:type()
          if ct == "identifier" or ct == "name" or ct == "property_identifier" or ct == "field_identifier" then
            name_node = child
            break
          end
        end
      end
      if name_node then
        local text = vim.treesitter.get_node_text(name_node, buf)
        if text and text ~= "" then
          local icon = (t:find("class") and "󰌗 " or "󰊕 ")
          local suffix = (t:find("class") and "" or "()")
          sym = icon .. text .. suffix
          break
        end
      end
    end
    node = node:parent()
  end

  breadcrumb_sym_cache[buf] = { tick = tick, row = row, sym = sym }
  return sym
end

_G.breadcrumb_click = function(minwid, clicks, button, col)
  local ok_t, t_api = pcall(require, "nvim-tree.api")
  if ok_t and t_api.tree then
    pcall(t_api.tree.find_file, { open = true, focus = false })
  end
end

_G.get_minimal_breadcrumbs = function()
  local win = (vim.g.statusline_winid and vim.g.statusline_winid ~= 0) and vim.g.statusline_winid or vim.api.nvim_get_current_win()
  if not win or not vim.api.nvim_win_is_valid(win) then return "" end
  local buf = vim.api.nvim_win_get_buf(win)
  if not buf or not vim.api.nvim_buf_is_valid(buf) then return "" end
  local bt = vim.bo[buf].buftype
  local ft = vim.bo[buf].filetype
  local name = vim.api.nvim_buf_get_name(buf)
  if bt ~= "" or ft == "NvimTree" or name:match("NvimTree") or ft == "minimal_home" or vim.b[buf].is_homescreen or vim.b[buf].is_picker then
    return ""
  end

  if name == "" then return "" end

  local cwd = (_G.safe_getcwd and _G.safe_getcwd()) or vim.fn.getcwd()
  local pc = breadcrumb_path_cache[buf]
  local prefix_str
  if pc and pc.path == name and pc.cwd == cwd then
    prefix_str = pc.prefix_str
  else
    local rel = vim.fn.fnamemodify(name, ":.")
    local parts = {}
    for p in string.gmatch(rel, "[^/]+") do
      table.insert(parts, p)
    end
    if #parts == 0 then return "" end

    local filename = parts[#parts]
    table.remove(parts)

    local dev_ok, dev = pcall(require, "nvim-web-devicons")
    local icon = ""
    local ext = vim.fn.fnamemodify(filename, ":e")
    if dev_ok then
      local ic = dev.get_icon(filename, ext, { default = true })
      if ic then icon = ic end
    end

    local parts_str = ""
    for _, part in ipairs(parts) do
      parts_str = parts_str .. "%#BreadcrumbDir#" .. part .. " %#BreadcrumbSep#❯ "
    end

    prefix_str = " %#BreadcrumbSep# " .. parts_str .. "%#BreadcrumbFile#" .. icon .. " " .. filename
    breadcrumb_path_cache[buf] = { path = name, cwd = cwd, prefix_str = prefix_str }
  end

  local mod_str = vim.bo[buf].modified and " %#BreadcrumbModified#●" or ""
  local res = prefix_str .. mod_str

  local cur_pos = vim.api.nvim_win_get_cursor(win)
  local sym = get_treesitter_enclosing_symbol(buf, cur_pos[1] - 1, cur_pos[2])
  if sym then
    res = res .. " %#BreadcrumbSep#❯ %#BreadcrumbSymbol#" .. sym
  end

  return res
end

_G.get_sticky_scope_chain = function(buf, row, col)
  local line_count = vim.api.nvim_buf_line_count(buf)
  if line_count > 5000 then return {} end
  local tick = vim.api.nvim_buf_get_changedtick(buf)
  local sc = _sticky_scope_cache[buf]
  if sc and sc.tick == tick and sc.row == row then
    return sc.chain
  end
  local chain = {}
  local ok, parser = pcall(vim.treesitter.get_parser, buf)
  if not ok or not parser then
    _sticky_scope_cache[buf] = { tick = tick, row = row, chain = chain }
    return chain
  end
  local trees = parser:trees()
  local tree = trees and trees[1]
  if not tree and line_count <= 1500 then
    local parsed = parser:parse()
    tree = parsed and parsed[1]
  end
  if not tree then
    _sticky_scope_cache[buf] = { tick = tick, row = row, chain = chain }
    return chain
  end
  local root = tree:root()
  local node = root:named_descendant_for_range(row, col, row, col)
  local rev = {}
  while node do
    local t = node:type()
    if t:find("function") or t:find("method") or t:find("class") or t == "arrow_function" or t:find("module") then
      local name_node = node:field("name")[1]
      if not name_node then
        for child in node:iter_children() do
          local ct = child:type()
          if ct == "identifier" or ct == "name" or ct == "property_identifier" or ct == "field_identifier" then
            name_node = child
            break
          end
        end
      end
      if name_node then
        local text = vim.treesitter.get_node_text(name_node, buf)
        if text and text ~= "" then
          local icon = (t:find("class") and "󰌗 " or "󰊕 ")
          local suffix = (t:find("class") and "" or "()")
          rev[#rev + 1] = icon .. text .. suffix
        end
      end
    end
    node = node:parent()
  end
  for i = #rev, 1, -1 do
    chain[#chain + 1] = rev[i]
  end
  _sticky_scope_cache[buf] = { tick = tick, row = row, chain = chain }
  return chain
end

_G.get_sticky_scope_bar = function()
  local win = (vim.g.statusline_winid and vim.g.statusline_winid ~= 0) and vim.g.statusline_winid or vim.api.nvim_get_current_win()
  if not win or not vim.api.nvim_win_is_valid(win) then return "" end
  local buf = vim.api.nvim_win_get_buf(win)
  if not buf or not vim.api.nvim_buf_is_valid(buf) then return "" end
  local bt = vim.bo[buf].buftype
  local ft = vim.bo[buf].filetype
  if bt ~= "" or ft == "NvimTree" or ft == "minimal_home" or vim.b[buf].is_homescreen or vim.b[buf].is_picker then
    return ""
  end
  local cur_pos = vim.api.nvim_win_get_cursor(win)
  local row = cur_pos[1] - 1
  local tick = vim.api.nvim_buf_get_changedtick(buf)
  local sc = _sticky_scope_cache[buf]
  if sc and sc.tick == tick and sc.row == row and sc.bar ~= nil then
    return sc.bar
  end
  local chain = _G.get_sticky_scope_chain(buf, row, cur_pos[2])
  local bar = (chain and #chain > 0)
    and ("  %#BreadcrumbSep#│ %#BreadcrumbSymbol#" .. table.concat(chain, " %#BreadcrumbSep#❯ %#BreadcrumbSymbol#"))
    or ""
  if _sticky_scope_cache[buf] then
    _sticky_scope_cache[buf].bar = bar
  end
  return bar
end

vim.o.winbar = ""

local function set_winbar_if_changed(win, val)
  local ok, cur = pcall(function() return vim.wo[win].winbar end)
  if ok and cur ~= val then
    pcall(function() vim.wo[win].winbar = val end)
  end
end

local function update_window_winbar(win)
  if not win or not vim.api.nvim_win_is_valid(win) then return end
  local buf = vim.api.nvim_win_get_buf(win)
  if not buf or not vim.api.nvim_buf_is_valid(buf) then return end
  local bt = vim.bo[buf].buftype
  local ft = vim.bo[buf].filetype
  local name = vim.api.nvim_buf_get_name(buf)

  -- Leave terminal drawer winbar managed by minimal_terminal.lua
  local term_win = _G.get_term_win and _G.get_term_win()
  if bt == "terminal" or (term_win and win == term_win) then
    return
  end

  if ft == "NvimTree" or name:match("NvimTree") or vim.wo[win].diff then
    set_winbar_if_changed(win, "")
  elseif bt == "" and ft ~= "minimal_home" and not vim.b[buf].is_homescreen and not vim.b[buf].is_picker then
    set_winbar_if_changed(win, "")
  else
    set_winbar_if_changed(win, "")
  end
end

_G.update_window_winbar = update_window_winbar

-- Ensure sidebar (NvimTree) and homescreen windows never have a winbar header
_G.safe_autocmd({ "BufWinEnter", "BufEnter", "FileType" }, {
  callback = function(args)
    local win = vim.fn.bufwinid(args.buf)
    if win and win ~= -1 and vim.api.nvim_win_is_valid(win) then
      update_window_winbar(win)
    end
  end,
})

local function apply_diff_window_polish()
  for _, w in ipairs(vim.api.nvim_list_wins()) do
    if vim.api.nvim_win_is_valid(w) and vim.wo[w].diff then
      vim.wo[w].wrap = false
      vim.wo[w].spell = false
      local b = vim.api.nvim_win_get_buf(w)
      if b and vim.api.nvim_buf_is_valid(b) then
        vim.b[b].ibl_disable = true
      end
      if _G.update_window_winbar then pcall(_G.update_window_winbar, w) end
    end
  end
end

_G.safe_autocmd({ "OptionSet" }, {
  pattern = "diff",
  callback = function() vim.schedule(apply_diff_window_polish) end,
})
_G.safe_autocmd("DiffUpdated", {
  callback = function() vim.schedule(apply_diff_window_polish) end,
})

local function is_typeahead_or_snippet_busy()
  if vim.g.minimal_mc_active then return true end
  if vim.fn.reg_executing() ~= "" then return true end
  if package.loaded["cmp"] then
    local ok_fk, fk = pcall(require, "cmp.utils.feedkeys")
    if ok_fk and fk and fk.call and type(fk.call.callbacks) == "table" and next(fk.call.callbacks) ~= nil then
      return true
    end
  end
  if package.loaded["luasnip"] then
    local ok_ls, ls_fk = pcall(require, "luasnip.util.feedkeys")
    if ok_ls and ls_fk and ls_fk.last_state then
      local ok_st, st = pcall(ls_fk.last_state)
      if ok_st and type(st) == "table" and st.mode and st.mode ~= "n" then
        return true
      end
    end
  end
  return false
end

local function count_editor_splits()
  local count = 0
  for _, w in ipairs(vim.api.nvim_list_wins()) do
    if vim.api.nvim_win_is_valid(w) then
      local cfg = vim.api.nvim_win_get_config(w)
      if not cfg or (cfg.relative or "") == "" then
        local b = vim.api.nvim_win_get_buf(w)
        if b and vim.api.nvim_buf_is_valid(b) then
          local bt = vim.bo[b].buftype
          local ft = vim.bo[b].filetype
          if
            bt == ""
            and ft ~= "NvimTree"
            and ft ~= "minimal_home"
            and not vim.b[b].is_homescreen
            and not vim.b[b].is_picker
          then
            count = count + 1
          end
        end
      end
    end
  end
  return count
end

local function enforce_buffer_mode(opts)
  if _G.vim_mode_active then return end
  local force_insert = (type(opts) == "table" and opts.force_insert == true)
  if vim.g.minimal_is_quitting or _G.active_menu_close_fn ~= nil then return end
  if vim.fn.getcmdwintype() ~= "" then return end
  local cur_mode = vim.fn.mode()
  -- Never interrupt active Visual or Select text selection (editor or terminal)
  if cur_mode:match("[vVsS\22\19]") or _G._minimal_term_selecting then
    return
  end
  local cur_win = vim.api.nvim_get_current_win()
  if not vim.api.nvim_win_is_valid(cur_win) then return end
  local win_cfg = vim.api.nvim_win_get_config(cur_win)
  if win_cfg.relative ~= "" then
    -- Floating window! Keep in Normal mode so sliders, pickers, and popups operate seamlessly
    return
  end
  local cur_buf = vim.api.nvim_win_get_buf(cur_win)
  if vim.b[cur_buf].is_renaming or vim.b[cur_buf].is_picker then
    return
  end
  local cur_ft = vim.bo[cur_buf].filetype
  if cur_ft == "color-picker" then
    return
  end
  local cur_bt = vim.bo[cur_buf].buftype
  local name = vim.api.nvim_buf_get_name(cur_buf)

  if cur_ft == "NvimTree" or name:match("NvimTree") ~= nil then
    _G.hide_sidebar_cursor()
    if not vim.g.minimal_ignore_tree_stopinsert then
      vim.cmd("stopinsert")
    end
  elseif cur_ft == "minimal_home" or vim.b[cur_buf].is_homescreen then
    sidebar_cursor_hidden = false
    if _G.set_picker_cursor then
      _G.set_picker_cursor("HomescreenCursorHidden")
    end
    if not vim.g.minimal_ignore_tree_stopinsert then
      vim.cmd("stopinsert")
    end
  elseif cur_bt == "terminal" then
    _G.restore_sidebar_cursor()
    if _G.restore_picker_cursor then _G.restore_picker_cursor() end
    if vim.fn.mode() ~= "t" then
      pcall(vim.cmd, "startinsert")
    end
  elseif cur_bt == "" and cur_ft ~= "NvimTree" and not name:match("NvimTree") and cur_ft ~= "minimal_home" and not vim.b[cur_buf].is_homescreen then
    _G.restore_sidebar_cursor()
    if _G.restore_picker_cursor then _G.restore_picker_cursor() end
    ensure_code_spell(cur_buf, cur_win)
    if name ~= "" then
      vim.bo[cur_buf].buflisted = true
    end
    if not vim.bo[cur_buf].modifiable or vim.bo[cur_buf].readonly then
      return
    end
    if vim.wo[cur_win].diff then
      vim.wo[cur_win].wrap = false
      vim.wo[cur_win].spell = false
      vim.b[cur_buf].ibl_disable = true
      return
    end
    if vim.g.minimal_mc_active and vim.fn.mode():match("^[vVxXn\22]") then
      return
    end
    if is_typeahead_or_snippet_busy() then
      return
    end
    -- In split windows (more than one editor split), do not auto-force insert
    -- mode on passive focus/mode events so normal-mode split chords stay usable.
    -- Explicit Insert-mode toggles (force_insert = true) always enter Insert.
    if not force_insert and count_editor_splits() > 1 then
      return
    end
    if vim.fn.mode() ~= "i" and vim.fn.mode() ~= "s" then
      pcall(vim.cmd, "startinsert")
    end
  end
end

_G.safe_autocmd({ "BufEnter", "BufWinEnter", "WinEnter", "FocusGained", "VimEnter" }, {
  pattern = "*",
  callback = function(...)
    enforce_buffer_mode(...)
    local cur_w = vim.api.nvim_get_current_win()
    if cur_w and vim.api.nvim_win_is_valid(cur_w) then
      if _G.sync_window_editor_options then
        pcall(_G.sync_window_editor_options, cur_w)
      end
      local cur_b = vim.api.nvim_win_get_buf(cur_w)
      local is_sb = (cur_b and vim.api.nvim_buf_is_valid(cur_b) and vim.bo[cur_b].filetype == "NvimTree")
      if _G.update_sidebar_focus_visuals then
        pcall(_G.update_sidebar_focus_visuals, is_sb)
      end
    end
    if _G.sync_top_tabline then pcall(_G.sync_top_tabline) end
  end,
})
_G.safe_autocmd("SessionLoadPost", {
  callback = function()
    vim.schedule(function()
      if _G.apply_minimal_prefs then pcall(_G.apply_minimal_prefs) end
    end)
  end,
})
-- Opening/entering a terminal must always leave a visible cursor, even if a
-- picker or the homescreen had hidden it just before.
_G.safe_autocmd({ "TermOpen", "TermEnter" }, {
  callback = function()
    if _G.active_menu_close_fn == nil and _G.get_default_guicursor then
      pcall(function()
        vim.opt.guicursor = _G.get_default_guicursor()
      end)
    end
  end,
})

_G.safe_autocmd({ "BufDelete", "ColorScheme" }, {
  pattern = "*",
  callback = function(ev)
    vim.schedule(function()
      if _G.sync_top_tabline then pcall(_G.sync_top_tabline) end
      if ev.event == "ColorScheme" and _G.active_menu_close_fn == nil and _G.restore_picker_cursor then
        pcall(_G.restore_picker_cursor)
      end
    end)
  end,
})
_G.enforce_buffer_mode = enforce_buffer_mode

local _mode_snap_timer = nil
local function schedule_normal_mode_snap(retries)
  if _mode_snap_timer then
    pcall(function() _mode_snap_timer:stop(); _mode_snap_timer:close() end)
    _mode_snap_timer = nil
  end
  _mode_snap_timer = vim.defer_fn(function()
    _mode_snap_timer = nil
    if vim.g.minimal_is_quitting or _G.active_menu_close_fn ~= nil or _G.vim_mode_active then return end
    if vim.fn.mode() ~= "n" then return end
    local cur_buf = vim.api.nvim_get_current_buf()
    if vim.api.nvim_buf_is_valid(cur_buf) and vim.bo[cur_buf].buftype == "terminal" then return end
    if is_typeahead_or_snippet_busy() then
      if (retries or 0) < 8 then
        schedule_normal_mode_snap((retries or 0) + 1)
      end
      return
    end
    enforce_buffer_mode()
  end, 35)
end

_G.safe_autocmd("ModeChanged", {
  pattern = "*:n",
  callback = function()
    if vim.g.minimal_is_quitting or _G.active_menu_close_fn ~= nil or _G.vim_mode_active then return end
    local cur_buf = vim.api.nvim_get_current_buf()
    -- Do not snap terminal buffers back into terminal-insert on ModeChanged:
    -- preserves mouse drag selection, scrollback browsing, and Ctrl+\ Ctrl+N.
    if vim.api.nvim_buf_is_valid(cur_buf) and vim.bo[cur_buf].buftype == "terminal" then
      return
    end
    schedule_normal_mode_snap(0)
  end,
})

_G.safe_autocmd("BufReadPre", {
  callback = function(args)
    local name = args.file or vim.api.nvim_buf_get_name(args.buf)
    if not name or name == "" then return end
    local mb = math.max(0.25, tonumber((_G.minimal_prefs and _G.minimal_prefs.largeFileLimitMB) or 1.5) or 1.5)
    local limit_bytes = math.floor(mb * 1024 * 1024)
    local st = (vim.uv or vim.loop).fs_stat(name)
    if st and st.size > limit_bytes then
      vim.b[args.buf].minimal_large_file = true
      vim.bo[args.buf].undofile = false
      vim.bo[args.buf].swapfile = false
      vim.bo[args.buf].synmaxcol = 300
      vim.b[args.buf].gitsigns_disable = true
      vim.b[args.buf].ibl_disable = true
      vim.schedule(function()
        if vim.api.nvim_buf_is_valid(args.buf) then
          pcall(function() vim.bo[args.buf].syntax = "OFF" end)
          pcall(vim.treesitter.stop, args.buf)
          for _, w in ipairs(vim.fn.win_findbuf(args.buf)) do
            if vim.api.nvim_win_is_valid(w) then
              vim.wo[w].spell = false
              vim.wo[w].wrap = false
              vim.wo[w].foldmethod = "manual"
              vim.wo[w].foldenable = false
              vim.wo[w].conceallevel = 0
            end
          end
        end
      end)
    end
  end,
})

-- Spell Checker: enabled cleanly on prose files only by default; code files keep 'noplainbuffer' so identifiers are never underlined
vim.opt.spellcapcheck = ""
vim.opt.spelllang = { "en_us" }
pcall(function() vim.opt.spelloptions:append("camel") end)
vim.opt.spellfile = vim.fn.stdpath("config") .. "/spell/en.utf-8.add"

-- Fold-view persistence (main: BufWinLeave/BufWritePost/VimLeavePre -> save_fold_view)
pcall(function()
  local folding = require("minimal_folding")
  _G.save_fold_view = folding.save_fold_view
  _G.capture_closed_folds = folding.capture_closed_folds
  _G.sync_window_editor_options = folding.sync_window_editor_options
end)
safe_autocmd("BufWinLeave", { pattern = "*", callback = function(args) if _G.save_fold_view then pcall(_G.save_fold_view, args.buf) end end })
safe_autocmd("BufWritePost", { pattern = "*", callback = function(args)
  if _G.save_fold_view then
    local b = args.buf
    vim.schedule(function() pcall(_G.save_fold_view, b) end)
  end
end })
safe_autocmd("VimLeavePre", { callback = function() for _, b in ipairs(vim.api.nvim_list_bufs()) do if _G.save_fold_view then pcall(_G.save_fold_view, b) end end end })
-- Restore the host terminal's default background color on exit (TUI only).
safe_autocmd("VimLeavePre", { callback = function() if vim.g.neovide ~= true then pcall(vim.api.nvim_chan_send, vim.v.stderr, "\027]111\007") end end })

-- WinNew: sync editor options into new windows (main parity)
safe_autocmd("WinNew", { pattern = "*", callback = function() if _G.sync_window_editor_options then pcall(_G.sync_window_editor_options, vim.api.nvim_get_current_win()) end end })

-- OptionSet fold cache invalidation (main parity)
safe_autocmd("OptionSet", { pattern = { "shiftwidth", "tabstop", "foldnestmax" }, callback = function()
  local w = vim.api.nvim_get_current_win()
  if w and vim.api.nvim_win_is_valid(w) then
    local b = vim.api.nvim_win_get_buf(w)
    if b and _G._minimal_fold_expr_cache then _G._minimal_fold_expr_cache[b] = nil end
  end
end })

-- DiagnosticChanged -> drop cached inline-diagnostic wrap (main parity; diagnostics module owns caches)
safe_autocmd("DiagnosticChanged", { pattern = "*", callback = function(args)
  if args and args.buf then
    local ok, dmod = pcall(require, "minimal_diagnostics")
    if ok and dmod.reset_caches then pcall(dmod.reset_caches, args.buf) end
  end
end })

-- LSP bootstrap once (main parity): first real buffer/insert triggers minimal_lsp.ensure()
local _lsp_bootstrapped = false
local function _bootstrap_lsp_once()
  if _lsp_bootstrapped then return end
  _lsp_bootstrapped = true
  pcall(function() require("minimal_lsp").ensure() end)
end
safe_autocmd({ "BufReadPre", "BufNewFile", "InsertEnter" }, { callback = function(ev)
  if _lsp_bootstrapped then return end
  if ev.event == "InsertEnter" then
    local b = ev.buf
    if b and vim.api.nvim_buf_is_valid(b) then
      local ft = vim.bo[b].filetype
      local bt = vim.bo[b].buftype
      if bt ~= "" or ft == "NvimTree" or ft == "minimal_home" or vim.b[b].is_picker then return end
    end
  end
  if ev.event == "BufReadPre" and vim.v.vim_did_enter ~= 0 and not vim.g._minimal_reload_restore then
    _bootstrap_lsp_once()
  elseif vim.v.vim_did_enter == 0 then
    vim.defer_fn(_bootstrap_lsp_once, 25)
  elseif ev.event == "InsertEnter" or _parity_is_win then
    vim.schedule(_bootstrap_lsp_once)
  else
    _bootstrap_lsp_once()
  end
end })

-- Main parity: DAP state globals mirror minimal_chrome's M.dap* fields.
pcall(function()
  local ch = require("minimal_chrome")
  _G.dap_available = ch.dap_available
  _G.dap = ch.dap
  _G.dapui = ch.dapui
end)

-- Dynamic Island / Unified Command Pill (Alt+Space / :Pill)
safe_autocmd("VimEnter", {
  once = true,
  callback = function()
    vim.schedule(function()
      local ok_pill, pill = pcall(require, "minimal_pill")
      if ok_pill and pill and pill.refresh then
        pcall(pill.refresh)
      end
    end)
  end,
})

-- Return the real module table: settings UI and the prefs hot-reload call
-- require("minimal_core").apply_minimal_prefs (guarded), which was nil
-- while this returned {}, so live setting changes never applied.
return M
