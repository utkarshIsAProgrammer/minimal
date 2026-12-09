-- Warm Latte - glare-free warm parchment cream & espresso ink (converted to Lua; identical highlights)
vim.cmd("hi clear")
if vim.g.syntax_on then
  vim.cmd("syntax reset")
end
vim.g.minimal_colors_pre_cleared = 1
vim.cmd("runtime colors/daylight.lua")
vim.g.minimal_colors_pre_cleared = nil
vim.g.colors_name = "warm_latte"

local c = {
  bg = "#f6f1e7",
  bg2 = "#efe7d8",
  bg3 = "#e6ddc8",
  fg = "#2a2118",
  muted = "#5f5342",
  blue = "#6b4f2a",
  cyan = "#3f7a6e",
  green = "#5a7a3a",
  orange = "#a0522d",
  red = "#a83a3a",
  purple = "#7a4f7a",
  yellow = "#8a6a1f",
  sel = "#e8ddc4",
  cursorline = "#f0e8d6",
  border = "#d8ccb2",
}

vim.api.nvim_set_hl(0, "Normal", { fg = c.fg, bg = c.bg })
vim.api.nvim_set_hl(0, "NormalNC", { fg = c.fg, bg = c.bg })
vim.api.nvim_set_hl(0, "NormalFloat", { fg = c.fg, bg = c.bg2 })
vim.api.nvim_set_hl(0, "FloatBorder", { fg = c.border, bg = c.bg2 })
vim.api.nvim_set_hl(0, "WinSeparator", { fg = c.border })
vim.api.nvim_set_hl(0, "VertSplit", { fg = c.border })
vim.api.nvim_set_hl(0, "SignColumn", { bg = c.bg })
vim.api.nvim_set_hl(0, "LineNr", { fg = "#6a5d4a", bg = c.bg })
vim.api.nvim_set_hl(0, "CursorLineNr", { fg = c.blue, bg = c.bg, bold = true })
vim.api.nvim_set_hl(0, "CursorLine", { bg = c.cursorline })
vim.api.nvim_set_hl(0, "Visual", { bg = c.sel, ctermbg = 0, ctermfg = 15 })
vim.api.nvim_set_hl(0, "Pmenu", { fg = c.fg, bg = c.bg2 })
vim.api.nvim_set_hl(0, "PmenuSel", { fg = c.fg, bg = c.sel, blend = 0, bold = true })
vim.api.nvim_set_hl(0, "PmenuSbar", { bg = c.bg3 })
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
vim.api.nvim_set_hl(0, "Search", { fg = c.fg, bg = "#f0e0b8", ctermbg = 3, ctermfg = 15 })
vim.api.nvim_set_hl(0, "IncSearch", { fg = c.bg, bg = c.blue, bold = true })
vim.api.nvim_set_hl(0, "MatchParen", { fg = c.blue, bg = "#efe0c8", bold = true })
vim.api.nvim_set_hl(0, "IblIndent", { fg = "#d2c4a8" })
vim.api.nvim_set_hl(0, "IblScope", { fg = "#9a8768" })
vim.api.nvim_set_hl(0, "NonText", { fg = "#7a6d5a" })
vim.api.nvim_set_hl(0, "SpecialKey", { fg = "#7a6d5a" })
vim.api.nvim_set_hl(0, "Whitespace", { fg = "#a89a84" })
vim.api.nvim_set_hl(0, "EndOfBuffer", { fg = "#a89a84" })
vim.api.nvim_set_hl(0, "Folded", { fg = "#4a3f30", bg = c.bg2 })
vim.api.nvim_set_hl(0, "FoldColumn", { fg = "#6a5d4a", bg = c.bg })
vim.o.background = "light"

vim.g.minimal_theme_palette = { c.bg, c.fg, c.blue, c.purple, c.green, c.yellow, c.orange, c.muted }
