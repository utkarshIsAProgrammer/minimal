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
  callback = function(args) reset_diagnostic_caches(args.buf) end,
})

local function get_diag_win_metrics(bufnr)
  local m = _diag_win_metrics[bufnr]
  if m then return m end
  local win = 0
  for _, w in ipairs(vim.api.nvim_list_wins()) do
    if vim.api.nvim_win_get_buf(w) == bufnr then
      win = w; break
    end
  end
  if win == 0 then return { width = 80, number = false, relativenumber = false, signcolumn = "yes:1" } end
  local wc = vim.api.nvim_win_get_config(win)
  local has_num = vim.wo[win].number or vim.wo[win].relativenumber
  local sc = vim.wo[win].signcolumn or "yes:1"
  local sc_w = vim.fn.strdisplaywidth(sc)
  local num_w = 0
  if has_num then
    local lc = vim.api.nvim_buf_line_count(bufnr)
    num_w = math.max(1, #tostring(lc))
  end
  m = { width = vim.api.nvim_win_get_width(win), number = has_num, relativenumber = vim.wo[win].relativenumber, signcolumn = sc_w, num_width = num_w }
  _diag_win_metrics[bufnr] = m
  return m
end

local function wrap_diagnostic_lines(diag)
  local buf = diag.bufnr
  local m = get_diag_win_metrics(buf)
  local avail = m.width - m.num_width - m.signcolumn - 4
  if avail < 10 then avail = 10 end
  local msg = diag.message or ""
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
  if cur ~= "" then table.insert(lines, cur) end
  if #lines == 0 then lines = { msg } end
  return lines
end

local function format_inline_diagnostic(diag)
  local sev = diag.severity or vim.diagnostic.severity.WARN
  local sev_char = ({ [1] = "E", [2] = "W", [3] = "I", [4] = "H" })[sev] or "?"
  local hl = ({ [1] = "DiagnosticError", [2] = "DiagnosticWarn", [3] = "DiagnosticInfo", [4] = "DiagnosticHint" })[sev] or "DiagnosticWarn"
  local wrapped = wrap_diagnostic_lines(diag)
  if #wrapped == 1 then
    return { { " " .. sev_char .. " " .. wrapped[1], hl } }
  else
    local out = {}
    for i, line in ipairs(wrapped) do
      local prefix = (i == 1) and (" " .. sev_char .. " ") or string.rep(" ", 3)
      table.insert(out, { prefix .. line, hl })
      if i < #wrapped then table.insert(out, { "", "" }) end
    end
    return out
  end
end

M.apply_config = function()
  local p = minimal_prefs.prefs or minimal_prefs.defaults or {}
  local level_map = { all = vim.diagnostic.severity.HINT, warn = vim.diagnostic.severity.WARN, error = vim.diagnostic.severity.ERROR }
  local min_sev = level_map[p.diagnosticLevel] or vim.diagnostic.severity.WARN

  local inline_style = p.inlineDiagnosticStyle or "virtual_lines"
  local virtual_text = false
  local virtual_lines = false
  if inline_style == "inline" or inline_style == "inline_current" then
    virtual_text = {
      prefix = "",
      format = function(diag) return format_inline_diagnostic(diag) end,
      severity = { min = min_sev },
    }
  elseif inline_style == "virtual_lines" or inline_style == "current_line" then
    virtual_lines = { severity = { min = min_sev }, current_line = (inline_style == "current_line") }
  end

  vim.diagnostic.config({
    virtual_text = virtual_text,
    virtual_lines = virtual_lines,
    underline = true,
    signs = true,
    update_in_insert = (p.diagnosticsInInsert ~= false),
    severity_sort = true,
    float = { border = "rounded", source = "if_many", focusable = false },
  })
end

return M