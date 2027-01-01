-- Paper Forest - Warm parchment paper with soft olive, slate and terracotta
if not vim.g.minimal_colors_pre_cleared then
  vim.cmd("hi clear")
  if vim.g.syntax_on then
    vim.cmd("syntax reset")
  end
end
vim.o.background = "light"
vim.g.colors_name = "everforest_light"

local c = {
  bg = "#f8f5e8", bg2 = "#efeadd", bg3 = "#e5e0cf", fg = "#4b565c", muted = "#859289",
  blue = "#3a94c5", cyan = "#35a77c", green = "#6f9a00", orange = "#e07a3d",
  red = "#d85c5c", purple = "#c06d95", yellow = "#b88400",
  sel = "#d9dfce", cursorline = "#f2efe2", border = "#ccc8b8",
}

local function hl(g, o) vim.api.nvim_set_hl(0, g, o) end

hl("Normal", { fg = c.fg, bg = c.bg })
hl("NormalNC", { fg = c.fg, bg = c.bg })
hl("NormalFloat", { fg = c.fg, bg = c.bg })
hl("FloatBorder", { fg = c.border, bg = c.bg })
hl("FloatTitle", { fg = c.blue, bg = c.bg, bold = true })
hl("FloatFooter", { fg = c.muted, bg = c.bg })
hl("WinSeparator", { fg = c.border })
hl("VertSplit", { fg = c.border })
hl("SignColumn", { bg = c.bg })
hl("LineNr", { fg = c.muted, bg = c.bg })
hl("CursorLineNr", { fg = c.blue, bg = c.bg, bold = true })
hl("CursorLine", { bg = c.cursorline })
hl("CursorColumn", { bg = c.cursorline })
hl("ColorColumn", { bg = c.bg2 })
hl("Visual", { bg = c.sel })
hl("VisualNOS", { bg = c.sel })
hl("Search", { fg = c.bg, bg = c.yellow })
hl("IncSearch", { fg = c.bg, bg = c.orange, bold = true })
hl("CurSearch", { fg = c.bg, bg = c.orange, bold = true })
hl("MatchParen", { fg = c.blue, bg = c.bg3, bold = true })
hl("Pmenu", { fg = c.fg, bg = c.bg })
hl("PmenuSel", { fg = c.fg, bg = c.sel, bold = true, blend = 0 })
hl("PmenuSbar", { bg = c.bg3 })
hl("PmenuThumb", { bg = c.border })
hl("PmenuKind", { fg = c.blue, bg = c.bg })
hl("PmenuKindSel", { fg = c.blue, bg = c.sel, bold = true, blend = 0 })
hl("PmenuExtra", { fg = c.muted, bg = c.bg })
hl("PmenuExtraSel", { fg = c.muted, bg = c.sel, blend = 0 })
hl("StatusLine", { fg = c.fg, bg = c.bg2 })
hl("StatusLineNC", { fg = c.muted, bg = c.bg2 })
hl("TabLine", { fg = c.muted, bg = c.bg2 })
hl("TabLineSel", { fg = c.fg, bg = c.bg, bold = true })
hl("TabLineFill", { bg = c.bg2 })
hl("WildMenu", { fg = c.bg, bg = c.blue, bold = true })
hl("Folded", { fg = c.muted, bg = c.bg2 })
hl("FoldColumn", { fg = c.muted, bg = c.bg })
hl("Directory", { fg = c.blue, bold = true })
hl("Title", { fg = c.blue, bold = true })
hl("ErrorMsg", { fg = c.red, bold = true })
hl("WarningMsg", { fg = c.orange, bold = true })
hl("ModeMsg", { fg = c.fg, bold = true })
hl("MoreMsg", { fg = c.green })
hl("Question", { fg = c.green })
hl("NonText", { fg = c.border })
hl("SpecialKey", { fg = c.border })
hl("Whitespace", { fg = c.border })
hl("EndOfBuffer", { fg = c.border })
hl("Comment", { fg = c.muted, italic = true })
hl("Constant", { fg = c.orange })
hl("String", { fg = c.green })
hl("Character", { fg = c.green })
hl("Number", { fg = c.orange })
hl("Boolean", { fg = c.orange })
hl("Float", { fg = c.orange })
hl("Identifier", { fg = c.red })
hl("Function", { fg = c.blue })
hl("Statement", { fg = c.purple })
hl("Conditional", { fg = c.purple })
hl("Repeat", { fg = c.purple })
hl("Label", { fg = c.purple })
hl("Operator", { fg = c.cyan })
hl("Keyword", { fg = c.purple })
hl("Exception", { fg = c.purple })
hl("PreProc", { fg = c.cyan })
hl("Include", { fg = c.purple })
hl("Define", { fg = c.purple })
hl("Macro", { fg = c.cyan })
hl("Type", { fg = c.yellow })
hl("StorageClass", { fg = c.purple })
hl("Structure", { fg = c.yellow })
hl("Typedef", { fg = c.yellow })
hl("Special", { fg = c.cyan })
hl("SpecialChar", { fg = c.orange })
hl("Tag", { fg = c.blue })
hl("Delimiter", { fg = c.fg })
hl("Underlined", { fg = c.blue, underline = true })
hl("Bold", { bold = true })
hl("Italic", { italic = true })
hl("Error", { fg = c.red })
hl("Todo", { fg = c.bg, bg = c.yellow, bold = true })
hl("DiffAdd", { fg = c.green, bg = c.bg2 })
hl("DiffChange", { fg = c.orange, bg = c.bg2 })
hl("DiffDelete", { fg = c.red, bg = c.bg2 })
hl("DiffText", { fg = c.blue, bg = c.bg3, bold = true })
hl("GitSignsAdd", { fg = c.green, bg = c.bg })
hl("GitSignsChange", { fg = c.orange, bg = c.bg })
hl("GitSignsDelete", { fg = c.red, bg = c.bg })
hl("DiagnosticError", { fg = c.red })
hl("DiagnosticWarn", { fg = c.orange })
hl("DiagnosticInfo", { fg = c.blue })
hl("DiagnosticHint", { fg = c.cyan })
hl("DiagnosticOk", { fg = c.green })
hl("DiagnosticUnderlineError", { sp = c.red, undercurl = true })
hl("DiagnosticUnderlineWarn", { sp = c.orange, undercurl = true })
hl("DiagnosticUnderlineInfo", { sp = c.blue, undercurl = true })
hl("DiagnosticUnderlineHint", { sp = c.cyan, undercurl = true })
hl("DiagnosticVirtualTextError", { fg = c.red, bg = c.bg2 })
hl("DiagnosticVirtualTextWarn", { fg = c.orange, bg = c.bg2 })
hl("DiagnosticVirtualTextInfo", { fg = c.blue, bg = c.bg2 })
hl("DiagnosticVirtualTextHint", { fg = c.cyan, bg = c.bg2 })
hl("LspReferenceText", { bg = c.bg3 })
hl("LspReferenceRead", { bg = c.bg3 })
hl("LspReferenceWrite", { bg = c.bg3 })
hl("IblIndent", { fg = c.border })
hl("IblScope", { fg = c.muted })
hl("@variable", { fg = c.fg })
hl("@variable.builtin", { fg = c.red })
hl("@constant", { fg = c.orange })
hl("@constant.builtin", { fg = c.orange })
hl("@module", { fg = c.fg })
hl("@string", { fg = c.green })
hl("@number", { fg = c.orange })
hl("@boolean", { fg = c.orange })
hl("@function", { fg = c.blue })
hl("@function.builtin", { fg = c.cyan })
hl("@function.call", { fg = c.blue })
hl("@method", { fg = c.blue })
hl("@keyword", { fg = c.purple })
hl("@keyword.return", { fg = c.purple })
hl("@keyword.function", { fg = c.purple })
hl("@operator", { fg = c.cyan })
hl("@property", { fg = c.red })
hl("@field", { fg = c.red })
hl("@parameter", { fg = c.fg })
hl("@punctuation.bracket", { fg = c.fg })
hl("@punctuation.delimiter", { fg = c.fg })
hl("@tag", { fg = c.red })
hl("@tag.attribute", { fg = c.orange })
hl("@tag.delimiter", { fg = c.muted })
hl("@type", { fg = c.yellow })
hl("@type.builtin", { fg = c.yellow })
hl("@constructor", { fg = c.blue })
hl("@markup.heading", { fg = c.blue, bold = true })
hl("@markup.heading.1", { fg = c.blue, bold = true })
hl("@markup.heading.2", { fg = c.purple, bold = true })
hl("@markup.heading.3", { fg = c.cyan, bold = true })
hl("@markup.heading.4", { fg = c.green, bold = true })
hl("@markup.raw", { fg = c.green, bg = c.bg2 })
hl("@markup.link", { fg = c.blue, underline = true })
hl("@markup.link.url", { fg = c.cyan, underline = true })
hl("@markup.list", { fg = c.orange })
hl("@markup.quote", { fg = c.muted, italic = true })

-- Terminal ANSI
vim.g.terminal_color_0 = c.bg
vim.g.terminal_color_1 = c.red
vim.g.terminal_color_2 = c.green
vim.g.terminal_color_3 = c.yellow
vim.g.terminal_color_4 = c.blue
vim.g.terminal_color_5 = c.purple
vim.g.terminal_color_6 = c.cyan
vim.g.terminal_color_7 = c.fg
vim.g.terminal_color_8 = c.muted
vim.g.terminal_color_9 = c.red
vim.g.terminal_color_10 = c.green
vim.g.terminal_color_11 = c.yellow
vim.g.terminal_color_12 = c.blue
vim.g.terminal_color_13 = c.purple
vim.g.terminal_color_14 = c.cyan
vim.g.terminal_color_15 = c.fg

vim.g.minimal_theme_palette = { c.bg, c.fg, c.blue, c.purple, c.green, c.yellow, c.orange, c.muted }
