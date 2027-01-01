-- =============================================================================
-- MINIMAL DIAGNOSTICS MODULE - Inline Diagnostics, Diagnostic Config
-- =============================================================================
local M = {}

local minimal_prefs = require("minimal_prefs")
local core_utils = require("minimal_core_utils")
local safe_autocmd = core_utils.safe_autocmd

local _diag_win_metrics = {}
local _diag_wrap_cache = {}
local _diag_wrap_count = 0
local _diag_inline_cache = {}
local _diag_inline_count = 0

local function reset_diagnostic_caches(buf)
  _diag_win_metrics[buf] = nil
  _diag_wrap_cache[buf] = nil
  _diag_inline_cache[buf] = nil
  _diag_wrap_count = 0
  _diag_inline_count = 0
end

safe_autocmd({ "BufDelete", "BufWipeout" }, {
  callback = function(args)
    reset_diagnostic_caches(args.buf)
  end,
})

local function get_diag_win_metrics(bufnr)
  local m = _diag_win_metrics[bufnr]
  if m then
    return m
  end
  local win = 0
  for _, w in ipairs(vim.api.nvim_list_wins()) do
    if vim.api.nvim_win_get_buf(w) == bufnr then
      win = w
      break
    end
  end
  if win == 0 then
    return { width = 80, number = false, relativenumber = false, signcolumn = 2, num_width = 0 }
  end
  local wc = vim.api.nvim_win_get_config(win)
  local has_num = vim.wo[win].number or vim.wo[win].relativenumber
  local sc = vim.wo[win].signcolumn or "yes:1"
  local sc_w = vim.fn.strdisplaywidth(sc)
  local num_w = 0
  if has_num then
    local lc = vim.api.nvim_buf_line_count(bufnr)
    num_w = math.max(1, #tostring(lc))
  end
  m = {
    width = vim.api.nvim_win_get_width(win),
    number = has_num,
    relativenumber = vim.wo[win].relativenumber,
    signcolumn = sc_w,
    num_width = num_w,
  }
  _diag_win_metrics[bufnr] = m
  return m
end

local function clean_diag_message(msg)
  msg = tostring(msg or ""):gsub("\r?\n", " "):gsub("%s+", " "):gsub("^%s+", ""):gsub("%s+$", "")
  -- Drop leading non-text symbols (no emoji in messages)
  msg = msg:gsub("^[^%w%s%p]+%s*", "")
  -- Drop leading file:line:col or file:line prefixes (linter output noise).
  msg = msg:gsub("^[^%s]+:%d+:%d+:%d+%s*[:;]?%s*", "")
  msg = msg:gsub("^[^%s:]+:%d+:%d+:%s*", "")
  msg = msg:gsub("^[^%s:]+:%d+:%s*", "")
  -- Drop leading "line N:" / "col N:" noise.
  msg = msg:gsub("^line%s+%d+%s*:?%s*", "")
  msg = msg:gsub("^col%a*%s+%d+%s*:?%s*", "")
  -- Trim repeated separators.
  msg = msg:gsub("^[;:,%-]+%s*", "")
  msg = msg:gsub("%s+", " "):gsub("^%s+", ""):gsub("%s+$", "")
  if msg == "" then
    msg = "Issue"
  end
  return msg
end

local function wrap_diagnostic_lines(diag)
  local buf = diag.bufnr
  local m = get_diag_win_metrics(buf)
  local avail = m.width - m.num_width - m.signcolumn - 4
  if avail < 10 then
    avail = 10
  end
  local msg = diag.message or ""
  msg = clean_diag_message(msg)
  local lines = {}
  local cur = ""
  for word in msg:gmatch("%S+") do
    if cur == "" then
      cur = word
    elseif #cur + 1 + #word <= avail then
      cur = cur .. " " .. word
    else
      table.insert(lines, cur)
      cur = word
    end
  end
  if cur ~= "" then
    table.insert(lines, cur)
  end
  if #lines == 0 then
    lines = { msg }
  end
  return lines
end

local function format_inline_diagnostic(diag)
  local sev = diag.severity or vim.diagnostic.severity.WARN
  local sev_char = ({ [1] = "E", [2] = "W", [3] = "I", [4] = "H" })[sev] or "?"
  local wrapped = wrap_diagnostic_lines(diag)
  return " " .. sev_char .. " " .. table.concat(wrapped, " ")
end

-- Main-bundle parity (signs/underline severity filtering, wrapped virtual
-- lines, float source). BK's segment-returning format fn is retained.
M.apply_config = function()
  local p = minimal_prefs.prefs or minimal_prefs.defaults or {}
  local sev = vim.diagnostic.severity.WARN
  if p.diagnosticLevel == "error" then
    sev = vim.diagnostic.severity.ERROR
  elseif p.diagnosticLevel == "all" then
    sev = vim.diagnostic.severity.HINT
  end

  local enabled = (p.inline_diagnostics ~= false)
  local style = p.inlineDiagnosticStyle or "inline"
  local virt_lines = false
  local virt_text = false
  if enabled then
    if style == "inline" then
      virt_text = {
        prefix = " · ",
        spacing = 3,
        severity = { min = sev },
        current_line = nil,
        format = format_inline_diagnostic,
      }
    elseif style == "current_line" then
      virt_lines = {
        severity = { min = sev },
        current_line = true,
        format = function(diag)
          local ls = wrap_diagnostic_lines(diag)
          for i = 1, #ls do
            ls[i] = "  │ " .. ls[i]
          end
          return table.concat(ls, "\n")
        end,
      }
    elseif style == "virtual_lines" then
      virt_lines = {
        severity = { min = sev },
        current_line = nil,
        format = function(diag)
          local ls = wrap_diagnostic_lines(diag)
          for i = 1, #ls do
            ls[i] = "  │ " .. ls[i]
          end
          return table.concat(ls, "\n")
        end,
      }
    end
  end

  pcall(vim.diagnostic.config, {
    virtual_lines = virt_lines,
    virtual_text = virt_text,
    signs = {
      severity = { min = sev },
      text = {
        [vim.diagnostic.severity.ERROR] = "●",
        [vim.diagnostic.severity.WARN] = "●",
        [vim.diagnostic.severity.INFO] = "·",
        [vim.diagnostic.severity.HINT] = "·",
      },
    },
    underline = { severity = { min = sev } },
    update_in_insert = (p.diagnosticsInInsert == true),
    severity_sort = true,
    float = {
      border = "rounded",
      source = false,
      header = "",
      prefix = "",
      format = function(d)
        return clean_diag_message(d.message)
      end,
    },
  })
end

-- Legacy name used by minimal_fresh toggles / minimal_core callers.
M.apply_minimal_diagnostic_config = M.apply_config

-- Main parity: exposed for DiagnosticChanged cache invalidation from minimal_core
M.reset_caches = reset_diagnostic_caches

return M
