-- =============================================================================
-- MINIMAL CODE EDITOR - DYNAMIC ISLAND PILL (Resting Bar + Unified Command Hub)
-- =============================================================================
local M = {}

if _G._minimal_pill_loaded and type(_G._minimal_pill_module) == "table" then
  return _G._minimal_pill_module
end
_G._minimal_pill_loaded = true
_G._minimal_pill_module = M

local core_utils = require("minimal_core_utils")

local pill_win = nil
local _hub_open = false

local function close_resting_pill()
  if pill_win and vim.api.nvim_win_is_valid(pill_win) then
    pcall(vim.api.nvim_win_close, pill_win, true)
  end
  pill_win = nil
end

function M.refresh()
  -- Resting top-center pill is disabled (nothing floats over the editor at rest).
  close_resting_pill()
end

function M.flash(_msg, _ms)
  -- No transient top-center flash overlay; tabs and statusbar reflect file state.
  close_resting_pill()
end

-- =============================================================================
-- EXPANDED UNIFIED PILL HUB (Alt+Space / :Pill)
-- =============================================================================
local function get_hub_actions()
  return {
    { label = "Themes", hint = "Ctrl+K T", kind = "action", run = function() require("minimal_themes").open_theme_picker() end },
    { label = "Font Picker", hint = "Ctrl+K F", kind = "action", run = function() require("minimal_themes").open_font_picker() end },
    { label = "Settings", hint = "Ctrl+,", kind = "action", run = function() require("minimal_settings").open() end },
    { label = "Git Status", hint = "Panel", kind = "action", run = function() require("minimal_panels").open_git_panel() end },
    { label = "Search Project", hint = "Ctrl+Shift+F", kind = "action", run = function() require("minimal_panels").open_project_search() end },
    { label = "Shortcuts", hint = "Panel", kind = "action", run = function() require("minimal_pickers").open_keybindings_panel() end },
    { label = "TODO List", hint = "Panel", kind = "action", run = function() require("minimal_panels").open_todo_panel() end },
    { label = "Toggle Terminal", hint = "Ctrl+`", kind = "action", run = function() require("minimal_terminal").toggle_terminal() end },
    { label = "Toggle Sidebar", hint = "Ctrl+B", kind = "action", run = function() local k = require("minimal_keys"); if k.toggle_tree then k.toggle_tree() end end },
    { label = "Open Folder", hint = "Ctrl+K O", kind = "action", run = function() require("minimal_pickers").open_folder_picker() end },
    { label = "New File", hint = "Ctrl+N", kind = "action", run = function() require("minimal_homescreen").homescreen_new_file() end },
    { label = "Command Palette", hint = ">", kind = "action", run = function() require("minimal_fresh").open_palette(">") end },
    { label = "Homescreen", hint = "Ctrl+Alt+H", kind = "action", run = function() require("minimal_homescreen").open_homescreen() end },
    { label = "Reload App", hint = "Ctrl+Shift+R", kind = "action", run = function() if _G._minimal_reload_app then _G._minimal_reload_app() end end },
    { label = "Quit Editor", hint = "Ctrl+Q", kind = "action", run = function() local k = require("minimal_keys"); if k.quit_minimal then k.quit_minimal() end end },
  }
end

local function start_focus_minutes(mins)
  mins = math.max(1, math.min(180, tonumber(mins) or 25))
  local ok_ch, ch = pcall(require, "minimal_chrome")
  if ok_ch and ch then
    ch._focus_state = ch._focus_state or {}
    ch._focus_state.active = true
    ch._focus_state.task = ch._focus_state.task and vim.trim(ch._focus_state.task) ~= "" and ch._focus_state.task or "Focus"
    ch._focus_state.pomo = {
      running = true,
      phase = "work",
      total = mins * 60,
      remaining = mins * 60,
      ends_at = os.time() + (mins * 60),
    }
    if ch.save_focus_state then
      pcall(ch.save_focus_state)
    end
  end
  pcall(vim.cmd, "redrawstatus")
end

function M.open(initial_text)
  if _G.active_menu_close_fn then
    local prev_fn = _G.active_menu_close_fn
    _G.active_menu_close_fn = nil
    pcall(prev_fn)
  end
  close_resting_pill()
  _hub_open = true

  local ed = core_utils.find_editor_win and core_utils.find_editor_win() or vim.api.nvim_get_current_win()
  local ui = vim.api.nvim_list_uis()[1] or { width = vim.o.columns or 120, height = vim.o.lines or 36 }
  local width = math.min(64, math.max(42, ui.width - 8))
  local max_rows = 10
  local height = max_rows + 5
  if height > ui.height - 4 then
    height = math.max(8, ui.height - 4)
    max_rows = math.max(3, height - 5)
  end
  local row = math.max(1, math.floor(ui.height * 0.14))
  local col = math.max(1, math.floor((ui.width - width) / 2))

  local buf = vim.api.nvim_create_buf(false, true)
  vim.b[buf].is_picker = true
  vim.bo[buf].buftype = "nofile"
  vim.bo[buf].bufhidden = "wipe"
  vim.bo[buf].undolevels = -1

  local win = vim.api.nvim_open_win(buf, true, {
    relative = "editor",
    row = row,
    col = col,
    width = width,
    height = height,
    style = "minimal",
    border = "none",
    zindex = 60,
  })
  vim.cmd("stopinsert")
  vim.wo[win].cursorline = false
  vim.wo[win].wrap = false
  vim.wo[win].winhighlight = "Normal:MinimalFloatSurface,NormalFloat:MinimalFloatSurface"
  if _G.style_minimal_float_win then
    pcall(_G.style_minimal_float_win, win)
  end

  local closed = false
  local prev_theme = vim.g.colors_name
  local previewed_theme = false
  local selected = 1
  local scroll_top = 1
  local items = {}
  local sb = nil
  local row_map = {}

  local ui_state = require("minimal_ui_state")

  local function close_fn(skip_restore)
    if closed then
      return
    end
    closed = true
    _hub_open = false
    if previewed_theme and not skip_restore and prev_theme then
      local ok_t, tm = pcall(require, "minimal_themes")
      if ok_t and tm.ThemeEngine then
        pcall(tm.ThemeEngine.apply_theme, prev_theme)
      end
    end
    if ui_state.clear_active_menu then
      ui_state.clear_active_menu(close_fn)
    end
    if win and vim.api.nvim_win_is_valid(win) then
      pcall(vim.api.nvim_win_close, win, true)
    end
    if not skip_restore and ed and vim.api.nvim_win_is_valid(ed) then
      pcall(vim.api.nvim_set_current_win, ed)
    end
    vim.schedule(M.refresh)
  end

  ui_state.register_active_menu(close_fn, win)

  local actions = get_hub_actions()

  local function build_items(raw)
    raw = raw or ""
    local trim = vim.trim(raw)
    local out = {}

    -- Direct modes
    if trim:match("^focus%s+(%d+)$") then
      local mins = tonumber(trim:match("^focus%s+(%d+)$"))
      table.insert(out, {
        label = string.format("Start Focus Timer · %d min", mins),
        hint = "Enter",
        run = function() start_focus_minutes(mins) end,
      })
      return out
    elseif trim:sub(1, 2):lower() == "t:" then
      local q = vim.trim(trim:sub(3)):lower()
      local te = require("minimal_themes").ThemeEngine
      for k, th in ipairs(te.themes) do
        if not th.is_light and (q == "" or th.name:lower():find(q, 1, true) or th.id:lower():find(q, 1, true)) then
          table.insert(out, {
            label = th.name,
            hint = "",
            theme_id = th.id,
            theme_idx = k,
            run = function()
              te.apply_theme(th.id)
              te.save_active_theme(th.id)
              M.flash("Theme · " .. th.name, 1400)
            end,
          })
        end
      end
      return out
    elseif trim:sub(1, 1) == ":" then
      local n = tonumber(vim.trim(trim:sub(2)))
      if n then
        table.insert(out, {
          label = "Jump to Line " .. n,
          hint = "Enter",
          run = function()
            if ed and vim.api.nvim_win_is_valid(ed) then
              pcall(vim.api.nvim_set_current_win, ed)
              local lc = vim.api.nvim_buf_line_count(vim.api.nvim_win_get_buf(ed))
              pcall(vim.api.nvim_win_set_cursor, ed, { math.max(1, math.min(lc, n)), 0 })
            end
          end,
        })
      else
        table.insert(out, { label = "Type a line number (e.g. :42)", hint = "", run = function() end })
      end
      return out
    elseif trim:sub(1, 1) == ">" then
      table.insert(out, {
        label = "Open Command Palette",
        hint = trim,
        run = function() require("minimal_fresh").open_palette(trim) end,
      })
      return out
    elseif trim:sub(1, 1) == "@" then
      table.insert(out, {
        label = "Open Symbol Jump",
        hint = trim,
        run = function() require("minimal_fresh").open_palette(trim) end,
      })
      return out
    elseif trim:sub(1, 1) == "/" then
      table.insert(out, {
        label = "Search Project",
        hint = trim:sub(2),
        run = function() require("minimal_panels").open_project_search() end,
      })
      return out
    elseif trim:sub(1, 2):lower() == "f:" then
      table.insert(out, {
        label = "Open Font Picker",
        hint = "Enter",
        run = function() require("minimal_themes").open_font_picker() end,
      })
      return out
    elseif trim:sub(1, 2):lower() == "s:" then
      table.insert(out, {
        label = "Open Settings",
        hint = "Enter",
        run = function() require("minimal_settings").open() end,
      })
      return out
    end

    -- Unified default: fuzzy match recent files + actions
    local ql = trim:lower()
    local hs = package.loaded["minimal_homescreen"]
    local recent = (hs and hs.Homescreen and hs.Homescreen.get_recent_files and hs.Homescreen.get_recent_files()) or {}
    for _, rf in ipairs(recent) do
      local fn = vim.fn.fnamemodify(rf, ":t")
      if ql == "" or fn:lower():find(ql, 1, true) or rf:lower():find(ql, 1, true) then
        table.insert(out, {
          label = fn,
          hint = vim.fn.fnamemodify(rf, ":~:.:h"),
          run = function()
            if ed and vim.api.nvim_win_is_valid(ed) then
              pcall(vim.api.nvim_set_current_win, ed)
            end
            vim.cmd("silent! edit " .. vim.fn.fnameescape(rf))
          end,
        })
      end
    end
    for _, a in ipairs(actions) do
      if ql == "" or a.label:lower():find(ql, 1, true) then
        table.insert(out, a)
      end
    end
    return out
  end

  local function render()
    if closed or not vim.api.nvim_buf_is_valid(buf) then
      return
    end
    local raw = sb and sb.get_text() or ""
    items = build_items(raw)
    if #items == 0 then
      selected = 1
      scroll_top = 1
    else
      selected = math.max(1, math.min(#items, selected))
      if selected < scroll_top then
        scroll_top = selected
      elseif selected > scroll_top + max_rows - 1 then
        scroll_top = selected - max_rows + 1
      end
    end

    local count_s = tostring(#items)
    local prompt = "  / "
    local search_line = sb and sb.get_display_line(prompt, "Files, actions, t:theme, focus 25...") or (prompt .. "▏")
    local max_s = math.max(14, width - 4 - #count_s)
    if vim.fn.strdisplaywidth(search_line) > max_s then
      search_line = vim.fn.strcharpart(search_line, 0, max_s - 1) .. "…"
    end
    local h_gap = math.max(2, width - 2 - vim.fn.strdisplaywidth(search_line) - #count_s)
    local header = search_line .. string.rep(" ", h_gap) .. count_s .. "  "
    local rule = "  " .. string.rep("─", math.max(10, width - 4))
    local lines = { "", header, rule, "" }
    local spans = {
      { 1, 0, #prompt, "FolderPickerSearch" },
      { 1, #header - #count_s - 2, #header, "MinimalMenuSection" },
      { 2, 0, #rule, "MinimalMenuRule" },
    }
    if not sb or sb.text == "" then
      table.insert(spans, { 1, #prompt, #search_line, "Comment" })
    end

    row_map = {}
    if #items == 0 then
      table.insert(lines, "    No matches")
      table.insert(spans, { #lines - 1, 4, 14, "Comment" })
    else
      local last_i = math.min(#items, scroll_top + max_rows - 1)
      for i = scroll_top, last_i do
        local it = items[i]
        local is_sel = (i == selected)
        local lbl = it.label or ""
        local hint = it.hint or ""
        if hint == "." then
          hint = ""
        end
        if it.theme_id and is_sel then
          local right_pad = 2
          local pal_w = 10
          local max_l = math.max(8, width - 6 - pal_w - right_pad)
          if vim.fn.strdisplaywidth(lbl) > max_l then
            lbl = vim.fn.strcharpart(lbl, 0, max_l - 1) .. "…"
          end
          local gap = math.max(1, width - 4 - pal_w - right_pad - vim.fn.strdisplaywidth(lbl))
          local blocks = string.rep("█", 10)
          local line = "    " .. lbl .. string.rep(" ", gap) .. blocks .. string.rep(" ", right_pad)
          table.insert(lines, line)
          local li = #lines - 1
          row_map[#lines] = i
          table.insert(spans, { li, 2, #line - 1, "MinimalMenuSelBg" })
          table.insert(spans, { li, 4, 4 + #lbl, "MinimalMenuSelLabel" })
          local b0 = 4 + #lbl + gap
          for j = 1, 5 do
            table.insert(spans, { li, b0 + (j - 1) * 6, b0 + j * 6, "ThemeLiveAccent_" .. it.theme_idx .. "_" .. j })
          end
        else
          local max_h = math.floor((width - 8) * 0.42)
          if vim.fn.strdisplaywidth(hint) > max_h then
            hint = "…" .. vim.fn.strcharpart(hint, math.max(0, vim.fn.strchars(hint) - max_h + 1))
          end
          local max_l = math.max(8, width - 8 - vim.fn.strdisplaywidth(hint) - 2)
          if vim.fn.strdisplaywidth(lbl) > max_l then
            lbl = vim.fn.strcharpart(lbl, 0, max_l - 1) .. "…"
          end
          local gap = math.max(2, width - 6 - vim.fn.strdisplaywidth(lbl) - vim.fn.strdisplaywidth(hint))
          local line = "    " .. lbl .. string.rep(" ", gap) .. hint .. "  "
          table.insert(lines, line)
          local li = #lines - 1
          row_map[#lines] = i
          if is_sel then
            table.insert(spans, { li, 2, #line - 1, "MinimalMenuSelBg" })
            table.insert(spans, { li, 4, 4 + #lbl, "MinimalMenuSelLabel" })
            if #hint > 0 then
              table.insert(spans, { li, #line - #hint - 2, #line - 2, "MinimalMenuSelVal" })
            end
          else
            table.insert(spans, { li, 4, 4 + #lbl, "Normal" })
            if #hint > 0 then
              table.insert(spans, { li, #line - #hint - 2, #line - 2, "Comment" })
            end
          end
        end
      end
    end
    table.insert(lines, "")

    vim.bo[buf].modifiable = true
    vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
    vim.bo[buf].modifiable = false

    local ns = vim.api.nvim_create_namespace("MinimalPillHubHL")
    vim.api.nvim_buf_clear_namespace(buf, ns, 0, -1)
    for _, sp in ipairs(spans) do
      pcall(vim.api.nvim_buf_add_highlight, buf, ns, sp[4], sp[1], sp[2], sp[3])
    end

    -- Live preview while arrowing in t: theme mode
    local sel = items[selected]
    if sel and sel.theme_id then
      previewed_theme = true
      local te = require("minimal_themes").ThemeEngine
      if vim.g.colors_name ~= sel.theme_id then
        pcall(te.apply_theme, sel.theme_id)
      end
    end
  end

  local function confirm()
    local target = items[selected]
    if not target or not target.run then
      close_fn(false)
      return
    end
    if previewed_theme and not target.theme_id and prev_theme then
      local ok_t, tm = pcall(require, "minimal_themes")
      if ok_t and tm.ThemeEngine then
        pcall(tm.ThemeEngine.apply_theme, prev_theme)
      end
    end
    previewed_theme = false
    close_fn(true)
    vim.schedule(function()
      pcall(target.run)
    end)
  end

  local pickers = require("minimal_pickers")
  sb = pickers.make_searchbar(initial_text or "", function()
    selected = 1
    scroll_top = 1
    render()
  end)
  pickers.bind_searchbar_keys(buf, sb)

  local modes = { "n", "i", "s", "v" }
  vim.keymap.set(modes, "<Esc>", function() close_fn(false) end, { buffer = buf, nowait = true })
  vim.keymap.set(modes, "<C-c>", function() close_fn(false) end, { buffer = buf, nowait = true })
  vim.keymap.set(modes, "<M-Space>", function() close_fn(false) end, { buffer = buf, nowait = true })
  vim.keymap.set(modes, "<CR>", confirm, { buffer = buf, nowait = true })
  vim.keymap.set(modes, "<Up>", function()
    if #items > 0 then selected = ((selected - 2) % #items) + 1; render() end
  end, { buffer = buf, nowait = true })
  vim.keymap.set(modes, "<C-p>", function()
    if #items > 0 then selected = ((selected - 2) % #items) + 1; render() end
  end, { buffer = buf, nowait = true })
  vim.keymap.set(modes, "<Down>", function()
    if #items > 0 then selected = (selected % #items) + 1; render() end
  end, { buffer = buf, nowait = true })
  vim.keymap.set(modes, "<C-n>", function()
    if #items > 0 then selected = (selected % #items) + 1; render() end
  end, { buffer = buf, nowait = true })
  vim.keymap.set(modes, "<LeftMouse>", function()
    local ok_m, mp = pcall(vim.fn.getmousepos)
    if ok_m and mp and mp.winid == win then
      local idx = row_map[mp.line]
      if idx then
        selected = idx
        confirm()
      end
    else
      close_fn(false)
    end
  end, { buffer = buf, nowait = true })

  render()
end

-- Global shortcut & command
vim.keymap.set({ "n", "i", "v", "s", "t" }, "<M-Space>", function()
  M.open()
end, { desc = "Open Minimal Pill Hub" })
vim.api.nvim_create_user_command("Pill", function(opts)
  M.open(opts.args or "")
end, { nargs = "?" })

_G.minimal_pill = M
return M
