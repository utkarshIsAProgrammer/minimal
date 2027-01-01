-- =============================================================================
-- MINIMAL HIGHLIGHTED COMMENTS ENGINE
-- Viewport-only, zero-overhead when disabled. Renders standalone comments as
-- frosted full-line cards with left accent bars, block-comment corners,
-- section header rules, and high-contrast semantic callout pill badges.
-- Pure Lua pattern matching + overlay extmarks: works with conceallevel = 0,
-- zero column shifting, zero regex backtracking, zero Tree-sitter re-queries.
-- =============================================================================
local M = {}

local ns = vim.api.nvim_create_namespace("minimal_highlighted_comments")
local augroup = nil
local refresh_timer = nil
local active = false
local last_cur = {} -- [win] = { buf = b, row = 0-indexed }

-- Filetypes where comment-like prefixes mean other syntax (e.g. Markdown '# Heading').
local SKIP_FILETYPES = {
  markdown = true,
  md = true,
  text = true,
  plain = true,
  log = true,
  man = true,
  help = true,
  qf = true,
  NvimTree = true,
  minimal_home = true,
  ["color-picker"] = true,
  gitcommit = true,
  gitrebase = true,
  TelescopePrompt = true,
  oil = true,
}

-- O(1) prefix lookup per filetype: { line = { "prefix", ... }, doc = { ... }, block = bool }
local C_LIKE = { line = { "//" }, doc = { "///", "//!" }, block = true }
local HASH_LIKE = { line = { "#" }, doc = { "##" }, block = false }
local DASH_LIKE = { line = { "--" }, doc = { "---", "--!" }, block = false }
local SEMI_LIKE = { line = { ";" }, doc = { ";;" }, block = false }
local PCT_LIKE = { line = { "%" }, doc = { "%%" }, block = false }

local FT_SPEC = {
  lua = { line = { "--" }, doc = { "---" }, block = false },
  sql = DASH_LIKE,
  mysql = DASH_LIKE,
  plsql = DASH_LIKE,
  haskell = DASH_LIKE,
  elm = DASH_LIKE,
  ada = DASH_LIKE,
  vhdl = DASH_LIKE,
  javascript = C_LIKE,
  javascriptreact = C_LIKE,
  typescript = C_LIKE,
  typescriptreact = C_LIKE,
  c = C_LIKE,
  cpp = C_LIKE,
  objc = C_LIKE,
  objcpp = C_LIKE,
  rust = C_LIKE,
  go = C_LIKE,
  java = C_LIKE,
  kotlin = C_LIKE,
  scala = C_LIKE,
  swift = C_LIKE,
  cs = C_LIKE,
  dart = C_LIKE,
  zig = C_LIKE,
  gleam = C_LIKE,
  odin = C_LIKE,
  v = C_LIKE,
  solidity = C_LIKE,
  jsonc = C_LIKE,
  json5 = C_LIKE,
  css = { line = {}, doc = {}, block = true },
  scss = C_LIKE,
  sass = C_LIKE,
  less = C_LIKE,
  php = { line = { "//", "#" }, doc = { "///" }, block = true },
  python = HASH_LIKE,
  sh = HASH_LIKE,
  bash = HASH_LIKE,
  zsh = HASH_LIKE,
  fish = HASH_LIKE,
  yaml = HASH_LIKE,
  yml = HASH_LIKE,
  toml = HASH_LIKE,
  conf = HASH_LIKE,
  dosini = HASH_LIKE,
  cfg = HASH_LIKE,
  nix = HASH_LIKE,
  ruby = HASH_LIKE,
  perl = HASH_LIKE,
  r = HASH_LIKE,
  julia = HASH_LIKE,
  elixir = HASH_LIKE,
  cmake = HASH_LIKE,
  make = HASH_LIKE,
  dockerfile = HASH_LIKE,
  terraform = C_LIKE,
  hcl = HASH_LIKE,
  graphql = HASH_LIKE,
  proto = C_LIKE,
  prisma = C_LIKE,
  svelte = C_LIKE,
  vue = C_LIKE,
  astro = C_LIKE,
  lisp = SEMI_LIKE,
  scheme = SEMI_LIKE,
  clojure = SEMI_LIKE,
  asm = SEMI_LIKE,
  nasm = SEMI_LIKE,
  ini = SEMI_LIKE,
  tex = PCT_LIKE,
  latex = PCT_LIKE,
  erlang = PCT_LIKE,
  matlab = PCT_LIKE,
  vim = { line = { '"' }, doc = { '""' }, block = false },
}

-- Semantic callout badges: overlay text matches EXACT display width of tag + delimiter
-- so code columns never shift by even 1 pixel (works with conceallevel = 0).
local TAG_SPECS = {
  TODO = {
    band = "MinimalCommentTodoBand",
    bar = "MinimalCommentTodoBar",
    pill = "MinimalCommentTodoPill",
    exact = "◆TODO",
    spaced = "◆ TODO",
  },
  FIXME = {
    band = "MinimalCommentFixBand",
    bar = "MinimalCommentFixBar",
    pill = "MinimalCommentFixPill",
    exact = "✕ FIX ",
    spaced = "✕ FIXME",
  },
  FIX = {
    band = "MinimalCommentFixBand",
    bar = "MinimalCommentFixBar",
    pill = "MinimalCommentFixPill",
    exact = "✕FIX",
    spaced = "✕ FIX",
  },
  BUG = {
    band = "MinimalCommentFixBand",
    bar = "MinimalCommentFixBar",
    pill = "MinimalCommentFixPill",
    exact = "✕BUG",
    spaced = "✕ BUG",
  },
  WARN = {
    band = "MinimalCommentWarnBand",
    bar = "MinimalCommentWarnBar",
    pill = "MinimalCommentWarnPill",
    exact = "▲WARN",
    spaced = "▲ WARN",
  },
  WARNING = {
    band = "MinimalCommentWarnBand",
    bar = "MinimalCommentWarnBar",
    pill = "MinimalCommentWarnPill",
    exact = "▲ WARN  ",
    spaced = "▲ WARN   ",
  },
  HACK = {
    band = "MinimalCommentWarnBand",
    bar = "MinimalCommentWarnBar",
    pill = "MinimalCommentWarnPill",
    exact = "▲HACK",
    spaced = "▲ HACK",
  },
  NOTE = {
    band = "MinimalCommentNoteBand",
    bar = "MinimalCommentNoteBar",
    pill = "MinimalCommentNotePill",
    exact = "●NOTE",
    spaced = "● NOTE",
  },
  INFO = {
    band = "MinimalCommentNoteBand",
    bar = "MinimalCommentNoteBar",
    pill = "MinimalCommentNotePill",
    exact = "●INFO",
    spaced = "● INFO",
  },
  IMPORTANT = {
    band = "MinimalCommentNoteBand",
    bar = "MinimalCommentNoteBar",
    pill = "MinimalCommentNotePill",
    exact = "◆ KEY NOTE",
    spaced = "◆ KEY NOTE ",
  },
  PERF = {
    band = "MinimalCommentPerfBand",
    bar = "MinimalCommentPerfBar",
    pill = "MinimalCommentPerfPill",
    exact = "★PERF",
    spaced = "★ PERF",
  },
  OPTIMIZE = {
    band = "MinimalCommentPerfBand",
    bar = "MinimalCommentPerfBar",
    pill = "MinimalCommentPerfPill",
    exact = "★OPTIMIZE",
    spaced = "★OPTIMIZE ",
  },
  SAFETY = {
    band = "MinimalCommentPerfBand",
    bar = "MinimalCommentPerfBar",
    pill = "MinimalCommentPerfPill",
    exact = "◆ SAFE ",
    spaced = "◆ SAFE  ",
  },
}

local function is_enabled()
  local p = _G.minimal_prefs
  return type(p) == "table" and p.highlightedComments == true
end

local function is_supported_buf(buf)
  if not buf or not vim.api.nvim_buf_is_valid(buf) then
    return false
  end
  if vim.bo[buf].buftype ~= "" then
    return false
  end
  local ft = vim.bo[buf].filetype or ""
  if ft == "" or SKIP_FILETYPES[ft] then
    return false
  end
  return FT_SPEC[ft] ~= nil
end

local function match_prefix(line, start_col, prefixes)
  if not prefixes then
    return nil
  end
  for i = 1, #prefixes do
    local pfx = prefixes[i]
    local plen = #pfx
    if line:sub(start_col, start_col + plen - 1) == pfx then
      return pfx
    end
  end
  return nil
end

local function classify_header(rest)
  local trimmed = rest:match("^%s*(.-)%s*$") or ""
  if #trimmed < 4 then
    return nil
  end
  if trimmed:match("^[-=─_~*]+$") and not trimmed:match("^%*$") then
    return "divider"
  end
  if trimmed:match("^===+%s*%S") or trimmed:match("^%-%-%-+%s*%S") or trimmed:match("^───+%s*%S") then
    return "header"
  end
  return nil
end

local function match_tag(line, after_col)
  local ws = line:match("^(%s*)", after_col) or ""
  local tag_start = after_col + #ws
  local word, delim = line:match("^([A-Z][A-Z]+)([:%s])", tag_start)
  if not word then
    return nil
  end
  local spec = TAG_SPECS[word]
  if not spec then
    return nil
  end
  local badge = (delim == ":" and line:sub(tag_start + #word + 1, tag_start + #word + 1) == " ") and spec.spaced or spec.exact
  return spec, tag_start - 1, badge
end

local function make_bar_overlay(len, glyph)
  if len <= 1 then
    return glyph
  end
  return glyph .. string.rep(" ", len - 1)
end

local function detect_block_state(buf, first_row, spec)
  if not spec.block or first_row <= 0 then
    return nil
  end
  local start_r = math.max(0, first_row - 40)
  local above = vim.api.nvim_buf_get_lines(buf, start_r, first_row, false)
  local mode = nil
  for i = 1, #above do
    local ln = above[i]
    if #ln <= 500 then
      local ws = ln:match("^%s*") or ""
      local col = #ws + 1
      if not mode then
        if ln:sub(col, col + 2) == "/**" then
          if not ln:find("*/", col + 3, true) then
            mode = "doc"
          end
        elseif ln:sub(col, col + 1) == "/*" then
          if not ln:find("*/", col + 2, true) then
            mode = "normal"
          end
        end
      else
        if ln:find("*/", col, true) then
          mode = nil
        end
      end
    end
  end
  return mode
end

local function decorate_line(buf, row, line, spec, block_mode, is_cur, win_width)
  if #line > 500 then
    return block_mode
  end
  local ws = line:match("^%s*") or ""
  local col0 = #ws
  local col1 = col0 + 1

  -- 1. Inside an existing /* ... */ block comment
  if block_mode then
    local band = (block_mode == "doc") and "MinimalCommentDocBand" or "MinimalCommentBand"
    local bar_hl = (block_mode == "doc") and "MinimalCommentDocBar" or "MinimalCommentBar"
    local is_close = line:find("*/", col1, true) ~= nil
    local bar_glyph = is_close and (block_mode == "doc" and "┗" or "└") or (block_mode == "doc" and "┃" or "▎")

    pcall(vim.api.nvim_buf_set_extmark, buf, ns, row, 0, {
      line_hl_group = band,
      priority = 90,
    })

    if not is_cur then
      local star_ch = line:sub(col1, col1)
      local star_next = line:sub(col1 + 1, col1 + 1)
      if star_ch == "*" and star_next == "/" then
        pcall(vim.api.nvim_buf_set_extmark, buf, ns, row, col0, {
          virt_text = { { bar_glyph .. "─", bar_hl } },
          virt_text_pos = "overlay",
          priority = 135,
        })
      elseif star_ch == "*" then
        pcall(vim.api.nvim_buf_set_extmark, buf, ns, row, col0, {
          virt_text = { { bar_glyph, bar_hl } },
          virt_text_pos = "overlay",
          priority = 135,
        })
        local tag_spec, tag_col0, badge = match_tag(line, col1 + 1)
        if tag_spec then
          pcall(vim.api.nvim_buf_set_extmark, buf, ns, row, tag_col0, {
            virt_text = { { badge, tag_spec.pill } },
            virt_text_pos = "overlay",
            priority = 150,
          })
        end
      end
    end
    if is_close then
      return nil
    end
    return block_mode
  end

  -- 2. Opening /* or /** block comment
  if spec.block then
    local is_doc_open = (line:sub(col1, col1 + 2) == "/**")
    local is_norm_open = (not is_doc_open) and (line:sub(col1, col1 + 1) == "/*")
    if is_doc_open or is_norm_open then
      local pfx_len = is_doc_open and 3 or 2
      local rest = line:sub(col1 + pfx_len)
      local is_single = rest:find("*/", 1, true) ~= nil
      local header_kind = (not is_single) and classify_header(rest) or classify_header((rest:gsub("%*/%s*$", "")))
      local band = header_kind and "MinimalCommentHeaderBand" or (is_doc_open and "MinimalCommentDocBand" or "MinimalCommentBand")
      local bar_hl = header_kind and "MinimalCommentHeaderBar" or (is_doc_open and "MinimalCommentDocBar" or "MinimalCommentBar")
      local bar_glyph = (header_kind or is_doc_open) and "┃" or "▎"

      local tag_spec, tag_col0, badge = match_tag(line, col1 + pfx_len)
      if tag_spec then
        band = tag_spec.band
        bar_hl = tag_spec.bar
      end

      pcall(vim.api.nvim_buf_set_extmark, buf, ns, row, 0, {
        line_hl_group = band,
        priority = 90,
      })
      if not is_cur then
        pcall(vim.api.nvim_buf_set_extmark, buf, ns, row, col0, {
          virt_text = { { make_bar_overlay(pfx_len, bar_glyph), bar_hl } },
          virt_text_pos = "overlay",
          priority = 135,
        })
        if tag_spec then
          pcall(vim.api.nvim_buf_set_extmark, buf, ns, row, tag_col0, {
            virt_text = { { badge, tag_spec.pill } },
            virt_text_pos = "overlay",
            priority = 150,
          })
        elseif header_kind == "header" or header_kind == "divider" then
          local rem = math.max(8, math.min(48, (win_width or 80) - #line - 4))
          pcall(vim.api.nvim_buf_set_extmark, buf, ns, row, 0, {
            virt_text = { { "  " .. string.rep("─", rem), "MinimalCommentHeaderRule" } },
            virt_text_pos = "eol",
            priority = 120,
          })
        end
      end
      if is_single then
        return nil
      end
      return is_doc_open and "doc" or "normal"
    end
  end

  -- 3. Standalone single-line comments (//, ///, --, ---, #, ;, %)
  local doc_pfx = match_prefix(line, col1, spec.doc)
  local line_pfx = doc_pfx or match_prefix(line, col1, spec.line)
  if not line_pfx then
    return nil
  end
  local is_doc = (doc_pfx ~= nil)
  local after_col = col1 + #line_pfx
  local rest = line:sub(after_col)
  local header_kind = classify_header(rest)
  local tag_spec, tag_col0, badge = match_tag(line, after_col)

  local band = "MinimalCommentBand"
  local bar_hl = "MinimalCommentBar"
  local bar_glyph = "▎"

  if tag_spec then
    band = tag_spec.band
    bar_hl = tag_spec.bar
  elseif header_kind == "header" or header_kind == "divider" then
    band = "MinimalCommentHeaderBand"
    bar_hl = "MinimalCommentHeaderBar"
    bar_glyph = "┃"
  elseif is_doc then
    band = "MinimalCommentDocBand"
    bar_hl = "MinimalCommentDocBar"
    bar_glyph = "┃"
  end

  pcall(vim.api.nvim_buf_set_extmark, buf, ns, row, 0, {
    line_hl_group = band,
    priority = 90,
  })

  if not is_cur then
    if header_kind == "divider" then
      local rule_len = math.max(12, math.min(64, (win_width or 80) - col0 - 4))
      pcall(vim.api.nvim_buf_set_extmark, buf, ns, row, col0, {
        virt_text = { { make_bar_overlay(#line_pfx, "┃"), bar_hl } },
        virt_text_pos = "overlay",
        priority = 135,
      })
      pcall(vim.api.nvim_buf_set_extmark, buf, ns, row, 0, {
        virt_text = { { " " .. string.rep("─", rule_len), "MinimalCommentHeaderRule" } },
        virt_text_pos = "eol",
        priority = 120,
      })
    else
      pcall(vim.api.nvim_buf_set_extmark, buf, ns, row, col0, {
        virt_text = { { make_bar_overlay(#line_pfx, bar_glyph), bar_hl } },
        virt_text_pos = "overlay",
        priority = 135,
      })
      if tag_spec then
        pcall(vim.api.nvim_buf_set_extmark, buf, ns, row, tag_col0, {
          virt_text = { { badge, tag_spec.pill } },
          virt_text_pos = "overlay",
          priority = 150,
        })
      elseif header_kind == "header" then
        local rem = math.max(8, math.min(48, (win_width or 80) - #line - 4))
        pcall(vim.api.nvim_buf_set_extmark, buf, ns, row, 0, {
          virt_text = { { "  " .. string.rep("─", rem), "MinimalCommentHeaderRule" } },
          virt_text_pos = "eol",
          priority = 120,
        })
      end
    end
  end

  return nil
end

function M.refresh_window(win)
  if not is_enabled() then
    return
  end
  win = (win and win ~= 0) and win or vim.api.nvim_get_current_win()
  if not vim.api.nvim_win_is_valid(win) then
    return
  end
  if vim.api.nvim_win_get_config(win).relative ~= "" then
    return
  end
  local buf = vim.api.nvim_win_get_buf(win)
  if not is_supported_buf(buf) then
    return
  end
  local spec = FT_SPEC[vim.bo[buf].filetype]
  local w0, wend = 1, 1
  local cur_row = 0
  local win_width = vim.api.nvim_win_get_width(win)
  vim.api.nvim_win_call(win, function()
    w0 = vim.fn.line("w0")
    wend = vim.fn.line("w$")
    cur_row = vim.fn.line(".") - 1
  end)
  if w0 < 1 then
    w0 = 1
  end
  local total = vim.api.nvim_buf_line_count(buf)
  local first_row = math.max(0, w0 - 1)
  local last_row = math.min(total - 1, wend)
  if last_row < first_row then
    return
  end

  pcall(vim.api.nvim_buf_clear_namespace, buf, ns, first_row, last_row + 1)

  local lines = vim.api.nvim_buf_get_lines(buf, first_row, last_row + 1, false)
  local block_mode = detect_block_state(buf, first_row, spec)
  for i = 1, #lines do
    local r = first_row + i - 1
    block_mode = decorate_line(buf, r, lines[i], spec, block_mode, (r == cur_row), win_width)
  end
  last_cur[win] = { buf = buf, row = cur_row }
end

local function refresh_cursor_line(win)
  if not is_enabled() then
    return
  end
  if not vim.api.nvim_win_is_valid(win) or vim.api.nvim_win_get_config(win).relative ~= "" then
    return
  end
  local buf = vim.api.nvim_win_get_buf(win)
  if not is_supported_buf(buf) then
    return
  end
  local spec = FT_SPEC[vim.bo[buf].filetype]
  local cur_row = vim.api.nvim_win_get_cursor(win)[1] - 1
  local prev = last_cur[win]
  if prev and prev.buf == buf and prev.row == cur_row then
    return
  end
  local win_width = vim.api.nvim_win_get_width(win)
  local total = vim.api.nvim_buf_line_count(buf)
  if prev and prev.buf == buf and prev.row >= 0 and prev.row < total then
    local pline = vim.api.nvim_buf_get_lines(buf, prev.row, prev.row + 1, false)[1] or ""
    pcall(vim.api.nvim_buf_clear_namespace, buf, ns, prev.row, prev.row + 1)
    local pbm = detect_block_state(buf, prev.row, spec)
    decorate_line(buf, prev.row, pline, spec, pbm, false, win_width)
  end
  if cur_row >= 0 and cur_row < total then
    local cline = vim.api.nvim_buf_get_lines(buf, cur_row, cur_row + 1, false)[1] or ""
    pcall(vim.api.nvim_buf_clear_namespace, buf, ns, cur_row, cur_row + 1)
    local cbm = detect_block_state(buf, cur_row, spec)
    decorate_line(buf, cur_row, cline, spec, cbm, true, win_width)
  end
  last_cur[win] = { buf = buf, row = cur_row }
end

local function schedule_refresh(win, delay_ms)
  if not active then
    return
  end
  if not refresh_timer then
    local uv = vim.uv or vim.loop
    if not uv or not uv.new_timer then
      return
    end
    refresh_timer = uv.new_timer()
  end
  refresh_timer:stop()
  refresh_timer:start(delay_ms or 45, 0, function()
    vim.schedule(function()
      if active and is_enabled() then
        M.refresh_window(win)
      end
    end)
  end)
end

function M.refresh_all()
  if not is_enabled() then
    M.disable()
    return
  end
  for _, win in ipairs(vim.api.nvim_list_wins()) do
    if vim.api.nvim_win_is_valid(win) then
      pcall(M.refresh_window, win)
    end
  end
end

function M.enable()
  if active then
    M.refresh_all()
    return
  end
  active = true
  augroup = vim.api.nvim_create_augroup("MinimalHighlightedComments", { clear = true })
  vim.api.nvim_create_autocmd({ "BufEnter", "FileType", "WinResized" }, {
    group = augroup,
    callback = function()
      schedule_refresh(vim.api.nvim_get_current_win(), 15)
    end,
  })
  vim.api.nvim_create_autocmd("WinScrolled", {
    group = augroup,
    callback = function()
      schedule_refresh(vim.api.nvim_get_current_win(), 30)
    end,
  })
  vim.api.nvim_create_autocmd({ "TextChanged", "TextChangedI" }, {
    group = augroup,
    callback = function()
      schedule_refresh(vim.api.nvim_get_current_win(), 60)
    end,
  })
  vim.api.nvim_create_autocmd({ "CursorMoved", "CursorMovedI" }, {
    group = augroup,
    callback = function()
      pcall(refresh_cursor_line, vim.api.nvim_get_current_win())
    end,
  })
  M.refresh_all()
end

function M.disable()
  active = false
  last_cur = {}
  if refresh_timer then
    pcall(function()
      refresh_timer:stop()
      refresh_timer:close()
    end)
    refresh_timer = nil
  end
  if augroup then
    pcall(vim.api.nvim_del_augroup_by_id, augroup)
    augroup = nil
  end
  for _, buf in ipairs(vim.api.nvim_list_bufs()) do
    if vim.api.nvim_buf_is_valid(buf) then
      pcall(vim.api.nvim_buf_clear_namespace, buf, ns, 0, -1)
    end
  end
end

function M.sync()
  if is_enabled() then
    M.enable()
  else
    M.disable()
  end
end

return M
