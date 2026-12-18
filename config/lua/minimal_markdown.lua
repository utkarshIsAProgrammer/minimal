-- =============================================================================
-- MINIMAL CODE EDITOR - LAZY MARKDOWN SUITE (loaded on first .md buffer)
-- =============================================================================
local M = {}

local md_ns = vim.api.nvim_create_namespace("minimal_markdown_visuals")

local core_utils = require("minimal_core_utils")
local safe_autocmd = core_utils.safe_autocmd
local find_editor_win = core_utils.find_editor_win
local minimal_prefs = require("minimal_prefs")
local minimal_ui_state = require("minimal_ui_state")

M.apply_markdown_highlights = function()
  local is_light = (vim.o.background == "light")
  local function copy_fg(target, fallback_fg, extra)
    local hl = vim.api.nvim_get_hl(0, { name = target, link = false })
    local fg = (hl and hl.fg) or fallback_fg
    local def = vim.tbl_extend("force", { fg = fg }, extra or {})
    return def
  end

  -- Distinct heading colors (linking/extending active theme)
  vim.api.nvim_set_hl(0, "MinimalMdH1", copy_fg("@markup.heading.1", is_light and "#2468c8" or "#61afef", { bold = true }))
  vim.api.nvim_set_hl(0, "MinimalMdH2", copy_fg("@markup.heading.2", is_light and "#2d7d46" or "#98c379", { bold = true }))
  vim.api.nvim_set_hl(0, "MinimalMdH3", copy_fg("@markup.heading.3", is_light and "#9e6b12" or "#e5c07b", { bold = true }))
  vim.api.nvim_set_hl(0, "MinimalMdH4", copy_fg("@markup.heading.4", is_light and "#7c47c2" or "#cba6f7", { bold = true }))
  vim.api.nvim_set_hl(0, "MinimalMdH5", copy_fg("@markup.heading.5", is_light and "#c75b28" or "#fab387", { bold = true }))
  vim.api.nvim_set_hl(0, "MinimalMdH6", copy_fg("@markup.heading.6", is_light and "#177d78" or "#89dceb", { bold = true }))

  if is_light then
    vim.api.nvim_set_hl(0, "MinimalMdH1Bg", { bg = "#ebf2fc", blend = 0 })
    vim.api.nvim_set_hl(0, "MinimalMdH2Bg", { bg = "#eaf6ed", blend = 0 })
    vim.api.nvim_set_hl(0, "MinimalMdCodeBlock", { bg = "#f1f4f9", blend = 0 })
    vim.api.nvim_set_hl(0, "MinimalMdCodeLang", { fg = "#0052cc", bg = "#e3e8f2", bold = true, blend = 0 })
    vim.api.nvim_set_hl(0, "MinimalMdQuoteBar", { fg = "#0052cc", bold = true })
    vim.api.nvim_set_hl(0, "MinimalMdRule", { fg = "#c4cddb" })
    vim.api.nvim_set_hl(0, "MinimalMdBullet", { fg = "#944a00", bold = true })
    vim.api.nvim_set_hl(0, "MinimalMdCheckboxTodo", { fg = "#944a00", bold = true })
    vim.api.nvim_set_hl(0, "MinimalMdCheckboxDone", { fg = "#0e6b27", bold = true })
    vim.api.nvim_set_hl(0, "MinimalMdDoneText", { fg = "#525b68", strikethrough = true })
    vim.api.nvim_set_hl(0, "MinimalMdTableBorder", { fg = "#0052cc" })
    vim.api.nvim_set_hl(0, "MinimalMdTableHead", { fg = "#9a3400", bold = true })

    vim.api.nvim_set_hl(0, "MinimalMdCalloutNote", { fg = "#0052cc", bold = true })
    vim.api.nvim_set_hl(0, "MinimalMdCalloutTip", { fg = "#0e6b27", bold = true })
    vim.api.nvim_set_hl(0, "MinimalMdCalloutImportant", { fg = "#6d28d9", bold = true })
    vim.api.nvim_set_hl(0, "MinimalMdCalloutWarning", { fg = "#944a00", bold = true })
    vim.api.nvim_set_hl(0, "MinimalMdCalloutCaution", { fg = "#d1152c", bold = true })
  else
    vim.api.nvim_set_hl(0, "MinimalMdH1Bg", { bg = "#152030", blend = 0 })
    vim.api.nvim_set_hl(0, "MinimalMdH2Bg", { bg = "#14221d", blend = 0 })
    vim.api.nvim_set_hl(0, "MinimalMdCodeBlock", { bg = "#131620", blend = 0 })
    vim.api.nvim_set_hl(0, "MinimalMdCodeLang", { fg = "#61afef", bg = "#1f2433", bold = true, blend = 0 })
    vim.api.nvim_set_hl(0, "MinimalMdQuoteBar", { fg = "#61afef", bold = true })
    vim.api.nvim_set_hl(0, "MinimalMdRule", { fg = "#3e4451" })
    vim.api.nvim_set_hl(0, "MinimalMdBullet", { fg = "#e5c07b", bold = true })
    vim.api.nvim_set_hl(0, "MinimalMdCheckboxTodo", { fg = "#e5c07b", bold = true })
    vim.api.nvim_set_hl(0, "MinimalMdCheckboxDone", { fg = "#98c379", bold = true })
    vim.api.nvim_set_hl(0, "MinimalMdDoneText", { fg = "#5c6370", strikethrough = true })
    vim.api.nvim_set_hl(0, "MinimalMdTableBorder", { fg = "#61afef" })
    vim.api.nvim_set_hl(0, "MinimalMdTableHead", { fg = "#e5c07b", bold = true })

    -- GitHub Callouts
    vim.api.nvim_set_hl(0, "MinimalMdCalloutNote", { fg = "#61afef", bold = true })
    vim.api.nvim_set_hl(0, "MinimalMdCalloutTip", { fg = "#98c379", bold = true })
    vim.api.nvim_set_hl(0, "MinimalMdCalloutImportant", { fg = "#cba6f7", bold = true })
    vim.api.nvim_set_hl(0, "MinimalMdCalloutWarning", { fg = "#fab387", bold = true })
    vim.api.nvim_set_hl(0, "MinimalMdCalloutCaution", { fg = "#f38ba8", bold = true })
  end
end

local md_heading_icons = { "󰲡 ", "󰲣 ", "󰲥 ", "󰲧 ", "󰲩 ", "󰲫 " }
local md_bullets = { "•", "◦", "▪" }
local md_callouts = {
  NOTE = { icon = "󰋽 Note", hl = "MinimalMdCalloutNote" },
  TIP = { icon = "󰌶 Tip", hl = "MinimalMdCalloutTip" },
  IMPORTANT = { icon = "󰅾 Important", hl = "MinimalMdCalloutImportant" },
  WARNING = { icon = "󰀪 Warning", hl = "MinimalMdCalloutWarning" },
  CAUTION = { icon = "󰳦 Caution", hl = "MinimalMdCalloutCaution" },
}

local cached_md_devicons = nil
local function get_md_devicons()
  if cached_md_devicons == nil then
    local ok_dev, d = pcall(require, "nvim-web-devicons")
    cached_md_devicons = ok_dev and d or false
  end
  return cached_md_devicons or nil
end

local function render_md_line(buf, i, line, next_line, cur_row, fence_state)
  if type(fence_state) ~= "table" then
    fence_state = nil
  end
  local r = i - 1
  local is_cur = (i == cur_row)

  if fence_state and fence_state.open then
    pcall(vim.api.nvim_buf_set_extmark, buf, md_ns, r, 0, {
      line_hl_group = "MinimalMdCodeBlock",
      priority = 80,
    })
    local lang = fence_state.lang
    if lang and lang ~= "" and not is_cur then
      local icon = "󰅪 "
      local icon_hl = "MinimalMdCodeLang"
      local devicons = get_md_devicons()
      if devicons then
        local d_icon, d_hl = devicons.get_icon_by_filetype(lang, { default = false })
        if not d_icon then
          d_icon, d_hl = devicons.get_icon(lang, lang, { default = false })
        end
        if d_icon then
          icon = d_icon .. " "
          if d_hl and d_hl ~= "" then icon_hl = d_hl end
        end
      end
      pcall(vim.api.nvim_buf_set_extmark, buf, md_ns, r, 0, {
        virt_text = {
          { "  " .. icon, icon_hl },
          { lang .. " ", "MinimalMdCodeLang" },
        },
        virt_text_pos = "eol",
        priority = 110,
      })
    end
    return
  elseif fence_state and fence_state.inside then
    pcall(vim.api.nvim_buf_set_extmark, buf, md_ns, r, 0, {
      line_hl_group = "MinimalMdCodeBlock",
      priority = 80,
    })
    return
  end

  local hashes, _ = line:match("^(#+)%s+(.*)$")
  if hashes and #hashes <= 6 then
    local lvl = #hashes
    local hl_name = "MinimalMdH" .. lvl
    if lvl == 1 then
      pcall(vim.api.nvim_buf_set_extmark, buf, md_ns, r, 0, {
        line_hl_group = "MinimalMdH1Bg",
        priority = 75,
      })
    elseif lvl == 2 then
      pcall(vim.api.nvim_buf_set_extmark, buf, md_ns, r, 0, {
        line_hl_group = "MinimalMdH2Bg",
        priority = 75,
      })
    end
    pcall(vim.api.nvim_buf_set_extmark, buf, md_ns, r, 0, {
      end_col = #line,
      hl_group = hl_name,
      priority = 120,
    })
    if not is_cur then
      pcall(vim.api.nvim_buf_set_extmark, buf, md_ns, r, 0, {
        end_col = #hashes + 1,
        conceal = "",
        virt_text = { { md_heading_icons[lvl] or "# ", hl_name } },
        virt_text_pos = "inline",
        priority = 130,
      })
    end
  elseif line:match("^%s*([%-%*_])%s*%1%s*%1[%s%-%*_]*$") then
    if not is_cur then
      pcall(vim.api.nvim_buf_set_extmark, buf, md_ns, r, 0, {
        end_col = #line,
        conceal = "",
        virt_text = { { string.rep("─", 56), "MinimalMdRule" } },
        virt_text_pos = "inline",
        priority = 110,
      })
    else
      pcall(vim.api.nvim_buf_set_extmark, buf, md_ns, r, 0, {
        end_col = #line,
        hl_group = "MinimalMdRule",
        priority = 110,
      })
    end
  else
    local bindent, _, bstate, brest = line:match("^(%s*)([%-%*%+])%s+%[([ xX%-])%]%s*(.*)$")
    if bindent then
      local box_start = #bindent
      local box_end = #bindent + 5
      local done = (bstate == "x" or bstate == "X")
      local icon = done and "󰱒 " or "󰄱 "
      local box_hl = done and "MinimalMdCheckboxDone" or "MinimalMdCheckboxTodo"

      if not is_cur then
        pcall(vim.api.nvim_buf_set_extmark, buf, md_ns, r, box_start, {
          end_col = math.min(#line, box_end + 1),
          conceal = "",
          virt_text = { { icon, box_hl } },
          virt_text_pos = "inline",
          priority = 130,
        })
      else
        pcall(vim.api.nvim_buf_set_extmark, buf, md_ns, r, box_start, {
          end_col = math.min(#line, box_end),
          hl_group = box_hl,
          priority = 130,
        })
      end

      if done and brest ~= "" then
        pcall(vim.api.nvim_buf_set_extmark, buf, md_ns, r, math.min(#line, box_end), {
          end_col = #line,
          hl_group = "MinimalMdDoneText",
          priority = 115,
        })
      end
    else
      local uindent, _ = line:match("^(%s*)([%-%*%+])%s+")
      if uindent then
        local depth = math.min(3, math.floor(#uindent / 2) + 1)
        local glyph = md_bullets[depth] or "•"
        local mcol = #uindent
        if not is_cur then
          pcall(vim.api.nvim_buf_set_extmark, buf, md_ns, r, mcol, {
            end_col = mcol + 1,
            conceal = "",
            virt_text = { { glyph, "MinimalMdBullet" } },
            virt_text_pos = "inline",
            priority = 125,
          })
        else
          pcall(vim.api.nvim_buf_set_extmark, buf, md_ns, r, mcol, {
            end_col = mcol + 1,
            hl_group = "MinimalMdBullet",
            priority = 125,
          })
        end
      end
    end

    local qindent, qrest = line:match("^(%s*)>(.*)$")
    if qindent then
      local qcol = #qindent
      local tag = qrest:match("^%s*%[!([A-Z]+)%]")
      local callout = tag and md_callouts[tag] or nil
      local bar_hl = callout and callout.hl or "MinimalMdQuoteBar"
      if not is_cur then
        pcall(vim.api.nvim_buf_set_extmark, buf, md_ns, r, qcol, {
          end_col = qcol + 1,
          conceal = "",
          virt_text = { { "▎", bar_hl } },
          virt_text_pos = "inline",
          priority = 125,
        })
        if callout then
          local ts, te = line:find("%[![A-Z]+%]")
          if ts and te then
            pcall(vim.api.nvim_buf_set_extmark, buf, md_ns, r, ts - 1, {
              end_col = te,
              conceal = "",
              virt_text = { { callout.icon, callout.hl } },
              virt_text_pos = "inline",
              priority = 135,
            })
          end
        end
      else
        pcall(vim.api.nvim_buf_set_extmark, buf, md_ns, r, qcol, {
          end_col = qcol + 1,
          hl_group = bar_hl,
          priority = 125,
        })
      end
    end

    if line:match("^%s*|.*|%s*$") then
      local is_delim = line:match("^%s*|[:%-%s|]+|%s*$") ~= nil
      local is_header = (not is_delim) and ((next_line or ""):match("^%s*|[:%-%s|]+|%s*$") ~= nil)
      if is_delim then
        pcall(vim.api.nvim_buf_set_extmark, buf, md_ns, r, 0, {
          end_col = #line,
          hl_group = "MinimalMdTableBorder",
          priority = 115,
        })
      else
        if is_header then
          pcall(vim.api.nvim_buf_set_extmark, buf, md_ns, r, 0, {
            end_col = #line,
            hl_group = "MinimalMdTableHead",
            priority = 110,
          })
        end
        local pos = 1
        while true do
          local p = line:find("|", pos, true)
          if not p then break end
          pcall(vim.api.nvim_buf_set_extmark, buf, md_ns, r, p - 1, {
            end_col = p,
            hl_group = "MinimalMdTableBorder",
            priority = 125,
          })
          pos = p + 1
        end
      end
    end
  end
end

local md_cache = {}
local _md_debounce_timers = {}
local function md_debounce_render(b)
  local t = _md_debounce_timers[b]
  if not t then
    t = (vim.uv or vim.loop).new_timer()
    _md_debounce_timers[b] = t
  end
  if t then
    pcall(t.stop, t)
    pcall(t.start, t, 80, 0, vim.schedule_wrap(function()
      if vim.api.nvim_buf_is_valid(b) then M.render_markdown_visuals(b) end
    end))
  end
end

safe_autocmd({ "BufWipeout", "BufDelete" }, {
  callback = function(ev)
    md_cache[ev.buf] = nil
    local t = _md_debounce_timers[ev.buf]
    if t then
      pcall(t.stop, t)
      pcall(t.close, t)
      _md_debounce_timers[ev.buf] = nil
    end
  end,
})

M.render_markdown_visuals = function(buf, force_full)
  buf = (buf and buf ~= 0) and buf or vim.api.nvim_get_current_buf()
  if not vim.api.nvim_buf_is_valid(buf) or vim.bo[buf].filetype ~= "markdown" then return end
  if vim.b[buf].minimal_notes_buf then return end

  local line_count = vim.api.nvim_buf_line_count(buf)
  if line_count > 4000 then
    vim.api.nvim_buf_clear_namespace(buf, md_ns, 0, -1)
    return
  end

  local cur_row = -1
  local cur_win = vim.api.nvim_get_current_win()
  if cur_win and vim.api.nvim_win_is_valid(cur_win) and vim.api.nvim_win_get_buf(cur_win) == buf then
    cur_row = vim.api.nvim_win_get_cursor(cur_win)[1]
  end

  local tick = vim.api.nvim_buf_get_changedtick(buf)
  local cache = md_cache[buf]
  local prev_tick = cache and cache.last_tick
  local prev_row = cache and cache.last_row
  local fence_map = cache and cache.fence_map

  local _in_view = true
  if cache and cache.view_top and prev_tick == tick then
    _in_view = cur_row >= cache.view_top and cur_row <= cache.view_bot
  end

  -- Fast O(1) path on pure cursor movement without buffer edits
  if not force_full and _in_view and prev_tick == tick and type(fence_map) == "table" then
    if prev_row == cur_row then return end
    for _, row_idx in ipairs({ prev_row, cur_row }) do
      if row_idx and row_idx >= 1 and row_idx <= line_count then
        vim.api.nvim_buf_clear_namespace(buf, md_ns, row_idx - 1, row_idx)
        local pair = vim.api.nvim_buf_get_lines(buf, row_idx - 1, math.min(line_count, row_idx + 1), false)
        local f_entry = fence_map[row_idx]
        if type(f_entry) ~= "table" then f_entry = nil end
        render_md_line(buf, row_idx, pair[1] or "", pair[2] or "", cur_row, f_entry)
      end
    end
    cache.last_row = cur_row
    return
  end

  -- Viewport culling: fence state is computed for all lines (cheap prefix
  -- matches), but extmarks are only created for the visible range + margin.
  local view_top, view_bot = 1, line_count
  local _wins = vim.fn.win_findbuf(buf)
  local _win = _wins[1]
  if _win and vim.api.nvim_win_is_valid(_win) then
    local _v = vim.api.nvim_win_call(_win, function()
      return { vim.fn.line("w0"), vim.fn.line("w$") }
    end)
    if _v and _v[1] and _v[2] then
      view_top = math.max(1, _v[1] - 30)
      view_bot = math.min(line_count, _v[2] + 30)
    end
  end
  local _old_top = (cache and cache.view_top) or 1
  local _old_bot = (cache and cache.view_bot) or 0
  vim.api.nvim_buf_clear_namespace(buf, md_ns, math.min(view_top, _old_top) - 1, math.max(view_bot, _old_bot))

  local lines = vim.api.nvim_buf_get_lines(buf, 0, -1, false)
  local in_fence = false
  local fence_char = nil
  local fence_len = 0
  fence_map = {}

  for i, line in ipairs(lines) do
    local _, fseq, info = line:match("^(%s*)(```+)(.*)$")
    if not fseq then
      _, fseq, info = line:match("^(%s*)(~~~+)(.*)$")
    end

    local fstate = nil
    if fseq and not in_fence then
      in_fence = true
      fence_char = fseq:sub(1, 1)
      fence_len = #fseq
      local lang = vim.trim(info or ""):match("^(%S+)")
      fstate = { open = true, lang = lang }
    elseif in_fence then
      fstate = { inside = true }
      local close_pat = "^%s*" .. string.rep(fence_char, fence_len) .. "+%s*$"
      if line:match(close_pat) then
        in_fence = false
        fence_char = nil
        fence_len = 0
      end
    end
    fence_map[i] = fstate
    if i >= view_top and i <= view_bot then
      render_md_line(buf, i, line, lines[i + 1] or "", cur_row, fstate)
    end
  end

  md_cache[buf] = {
    last_tick = tick,
    last_row = cur_row,
    fence_map = fence_map,
    view_top = view_top,
    view_bot = view_bot,
  }
  vim.b[buf]._md_fence_map = nil
  vim.b[buf]._md_last_tick = nil
  vim.b[buf]._md_last_row = nil
end

M.md_toggle_checkbox = function()
  local row = vim.api.nvim_win_get_cursor(0)[1]
  local line = vim.api.nvim_get_current_line()
  local updated = line
  if line:match("^%s*[%-%*%+]%s+%[ %]") then
    updated = line:gsub("^(%s*[%-%*%+]%s+)%[ %]", "%1[x]", 1)
  elseif line:match("^%s*[%-%*%+]%s+%[[xX]%]") then
    updated = line:gsub("^(%s*[%-%*%+]%s+)%[[xX]%]", "%1[ ]", 1)
  elseif line:match("^%s*[%-%*%+]%s+") then
    updated = line:gsub("^(%s*[%-%*%+]%s+)", "%1[ ] ", 1)
  else
    updated = line:gsub("^(%s*)", "%1- [ ] ", 1)
  end
  if updated ~= line then
    vim.api.nvim_set_current_line(updated)
    M.render_markdown_visuals(0)
  end
end

M.md_wrap_text = function(prefix, suffix)
  suffix = suffix or prefix
  local mode = vim.api.nvim_get_mode().mode
  if mode:match("^[vVsS\x16]") then
    -- Wrap active visual/select range cleanly
    local p1 = vim.fn.getpos("v")
    local p2 = vim.fn.getpos(".")
    local r1, c1 = p1[2], p1[3]
    local r2, c2 = p2[2], p2[3]
    if r1 > r2 or (r1 == r2 and c1 > c2) then
      r1, r2 = r2, r1
      c1, c2 = c2, c1
    end
    if r1 == r2 then
      local line = vim.api.nvim_buf_get_lines(0, r1 - 1, r1, false)[1] or ""
      local sel_end = math.min(#line, mode:match("^[sS]") and (c2 - 1) or c2)
      if sel_end >= c1 then
        local selected = line:sub(c1, sel_end)
        local wrapped = prefix .. selected .. suffix
        local new_line = line:sub(1, c1 - 1) .. wrapped .. line:sub(sel_end + 1)
        vim.api.nvim_buf_set_lines(0, r1 - 1, r1, false, { new_line })
        vim.cmd("stopinsert")
        vim.api.nvim_win_set_cursor(0, { r1, c1 - 1 + #wrapped })
        pcall(vim.cmd, "startinsert")
        return
      end
    end
  end

  -- Wrap or unwrap word under cursor
  local cur = vim.api.nvim_win_get_cursor(0)
  local row, col = cur[1], cur[2]
  local line = vim.api.nvim_get_current_line()
  local s_col = col + 1
  local e_col = col
  while s_col > 1 and not line:sub(s_col - 1, s_col - 1):match("%s") do
    s_col = s_col - 1
  end
  while e_col < #line and not line:sub(e_col + 1, e_col + 1):match("%s") do
    e_col = e_col + 1
  end
  if e_col >= s_col then
    local word = line:sub(s_col, e_col)
    local new_word
    if #word > (#prefix + #suffix) and word:sub(1, #prefix) == prefix and word:sub(-#suffix) == suffix then
      new_word = word:sub(#prefix + 1, #word - #suffix)
    else
      new_word = prefix .. word .. suffix
    end
    local new_line = line:sub(1, s_col - 1) .. new_word .. line:sub(e_col + 1)
    vim.api.nvim_set_current_line(new_line)
    vim.api.nvim_win_set_cursor(0, { row, math.min(#new_line, col + #prefix) })
  else
    local new_line = line:sub(1, col) .. prefix .. suffix .. line:sub(col + 1)
    vim.api.nvim_set_current_line(new_line)
    vim.api.nvim_win_set_cursor(0, { row, col + #prefix })
  end
end

M.md_smart_enter = function()
  local cur = vim.api.nvim_win_get_cursor(0)
  local row, col = cur[1], cur[2]
  local line = vim.api.nvim_get_current_line()

  -- Only apply list continuation when cursor is at/near end of list line
  local indent, marker, rest
  indent, marker, rest = line:match("^(%s*)([%-%*%+]%s+%[[ xX%-]%]%s+)(.*)$")
  if indent then
    if vim.trim(rest) == "" then
      vim.api.nvim_set_current_line("")
      vim.api.nvim_win_set_cursor(0, { row, 0 })
      return
    elseif col >= #line - 1 then
      local next_prefix = indent .. marker:gsub("%[[xX%-]%]", "[ ]")
      local before = line:sub(1, col)
      local after = line:sub(col + 1)
      vim.api.nvim_buf_set_lines(0, row - 1, row, false, { before, next_prefix .. after })
      vim.api.nvim_win_set_cursor(0, { row + 1, #next_prefix })
      return
    end
  end

  indent, marker, rest = line:match("^(%s*)([%-%*%+]%s+)(.*)$")
  if indent then
    if vim.trim(rest) == "" then
      vim.api.nvim_set_current_line("")
      vim.api.nvim_win_set_cursor(0, { row, 0 })
      return
    elseif col >= #line - 1 then
      local next_prefix = indent .. marker
      local before = line:sub(1, col)
      local after = line:sub(col + 1)
      vim.api.nvim_buf_set_lines(0, row - 1, row, false, { before, next_prefix .. after })
      vim.api.nvim_win_set_cursor(0, { row + 1, #next_prefix })
      return
    end
  end

  local num_indent, num_str, num_sep, num_rest = line:match("^(%s*)(%d+)([%.%)])%s+(.*)$")
  if num_indent then
    if vim.trim(num_rest) == "" then
      vim.api.nvim_set_current_line("")
      vim.api.nvim_win_set_cursor(0, { row, 0 })
      return
    elseif col >= #line - 1 then
      local next_num = (tonumber(num_str) or 1) + 1
      local next_prefix = num_indent .. tostring(next_num) .. num_sep .. " "
      local before = line:sub(1, col)
      local after = line:sub(col + 1)
      vim.api.nvim_buf_set_lines(0, row - 1, row, false, { before, next_prefix .. after })
      vim.api.nvim_win_set_cursor(0, { row + 1, #next_prefix })
      return
    end
  end

  -- Default newline
  local cr = vim.api.nvim_replace_termcodes("<CR>", true, false, true)
  vim.api.nvim_feedkeys(cr, "n", false)
end

M.md_open_link = function()
  local line = vim.api.nvim_get_current_line()
  local col = vim.api.nvim_win_get_cursor(0)[2] + 1
  local target = nil

  -- Find [label](target) enclosing cursor first, or first on line
  local pos = 1
  while true do
    local s, e, dest = line:find("%b[]%(([^)%s]+)%)", pos)
    if not s then break end
    if not target or (col >= s and col <= e) then
      target = dest
      if col >= s and col <= e then break end
    end
    pos = e + 1
  end

  if not target then
    target = line:match("https?://[^%s%)%>\"']+")
  end

  if not target then
    vim.notify("No Markdown link found on current line", vim.log.levels.INFO)
    return
  end

  if target:match("^https?://") then
    if vim.fn.has("win32") == 1 then
      vim.fn.jobstart({ "cmd.exe", "/c", "start", "", target }, { detach = true })
    else
      vim.fn.jobstart({ "xdg-open", target }, { detach = true })
    end
    vim.notify("Opening URL: " .. target, vim.log.levels.INFO)
    return
  end

  -- Local file link (with optional #heading anchor)
  local fpath, anchor = target:match("^([^#]+)#?(.*)$")
  if fpath == "" and anchor ~= "" then
    -- Same-file heading jump (#section)
    local slug = anchor:lower():gsub("[^%w%-%s]", ""):gsub("%s+", "-")
    for idx, l in ipairs(vim.api.nvim_buf_get_lines(0, 0, -1, false)) do
      local h = l:match("^#+%s+(.*)$")
      if h then
        local hsl = h:lower():gsub("[^%w%-%s]", ""):gsub("%s+", "-")
        if hsl == slug then
          vim.api.nvim_win_set_cursor(0, { idx, 0 })
          vim.cmd("normal! zz")
          return
        end
      end
    end
    return
  end

  local cur_dir = vim.fn.expand("%:p:h")
  local resolved = fpath:match("^/") and fpath or (cur_dir .. "/" .. fpath)
  if vim.fn.filereadable(resolved) == 1 then
    vim.cmd("silent! edit " .. vim.fn.fnameescape(resolved))
    if anchor and anchor ~= "" then
      local slug = anchor:lower():gsub("[^%w%-%s]", ""):gsub("%s+", "-")
      for idx, l in ipairs(vim.api.nvim_buf_get_lines(0, 0, -1, false)) do
        local h = l:match("^#+%s+(.*)$")
        if h and h:lower():gsub("[^%w%-%s]", ""):gsub("%s+", "-") == slug then
          vim.api.nvim_win_set_cursor(0, { idx, 0 })
          break
        end
      end
    end
    pcall(vim.cmd, "startinsert")
  else
    vim.notify("Linked file not found: " .. resolved, vim.log.levels.WARN)
  end
end

M.md_align_tables = function()
  local buf = vim.api.nvim_get_current_buf()
  local lines = vim.api.nvim_buf_get_lines(buf, 0, -1, false)
  local changed = false
  local i = 1
  while i <= #lines do
    if lines[i]:match("^%s*|.*|%s*$") then
      local j = i
      while j <= #lines and lines[j]:match("^%s*|.*|%s*$") do
        j = j + 1
      end
      j = j - 1
      if j > i then
        local rows = {}
        local col_widths = {}
        for k = i, j do
          local cells = {}
          local raw = lines[k]:gsub("^%s*|", ""):gsub("|%s*$", "")
          for cell in (raw .. "|"):gmatch("([^|]*)|") do
            local trimmed = vim.trim(cell)
            table.insert(cells, trimmed)
            local idx = #cells
            local w = vim.fn.strdisplaywidth(trimmed)
            if not col_widths[idx] or w > col_widths[idx] then
              col_widths[idx] = math.max(3, w)
            end
          end
          table.insert(rows, { cells = cells, is_delim = (lines[k]:match("^%s*|[:%-%s|]+|%s*$") ~= nil) })
        end
        for offset, row_data in ipairs(rows) do
          local out_parts = {}
          for cidx = 1, #col_widths do
            local val = row_data.cells[cidx] or ""
            local w = col_widths[cidx]
            if row_data.is_delim then
              local left_c = val:match("^:") and ":" or ""
              local right_c = val:match(":$") and ":" or ""
              local dash_n = math.max(1, w - #left_c - #right_c)
              table.insert(out_parts, " " .. left_c .. string.rep("-", dash_n) .. right_c .. " ")
            else
              local cur_w = vim.fn.strdisplaywidth(val)
              table.insert(out_parts, " " .. val .. string.rep(" ", math.max(0, w - cur_w)) .. " ")
            end
          end
          local aligned = "|" .. table.concat(out_parts, "|") .. "|"
          if aligned ~= lines[i + offset - 1] then
            lines[i + offset - 1] = aligned
            changed = true
          end
        end
      end
      i = j + 1
    else
      i = i + 1
    end
  end
  if changed then
    vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
    M.render_markdown_visuals(buf)
    vim.notify("Table aligned", vim.log.levels.INFO)
  end
end

M.open_markdown_outline = function()
  local src_buf = vim.api.nvim_get_current_buf()
  local src_win = vim.api.nvim_get_current_win()
  if vim.bo[src_buf].filetype ~= "markdown" then
    vim.notify("Outline ready", vim.log.levels.INFO)
    return
  end

  local headings = {}
  local in_fence = false
  local fchar, flen = nil, 0
  for idx, l in ipairs(vim.api.nvim_buf_get_lines(src_buf, 0, -1, false)) do
    local fseq = l:match("^%s*(```+)") or l:match("^%s*(~~~+)")
    if fseq and not in_fence then
      in_fence = true
      fchar = fseq:sub(1, 1)
      flen = #fseq
    elseif in_fence then
      if l:match("^%s*" .. string.rep(fchar, flen) .. "+%s*$") then
        in_fence = false
      end
    else
      local hashes, text = l:match("^(#+)%s+(.*)$")
      if hashes and #hashes <= 6 then
        table.insert(headings, {
          level = #hashes,
          text = vim.trim(text),
          line = idx,
        })
      end
    end
  end

  if #headings == 0 then
    vim.notify("No headings found in this Markdown file", vim.log.levels.INFO)
    return
  end

  local buf = vim.api.nvim_create_buf(false, true)
  vim.b[buf].is_picker = true
  vim.bo[buf].buftype = "nofile"
  vim.bo[buf].bufhidden = "wipe"
  vim.bo[buf].undolevels = -1

  local ui = vim.api.nvim_list_uis()[1] or { width = 120, height = 40 }
  local width = math.min(68, math.max(46, ui.width - 6))
  local height = math.min(ui.height - 4, math.max(8, #headings + 4))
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
    title = string.format(" Markdown Outline (%d) ", #headings),
    title_pos = "center",
  })

  vim.cmd("stopinsert")
  vim.wo[win].cursorline = false
  vim.wo[win].wrap = false
  vim.wo[win].winhighlight = "Normal:NormalFloat,FloatBorder:FloatBorder"

  local function close_outline()
    pcall(vim.api.nvim_win_close, win, true)
    if vim.api.nvim_win_is_valid(src_win) then
      vim.api.nvim_set_current_win(src_win)
      pcall(vim.cmd, "startinsert")
    end
    minimal_ui_state.clear_active_menu(close_outline)
  end

  minimal_ui_state.register_active_menu(close_outline, win)
  minimal_ui_state.set_picker_cursor("FolderCursorHidden")

  local filtered = {}
  local selected_idx = 1
  local ns_id = vim.api.nvim_create_namespace("md_outline_hl")
  local sb = nil

  local function update_hl()
    if not vim.api.nvim_buf_is_valid(buf) or not vim.api.nvim_win_is_valid(win) then return end
    vim.api.nvim_buf_clear_namespace(buf, ns_id, 0, -1)
    pcall(vim.api.nvim_buf_add_highlight, buf, ns_id, "FolderPickerSearch", 0, 0, 10)
    pcall(vim.api.nvim_buf_add_highlight, buf, ns_id, "FolderPickerSep", 1, 0, -1)

    for i, item in ipairs(filtered) do
      local r = i + 2
      local hl = "MinimalMdH" .. math.min(6, item.level)
      pcall(vim.api.nvim_buf_add_highlight, buf, ns_id, hl, r, 0, -1)
    end

    if #filtered > 0 then
      if selected_idx > #filtered then selected_idx = #filtered end
      if selected_idx < 1 then selected_idx = 1 end
      local target_line = 3 + selected_idx
      pcall(vim.api.nvim_buf_set_extmark, buf, ns_id, target_line - 1, 0, {
        line_hl_group = "FolderPickerSelected",
        priority = 200,
      })
      pcall(vim.api.nvim_win_set_cursor, win, { target_line, 0 })
    end
  end

  local function render()
    if not vim.api.nvim_buf_is_valid(buf) then return end
    local query = sb and vim.trim(sb.get_text()):lower() or ""
    filtered = {}
    for _, h in ipairs(headings) do
      if query == "" or h.text:lower():find(query, 1, true) then
        table.insert(filtered, h)
      end
    end

    local search_line = sb and sb.get_display_line("  Search: ", "(filter headings...)") or "  Search: ▏ (filter headings...)"
    local sep_line = "  " .. string.rep("─", math.max(10, width - 4))
    local lines = { search_line, sep_line, "" }

    if #filtered == 0 then
      table.insert(lines, "   No matching headings")
    else
      for _, h in ipairs(filtered) do
        local indent = string.rep("  ", h.level - 1)
        local tag = md_heading_icons[h.level] or "#"
        table.insert(lines, string.format("   %s%s %s  (:%d)", indent, tag, h.text, h.line))
      end
    end

    vim.bo[buf].modifiable = true
    vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
    vim.bo[buf].modifiable = false
    update_hl()
  end

  local pickers_md = require("minimal_pickers")
  sb = pickers_md.make_searchbar("", function()
    selected_idx = 1
    render()
  end)
  pickers_md.bind_searchbar_keys(buf, sb)

  local function jump_selected()
    local item = filtered[selected_idx]
    close_outline()
    if item and vim.api.nvim_win_is_valid(src_win) then
      pcall(vim.api.nvim_win_set_cursor, src_win, { item.line, 0 })
      vim.cmd("normal! zz")
      pcall(vim.cmd, "startinsert")
    end
  end

  local function move_up()
    if #filtered == 0 then return end
    selected_idx = selected_idx - 1
    if selected_idx < 1 then selected_idx = #filtered end
    update_hl()
  end

  local function move_down()
    if #filtered == 0 then return end
    selected_idx = selected_idx + 1
    if selected_idx > #filtered then selected_idx = 1 end
    update_hl()
  end

  vim.keymap.set({ "n", "i", "s", "v" }, "<Up>", move_up, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "<C-p>", move_up, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "<Down>", move_down, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "<C-n>", move_down, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "<ScrollWheelUp>", move_up, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "<ScrollWheelDown>", move_down, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "<ScrollWheelLeft>", "<nop>", { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "<ScrollWheelRight>", "<nop>", { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "<LeftMouse>", function()
    local ok_m, mp = pcall(vim.fn.getmousepos)
    if ok_m and mp and mp.winid == win then
      local idx = mp.line - 3
      if idx >= 1 and idx <= #filtered then
        selected_idx = idx
        jump_selected()
      end
    else
      close_outline()
    end
  end, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "<CR>", jump_selected, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "<Esc>", close_outline, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "<C-c>", close_outline, { buffer = buf, nowait = true })
  safe_autocmd("WinLeave", { buffer = buf, once = true, callback = close_outline })

  render()
end

M.preview_markdown = function()
  local buf = vim.api.nvim_get_current_buf()
  if vim.bo[buf].filetype ~= "markdown" then
    vim.notify("Preview is available for Markdown (.md) files", vim.log.levels.INFO)
    return
  end

  local lines = vim.api.nvim_buf_get_lines(buf, 0, -1, false)
  local title = vim.fn.fnamemodify(vim.api.nvim_buf_get_name(buf), ":t")
  if title == "" then title = "Minimal Markdown Preview" end

  local function esc_html(s)
    return (s:gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;"):gsub('"', "&quot;"))
  end

  local function render_inline(s)
    s = esc_html(s)
    s = s:gsub("!%[([^%]]*)%]%(([^%)]+)%)", '<img alt="%1" src="%2" />')
    s = s:gsub("%[([^%]]+)%]%(([^%)]+)%)", '<a href="%2">%1</a>')
    s = s:gsub("`([^`]+)`", "<code>%1</code>")
    s = s:gsub("%*%*([^%*]+)%*%*", "<strong>%1</strong>")
    s = s:gsub("__([^_]+)__", "<strong>%1</strong>")
    s = s:gsub("%*([^%*]+)%*", "<em>%1</em>")
    s = s:gsub("~~([^~]+)~~", "<del>%1</del>")
    return s
  end

  local html = {}
  local in_code = false
  local in_ul = false
  local in_quote = false

  local function close_blocks()
    if in_ul then table.insert(html, "</ul>"); in_ul = false end
    if in_quote then table.insert(html, "</blockquote>"); in_quote = false end
  end

  local i = 1
  while i <= #lines do
    local l = lines[i]
    local fseq, info = l:match("^%s*(```+)(.*)$")
    if fseq and not in_code then
      close_blocks()
      in_code = true
      local lang = vim.trim(info or "")
      table.insert(html, '<pre><code class="language-' .. esc_html(lang) .. '">')
    elseif in_code and l:match("^%s*```+%s*$") then
      in_code = false
      table.insert(html, "</code></pre>")
    elseif in_code then
      table.insert(html, esc_html(l) .. "\n")
    elseif l:match("^%s*([%-%*_])%s*%1%s*%1[%s%-%*_]*$") then
      close_blocks()
      table.insert(html, "<hr />")
    elseif l:match("^(#+)%s+(.+)$") then
      close_blocks()
      local h, txt = l:match("^(#+)%s+(.+)$")
      local lvl = math.min(6, #h)
      table.insert(html, string.format("<h%d>%s</h%d>", lvl, render_inline(txt), lvl))
    elseif l:match("^%s*|.*|%s*$") then
      close_blocks()
      table.insert(html, "<table>")
      local is_header = true
      while i <= #lines and lines[i]:match("^%s*|.*|%s*$") do
        local row_l = lines[i]
        if row_l:match("^%s*|[:%-%s|]+|%s*$") then
          is_header = false
        else
          local tag = is_header and "th" or "td"
          table.insert(html, "<tr>")
          local raw = row_l:gsub("^%s*|", ""):gsub("|%s*$", "")
          for cell in (raw .. "|"):gmatch("([^|]*)|") do
            table.insert(html, "<" .. tag .. ">" .. render_inline(vim.trim(cell)) .. "</" .. tag .. ">")
          end
          table.insert(html, "</tr>")
          if is_header and not (lines[i + 1] or ""):match("^%s*|[:%-%s|]+|%s*$") then
            is_header = false
          end
        end
        i = i + 1
      end
      table.insert(html, "</table>")
      i = i - 1
    elseif l:match("^%s*>%s?(.*)$") then
      if in_ul then table.insert(html, "</ul>"); in_ul = false end
      if not in_quote then table.insert(html, "<blockquote>"); in_quote = true end
      local qtxt = l:match("^%s*>%s?(.*)$")
      table.insert(html, "<p>" .. render_inline(qtxt) .. "</p>")
    elseif l:match("^%s*[%-%*%+]%s+%[([ xX%-])%]%s*(.*)$") then
      if in_quote then table.insert(html, "</blockquote>"); in_quote = false end
      if not in_ul then table.insert(html, '<ul class="task-list">'); in_ul = true end
      local st, txt = l:match("^%s*[%-%*%+]%s+%[([ xX%-])%]%s*(.*)$")
      local chk = (st == "x" or st == "X") and ' checked disabled' or ' disabled'
      table.insert(html, '<li class="task"><input type="checkbox"' .. chk .. ' /> ' .. render_inline(txt) .. "</li>")
    elseif l:match("^%s*[%-%*%+]%s+(.*)$") then
      if in_quote then table.insert(html, "</blockquote>"); in_quote = false end
      if not in_ul then table.insert(html, "<ul>"); in_ul = true end
      local txt = l:match("^%s*[%-%*%+]%s+(.*)$")
      table.insert(html, "<li>" .. render_inline(txt) .. "</li>")
    elseif vim.trim(l) == "" then
      close_blocks()
    else
      close_blocks()
      table.insert(html, "<p>" .. render_inline(l) .. "</p>")
    end
    i = i + 1
  end
  close_blocks()
  if in_code then table.insert(html, "</code></pre>") end

  local uv = vim.uv or vim.loop
  local out_path = (vim.fn.has("win32") == 1)
    and ((uv and uv.os_tmpdir and uv.os_tmpdir() or vim.fn.stdpath("cache")) .. "\\minimal_md_preview.html")
    or "/tmp/minimal_md_preview.html"
  local full_html = string.format([[<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="utf-8" />
<meta name="viewport" content="width=device-width, initial-scale=1.0" />
<title>%s</title>
<style>
  body { background: #0e1017; color: #dce3ec; font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, sans-serif; line-height: 1.7; max-width: 860px; margin: 40px auto; padding: 0 24px; }
  h1, h2, h3, h4 { margin-top: 1.6em; margin-bottom: 0.6em; font-weight: 700; }
  h1 { color: #61afef; border-bottom: 1px solid #242a38; padding-bottom: 0.3em; }
  h2 { color: #98c379; border-bottom: 1px solid #1e2330; padding-bottom: 0.25em; }
  h3 { color: #e5c07b; }
  h4 { color: #cba6f7; }
  a { color: #61afef; text-decoration: none; }
  a:hover { text-decoration: underline; }
  code { background: #1a1f2b; color: #f38ba8; padding: 0.15em 0.4em; border-radius: 5px; font-family: "JetBrainsMono Nerd Font", monospace; font-size: 0.92em; }
  pre { background: #131722; border: 1px solid #232938; border-radius: 8px; padding: 14px 16px; overflow-x: auto; }
  pre code { background: none; color: #dce3ec; padding: 0; }
  blockquote { border-left: 4px solid #61afef; background: #141925; margin: 1em 0; padding: 0.6em 1em; color: #9aa5b8; border-radius: 0 6px 6px 0; }
  table { border-collapse: collapse; width: 100%%; margin: 1.2em 0; }
  th, td { border: 1px solid #2a3142; padding: 8px 12px; text-align: left; }
  th { background: #191e2b; color: #e5c07b; }
  hr { border: none; border-top: 1px solid #293040; margin: 2em 0; }
  ul.task-list { list-style: none; padding-left: 0.6em; }
  img { max-width: 100%%; border-radius: 8px; }
</style>
</head>
<body>
%s
</body>
</html>]], esc_html(title), table.concat(html, "\n"))

  local fh = io.open(out_path, "w")
  if fh then
    fh:write(full_html)
    fh:close()
    if vim.fn.has("win32") == 1 then
      vim.fn.jobstart({ "cmd.exe", "/c", "start", "", out_path }, { detach = true })
    else
      vim.fn.jobstart({ "xdg-open", out_path }, { detach = true })
    end
    vim.notify("Preview opened", vim.log.levels.INFO)
  end
end

vim.api.nvim_create_user_command("MdOutline", function() M.open_markdown_outline() end, {})
vim.api.nvim_create_user_command("MdPreview", function() M.toggle_markdown_preview() end, {})
vim.api.nvim_create_user_command("MdBrowserPreview", function() M.preview_markdown() end, {})
vim.api.nvim_create_user_command("MdToggleCheckbox", function() M.md_toggle_checkbox() end, {})
vim.api.nvim_create_user_command("MdTableAlign", function() M.md_align_tables() end, {})

M.apply_markdown_highlights()

M.setup_markdown_buffer = function(b)
  if not b or not vim.api.nvim_buf_is_valid(b) or vim.bo[b].filetype ~= "markdown" then return end
  if vim.b[b].minimal_notes_buf or vim.b[b].is_md_preview then return end
  vim.bo[b].tabstop = 2
  vim.bo[b].shiftwidth = 2
  vim.bo[b].expandtab = true

  local cur_win = vim.api.nvim_get_current_win()
  if cur_win and vim.api.nvim_win_is_valid(cur_win) and vim.api.nvim_win_get_buf(cur_win) == b and not vim.wo[cur_win].diff then
    vim.wo[cur_win].wrap = not (minimal_prefs.prefs and minimal_prefs.prefs.wrap == false)
    vim.wo[cur_win].linebreak = true
    vim.wo[cur_win].spell = not (minimal_prefs.prefs and minimal_prefs.prefs.spell_in_prose == false)
    vim.bo[b].spellcapcheck = ""
    local m0 = vim.fn.mode():sub(1, 1)
    vim.wo[cur_win].conceallevel = (m0 == "i" or m0 == "s") and 0 or 2
    vim.wo[cur_win].concealcursor = ""
  end

  -- Conceal + wrap + treesitter makes Neovim re-lay out concealed/wrapped
  -- lines on every keystroke, which made typing in markdown feel sluggish.
  -- Reveal raw markdown while in Insert mode (conceallevel=0) so edits stay
  -- fast, and restore the live-preview conceal when leaving Insert mode.
  if not vim.b[b].minimal_md_conceal_au then
    vim.b[b].minimal_md_conceal_au = true
    local grp = vim.api.nvim_create_augroup("MinimalMdConceal_" .. b, { clear = true })
    safe_autocmd("InsertEnter", {
      buffer = b,
      group = grp,
      callback = function()
        for _, w in ipairs(vim.fn.win_findbuf(b)) do
          if vim.api.nvim_win_is_valid(w) and not vim.wo[w].diff then
            pcall(function() vim.wo[w].conceallevel = 0 end)
          end
        end
      end,
    })
    safe_autocmd("InsertLeave", {
      buffer = b,
      group = grp,
      callback = function()
        for _, w in ipairs(vim.fn.win_findbuf(b)) do
          if vim.api.nvim_win_is_valid(w) and not vim.wo[w].diff then
            pcall(function() vim.wo[w].conceallevel = 2 end)
          end
        end
      end,
    })
  end

  if not vim.b[b].minimal_md_keys_set then
    vim.b[b].minimal_md_keys_set = true
    vim.keymap.set({ "i", "n", "v", "s" }, "<M-x>", function()
      local okc, chrome = pcall(require, "minimal_chrome")
      if okc and chrome and chrome._focus_state and chrome._focus_state.active and chrome.complete_focus_task then
        chrome.complete_focus_task()
      else
        M.md_toggle_checkbox()
      end
    end, { buffer = b, silent = true, desc = "Focus: Task Done / Toggle Checkbox" })
    vim.keymap.set({ "i", "n", "v", "s" }, "<M-b>", function() M.md_wrap_text("**", "**") end, { buffer = b, silent = true, desc = "Bold Markdown" })
    vim.keymap.set({ "i", "n", "v", "s" }, "<M-i>", function() M.md_wrap_text("*", "*") end, { buffer = b, silent = true, desc = "Italic Markdown" })
    vim.keymap.set({ "i", "n", "v", "s" }, "<M-e>", function() M.md_wrap_text("`", "`") end, { buffer = b, silent = true, desc = "Inline Code Markdown" })
    vim.keymap.set({ "i", "n", "v", "s" }, "<M-l>", function() M.md_wrap_text("[", "](url)") end, { buffer = b, silent = true, desc = "Insert Link Markdown" })
    vim.keymap.set({ "i", "n", "v", "s" }, "<M-m>", function() return M.open_markdown_outline() end, { buffer = b, silent = true, desc = "Markdown Outline" })
    vim.keymap.set({ "i", "n", "v", "s" }, "<M-p>", function() return M.toggle_markdown_preview() end, { buffer = b, silent = true, desc = "Markdown Preview" })
    -- Lazy wrappers: during boot the session-restore attach loop can call
    -- setup_markdown_buffer() before the module finishes loading; direct
    -- M.<fn> references are nil then and keymap.set rejects the map (which
    -- used to kill the whole module load and every :Md* command).
    vim.keymap.set({ "i", "n", "v", "s" }, "<M-o>", function() return M.md_open_link() end, { buffer = b, silent = true, desc = "Open Link" })
    vim.keymap.set("n", "gx", function() return M.md_open_link() end, { buffer = b, silent = true, desc = "Open Markdown Link" })
    vim.keymap.set("i", "<CR>", function() return M.md_smart_enter() end, { buffer = b, silent = true, desc = "Smart List Continuation" })
  end

  M.render_markdown_visuals(b)
end

safe_autocmd("FileType", {
  pattern = "markdown",
  callback = function(args)
    M.setup_markdown_buffer(args.buf)
  end,
})

safe_autocmd({ "BufEnter", "BufWinEnter", "TextChanged", "TextChangedI", "CursorMoved", "CursorMovedI", "WinScrolled" }, {
  pattern = { "*.md", "*.markdown" },
  callback = function(args)
    local b = args.buf
    if vim.api.nvim_buf_is_valid(b) and vim.bo[b].filetype == "markdown" then
      if not vim.b[b].minimal_md_keys_set then
        M.setup_markdown_buffer(b)
      else
        local ev = args.event
        if ev == "BufEnter" or ev == "BufWinEnter" then
          local win = vim.api.nvim_get_current_win()
          if win and vim.api.nvim_win_is_valid(win) and vim.api.nvim_win_get_buf(win) == b then
            local m1 = vim.fn.mode():sub(1, 1)
            local want_cl = (m1 == "i" or m1 == "s") and 0 or 2
            if vim.wo[win].conceallevel ~= want_cl then vim.wo[win].conceallevel = want_cl end
            if vim.wo[win].concealcursor ~= "" then vim.wo[win].concealcursor = "" end
          end
        end
        if ev == "WinScrolled" then
          local cache = md_cache[b]
          if cache and cache.view_top and cache.view_bot then
            local win = vim.api.nvim_get_current_win()
            if win and vim.api.nvim_win_is_valid(win) and vim.api.nvim_win_get_buf(win) == b then
              local top = vim.fn.line("w0", win)
              local bot = vim.fn.line("w$", win)
              if top >= cache.view_top and bot <= cache.view_bot then
                return
              end
            end
          end
          md_debounce_render(b)
        elseif ev == "TextChanged" or ev == "TextChangedI" or ev == "CursorMovedI" then
          -- In insert mode both TextChangedI and CursorMovedI fire per
          -- keystroke; always go through the debounce so typing in a
          -- markdown file never re-renders the viewport synchronously.
          md_debounce_render(b)
        elseif ev == "CursorMoved" then
          -- Cursor movement without edits is O(1) (two rows) when the
          -- cached render matches the buffer tick; otherwise debounce.
          local cache = md_cache[b]
          local tick = vim.api.nvim_buf_get_changedtick(b)
          if cache and cache.last_tick == tick then
            M.render_markdown_visuals(b)
          else
            md_debounce_render(b)
          end
        else
          M.render_markdown_visuals(b)
        end
      end
    end
  end,
})

safe_autocmd("ColorScheme", {
  callback = function()
    M.apply_markdown_highlights()
    for _, win in ipairs(vim.api.nvim_list_wins()) do
      if vim.api.nvim_win_is_valid(win) then
        local b = vim.api.nvim_win_get_buf(win)
        if vim.bo[b].filetype == "markdown" then
          M.render_markdown_visuals(b, true)
        end
      end
    end
  end,
})

M.markdown_preview_win = nil
M.markdown_preview_buf = nil
M.markdown_preview_src_buf = nil

local function render_preview_content(src_buf, target_buf)
  if not vim.api.nvim_buf_is_valid(src_buf) or not vim.api.nvim_buf_is_valid(target_buf) then return end
  local src_lines = vim.api.nvim_buf_get_lines(src_buf, 0, -1, false)
  local rendered = {}
  local h_icons = { "󰉫 ", "󰉬 ", "󰉭 ", "󰉮 ", "󰉯 ", "󰉰 " }

  for _, l in ipairs(src_lines) do
    local hashes, htext = l:match("^(#+)%s+(.*)$")
    if hashes and #hashes <= 6 then
      local idx = #hashes
      table.insert(rendered, h_icons[idx] .. htext)
    elseif l:match("^%s*[%-%*%+]%s+%[[xX]%]") then
      local content = l:gsub("^%s*[%-%*%+]%s+%[[xX]%]", "  ✔")
      table.insert(rendered, content)
    elseif l:match("^%s*[%-%*%+]%s+%[%s%]") then
      local content = l:gsub("^%s*[%-%*%+]%s+%[%s%]", "  󰄱")
      table.insert(rendered, content)
    elseif l:match("^%s*[%-%*%+]%s+") then
      local content = l:gsub("^%s*[%-%*%+]%s+", "  • ")
      table.insert(rendered, content)
    elseif l:match("^%s*>%s?(.*)$") then
      local qtxt = l:match("^%s*>%s?(.*)$")
      table.insert(rendered, "▎ " .. qtxt)
    elseif l:match("^%s*%-%-%-%s*$") or l:match("^%s*%*%*%*%s*$") then
      table.insert(rendered, string.rep("─", 40))
    else
      table.insert(rendered, l)
    end
  end

  vim.bo[target_buf].modifiable = true
  vim.api.nvim_buf_set_lines(target_buf, 0, -1, false, rendered)
  vim.bo[target_buf].modifiable = false
end

M.toggle_markdown_preview = function()
  if M.markdown_preview_timer then
    pcall(M.markdown_preview_timer.stop, M.markdown_preview_timer)
    pcall(M.markdown_preview_timer.close, M.markdown_preview_timer)
    M.markdown_preview_timer = nil
  end
  if M.markdown_preview_win and vim.api.nvim_win_is_valid(M.markdown_preview_win) then
    pcall(vim.api.nvim_win_close, M.markdown_preview_win, true)
    M.markdown_preview_win = nil
    M.markdown_preview_buf = nil
    M.markdown_preview_src_buf = nil
    return
  end

  local cur_buf = vim.api.nvim_get_current_buf()
  if vim.bo[cur_buf].filetype ~= "markdown" then
    vim.notify("Markdown preview ready", vim.log.levels.INFO)
    return
  end

  local pbuf = vim.api.nvim_create_buf(false, true)
  vim.b[pbuf].is_md_preview = true
  vim.bo[pbuf].buftype = "nofile"
  vim.bo[pbuf].bufhidden = "wipe"
  vim.bo[pbuf].filetype = "markdown"

  vim.cmd("silent! rightbelow vsplit")
  local pwin = vim.api.nvim_get_current_win()
  vim.api.nvim_win_set_buf(pwin, pbuf)
  vim.wo[pwin].wrap = true
  vim.wo[pwin].linebreak = true
  vim.wo[pwin].number = false
  vim.wo[pwin].relativenumber = false
  vim.wo[pwin].signcolumn = "no"
  vim.wo[pwin].winfixwidth = true

  M.markdown_preview_win = pwin
  M.markdown_preview_buf = pbuf
  M.markdown_preview_src_buf = cur_buf

  render_preview_content(cur_buf, pbuf)

  local group = vim.api.nvim_create_augroup("MdLivePreview_" .. cur_buf, { clear = true })
  local _prev_timer = (vim.uv or vim.loop).new_timer()
  M.markdown_preview_timer = _prev_timer
  local _prev_cb = vim.schedule_wrap(function()
    if M.markdown_preview_buf and vim.api.nvim_buf_is_valid(M.markdown_preview_buf) then
      render_preview_content(cur_buf, M.markdown_preview_buf)
    end
  end)
  safe_autocmd({ "TextChanged", "TextChangedI", "BufWritePost" }, {
    group = group,
    buffer = cur_buf,
    callback = function()
      if _prev_timer then
        pcall(_prev_timer.stop, _prev_timer)
        pcall(_prev_timer.start, _prev_timer, 150, 0, _prev_cb)
      end
    end,
  })

  safe_autocmd({ "BufWipeout", "BufDelete" }, {
    group = group,
    buffer = cur_buf,
    callback = function()
      if M.markdown_preview_timer then
        pcall(M.markdown_preview_timer.stop, M.markdown_preview_timer)
        pcall(M.markdown_preview_timer.close, M.markdown_preview_timer)
        M.markdown_preview_timer = nil
      end
      if M.markdown_preview_win and vim.api.nvim_win_is_valid(M.markdown_preview_win) then
        pcall(vim.api.nvim_win_close, M.markdown_preview_win, true)
        M.markdown_preview_win = nil
      end
    end,
  })

  local ed = find_editor_win()
  if ed and vim.api.nvim_win_is_valid(ed) then
    vim.api.nvim_set_current_win(ed)
  end
  pcall(vim.cmd, "startinsert")
end


M.loaded = true
_G.setup_markdown_buffer = M.setup_markdown_buffer

-- Attach to buffers already open when the module first loads (session
-- restore). Must run AFTER every M.* definition above, otherwise setup sees
-- nil functions and the whole module fails to load.
for _, existing_buf in ipairs(vim.api.nvim_list_bufs()) do
  if vim.api.nvim_buf_is_valid(existing_buf) and vim.bo[existing_buf].filetype == "markdown" then
    pcall(M.setup_markdown_buffer, existing_buf)
  end
end
return M
