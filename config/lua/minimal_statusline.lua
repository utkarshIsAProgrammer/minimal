-- =============================================================================
-- MINIMAL STATUSLINE MODULE - Statusline, Statuscolumn
-- =============================================================================
local M = {}

local _sl_mode_map = {
  n = "NORMAL", i = "INSERT", v = "VISUAL", V = "V-LINE", ["\22"] = "V-BLOCK",
  c = "COMMAND", t = "TERMINAL", R = "REPLACE", s = "SELECT"
}
local _sl_diag_cache = {}
local _sl_lsp_cache = {}

M.get_minimal_statusline = function()
  local mode = vim.api.nvim_get_mode().mode
  local mode_str = _sl_mode_map[mode] or mode:upper()
  local buf = vim.api.nvim_get_current_buf()
  local ft = vim.bo[buf].filetype
  local bt = vim.bo[buf].buftype

  if bt ~= "" or ft == "NvimTree" or ft == "minimal_home" or vim.b[buf].is_homescreen then
    return "%#StatusLine#" .. mode_str .. " %="
  end

  local diagnostics = vim.diagnostic.get(buf)
  local errs = 0
  local warns = 0
  for _, d in ipairs(diagnostics) do
    if d.severity == vim.diagnostic.severity.ERROR then errs = errs + 1
    elseif d.severity == vim.diagnostic.severity.WARN then warns = warns + 1 end
  end

  local git_branch = ""
  local ok_gitsigns, gs = pcall(require, "gitsigns")
  if ok_gitsigns and gs.get_buf_data then
    local data = gs.get_buf_data(buf)
    if data and data.head then git_branch = "  " .. data.head end
  end

  local filename = vim.fn.expand("%:~:.")
  if filename == "" then filename = "[No Name]" end
  local modified = vim.bo[buf].modified and " ●" or ""
  local readonly = vim.bo[buf].readonly and " 🔒" or ""

  local parts = {
    "%#MinimalStatusMode# " .. mode_str .. " ",
    "%#MinimalStatusFile# " .. filename .. modified .. readonly .. " ",
    "%=",
    "%#MinimalStatusDiag#" .. (errs > 0 and (" %#DiagnosticError#E" .. errs) or "") .. (warns > 0 and (" %#DiagnosticWarn#W" .. warns) or "") .. " ",
    "%#MinimalStatusGit#" .. git_branch .. " ",
    "%#MinimalStatusPos# Ln %l, Col %c ",
  }
  return table.concat(parts)
end
_G.get_minimal_statusline = M.get_minimal_statusline

return M