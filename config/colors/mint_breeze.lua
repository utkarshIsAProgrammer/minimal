-- Mint Breeze - airy seafoam porcelain light & ocean cyan (converted to Lua; identical highlights)
vim.cmd("hi clear")
if vim.g.syntax_on then
  vim.cmd("syntax reset")
end
vim.g.minimal_colors_pre_cleared = 1
vim.cmd("runtime colors/daylight.lua")
vim.g.minimal_colors_pre_cleared = nil
vim.g.colors_name = "mint_breeze"

local c = {
  bg = "#f3faf7",
  bg2 = "#e8f3ee",
  bg3 = "#dcece4",
  fg = "#1a2b26",
  muted = "#4e665c",
  blue = "#14707e",
  cyan = "#0f8b8d",
  green = "#2f8f6a",
  orange = "#a06a1a",
  red = "#b43a4a",
  purple = "#5f6fa6",
  yellow = "#5f7a1f",
  sel = "#d6ece2",
  cursorline = "#eaf3ef",
  border = "#c9ddd3",
}

vim.api.nvim_set_hl(0, "Normal", { fg = c.fg, bg = c.bg })
vim.api.nvim_set_hl(0, "NormalNC", { fg = c.fg, bg = c.bg })
vim.api.nvim_set_hl(0, "NormalFloat", { fg = c.fg, bg = c.bg })
vim.api.nvim_set_hl(0, "FloatBorder", { fg = c.border, bg = c.bg })
vim.api.nvim_set_hl(0, "FloatTitle", { fg = c.blue, bg = c.bg, bold = true })
vim.api.nvim_set_hl(0, "FloatFooter", { fg = c.muted, bg = c.bg })
vim.api.nvim_set_hl(0, "WinSeparator", { fg = c.border })
vim.api.nvim_set_hl(0, "VertSplit", { fg = c.border })
vim.api.nvim_set_hl(0, "SignColumn", { bg = c.bg })
vim.api.nvim_set_hl(0, "LineNr", { fg = "#5f786c", bg = c.bg })
vim.api.nvim_set_hl(0, "CursorLineNr", { fg = c.blue, bg = c.bg, bold = true })
vim.api.nvim_set_hl(0, "CursorLine", { bg = c.cursorline })
vim.api.nvim_set_hl(0, "Visual", { bg = c.sel, ctermbg = 0, ctermfg = 15 })
vim.api.nvim_set_hl(0, "Pmenu", { fg = c.fg, bg = c.bg })
vim.api.nvim_set_hl(0, "PmenuSel", { fg = c.fg, bg = c.sel, blend = 0, bold = true })
vim.api.nvim_set_hl(0, "PmenuSbar", { bg = c.bg3 })
vim.api.nvim_set_hl(0, "PmenuKind", { fg = c.blue, bg = c.bg })
vim.api.nvim_set_hl(0, "PmenuKindSel", { fg = c.blue, bg = c.sel, bold = true, blend = 0 })
vim.api.nvim_set_hl(0, "PmenuExtra", { fg = c.muted, bg = c.bg })
vim.api.nvim_set_hl(0, "PmenuExtraSel", { fg = c.muted, bg = c.sel, blend = 0 })
vim.api.nvim_set_hl(0, "StatusLine", { fg = c.fg, bg = c.bg2 })
vim.api.nvim_set_hl(0, "StatusLineNC", { fg = c.muted, bg = c.bg2 })
vim.api.nvim_set_hl(0, "TabLine", { fg = c.muted, bg = c.bg2 })
vim.api.nvim_set_hl(0, "TabLineSel", { fg = c.fg, bg = c.bg, bold = true })
vim.api.nvim_set_hl(0, "TabLineFill", { bg = c.bg2 })
vim.api.nvim_set_hl(0, "Comment", { fg = c.muted, italic = true })
vim.api.nvim_set_hl(0, "Directory", { fg = c.blue, bold = true, ctermfg = 6 })
vim.api.nvim_set_hl(0, "Title", { fg = c.blue, bold = true })
vim.api.nvim_set_hl(0, "Function", { fg = c.blue, ctermfg = 6 })
vim.api.nvim_set_hl(0, "Keyword", { fg = c.purple })
vim.api.nvim_set_hl(0, "Statement", { fg = c.purple })
vim.api.nvim_set_hl(0, "Type", { fg = c.yellow })
vim.api.nvim_set_hl(0, "Constant", { fg = c.orange })
vim.api.nvim_set_hl(0, "String", { fg = c.green, ctermfg = 2 })
vim.api.nvim_set_hl(0, "Number", { fg = c.orange })
vim.api.nvim_set_hl(0, "Operator", { fg = c.cyan })
vim.api.nvim_set_hl(0, "Special", { fg = c.cyan, ctermfg = 6 })
vim.api.nvim_set_hl(0, "Error", { fg = c.red, ctermbg = 1, ctermfg = 15 })
vim.api.nvim_set_hl(0, "Todo", { fg = c.bg, bg = c.yellow, bold = true })
vim.api.nvim_set_hl(0, "Search", { fg = c.fg, bg = "#d8efe4", ctermbg = 3, ctermfg = 15 })
vim.api.nvim_set_hl(0, "IncSearch", { fg = c.bg, bg = c.blue, bold = true })
vim.api.nvim_set_hl(0, "MatchParen", { fg = c.blue, bg = "#dceee6", bold = true })
vim.api.nvim_set_hl(0, "IblIndent", { fg = "#bfd6ca" })
vim.api.nvim_set_hl(0, "IblScope", { fg = "#8aa89a" })
vim.api.nvim_set_hl(0, "NonText", { fg = "#6a8278" })
vim.api.nvim_set_hl(0, "SpecialKey", { fg = "#6a8278" })
vim.api.nvim_set_hl(0, "Whitespace", { fg = "#95ada2" })
vim.api.nvim_set_hl(0, "EndOfBuffer", { fg = "#95ada2" })
vim.api.nvim_set_hl(0, "Folded", { fg = "#355048", bg = c.bg2 })
vim.api.nvim_set_hl(0, "FoldColumn", { fg = "#5f786c", bg = c.bg })
vim.o.background = "light"

vim.g.minimal_theme_palette = { c.bg, c.fg, c.blue, c.purple, c.green, c.yellow, c.orange, c.muted }
