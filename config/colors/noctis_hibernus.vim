" Daylight - crisp high-clarity light theme
hi clear
if exists("syntax_on")
  syntax reset
endif
set background=light
let g:colors_name = "noctis_hibernus"

let s:bg = "#fafbfd"
let s:bg2 = "#f0f3f8"
let s:bg3 = "#e6ebf2"
let s:fg = "#1e2430"
let s:muted = "#4f5968"
let s:blue = "#2468c8"
let s:cyan = "#0f8b8d"
let s:green = "#2f7d4f"
let s:orange = "#b06a1a"
let s:red = "#c03545"
let s:purple = "#7c47c2"
let s:yellow = "#9a7b1f"
let s:sel = "#dce6f5"
let s:cursorline = "#eef2f8"
let s:border = "#d5dbe6"

function! s:hi(group, guifg, guibg, attr)
  let cmd = "hi " . a:group
  let cmd .= " guifg=" . (a:guifg == "" ? "NONE" : a:guifg)
  let cmd .= " guibg=" . (a:guibg == "" ? "NONE" : a:guibg)
  let cmd .= " gui=" . (a:attr == "" ? "NONE" : a:attr)
  let cmd .= " cterm=" . (a:attr == "" ? "NONE" : a:attr)
  exe cmd
endfunction

call s:hi("Normal", s:fg, s:bg, "")
call s:hi("NormalNC", s:fg, s:bg, "")
call s:hi("NormalFloat", s:fg, s:bg2, "")
call s:hi("FloatBorder", s:border, s:bg2, "")
call s:hi("FloatTitle", s:blue, s:bg2, "bold")
call s:hi("WinSeparator", s:border, "NONE", "")
call s:hi("VertSplit", s:border, "NONE", "")
call s:hi("SignColumn", "", s:bg, "")
call s:hi("LineNr", "#5f6b7a", s:bg, "")
call s:hi("CursorLineNr", s:blue, s:bg, "bold")
call s:hi("CursorLine", "", s:cursorline, "")
call s:hi("CursorColumn", "", s:cursorline, "")
call s:hi("ColorColumn", "", s:bg2, "")
call s:hi("Visual", "", s:sel, "")
call s:hi("VisualNOS", "", s:sel, "")
call s:hi("Search", s:fg, "#f2dfa8", "")
call s:hi("IncSearch", s:bg, s:blue, "bold")
call s:hi("CurSearch", s:bg, s:orange, "bold")
call s:hi("MatchParen", s:blue, "#d7e3f7", "bold")
call s:hi("Pmenu", s:fg, s:bg2, "")
call s:hi("PmenuSel", s:fg, s:sel, "bold")
call s:hi("PmenuSbar", "", s:bg3, "")
call s:hi("PmenuThumb", "", "#b8c5d8", "")
call s:hi("StatusLine", s:fg, s:bg2, "")
call s:hi("StatusLineNC", "#4f5968", s:bg2, "")
call s:hi("TabLine", "#4f5968", s:bg2, "")
call s:hi("TabLineSel", s:fg, s:bg, "bold")
call s:hi("TabLineFill", "", s:bg2, "")
call s:hi("WildMenu", s:bg, s:blue, "bold")
call s:hi("Folded", "#3f4958", s:bg2, "")
call s:hi("FoldColumn", "#5f6b7a", s:bg, "")
call s:hi("Directory", s:blue, "", "bold")
call s:hi("Title", s:blue, "", "bold")
call s:hi("ErrorMsg", s:red, "", "bold")
call s:hi("WarningMsg", s:orange, "", "bold")
call s:hi("ModeMsg", s:fg, "", "bold")
call s:hi("MoreMsg", s:green, "", "")
call s:hi("Question", s:green, "", "")
call s:hi("NonText", "#7a8696", "", "")
call s:hi("SpecialKey", "#7a8696", "", "")
call s:hi("Whitespace", "#9aa5b5", "", "")
call s:hi("EndOfBuffer", "#9aa5b5", "", "")
call s:hi("Comment", s:muted, "", "italic")
call s:hi("Constant", s:orange, "", "")
call s:hi("String", s:green, "", "")
call s:hi("Character", s:green, "", "")
call s:hi("Number", s:orange, "", "")
call s:hi("Boolean", s:orange, "", "")
call s:hi("Float", s:orange, "", "")
call s:hi("Identifier", s:red, "", "")
call s:hi("Function", s:blue, "", "")
call s:hi("Statement", s:purple, "", "")
call s:hi("Conditional", s:purple, "", "")
call s:hi("Repeat", s:purple, "", "")
call s:hi("Label", s:purple, "", "")
call s:hi("Operator", s:cyan, "", "")
call s:hi("Keyword", s:purple, "", "")
call s:hi("Exception", s:purple, "", "")
call s:hi("PreProc", s:cyan, "", "")
call s:hi("Include", s:purple, "", "")
call s:hi("Define", s:purple, "", "")
call s:hi("Macro", s:cyan, "", "")
call s:hi("Type", s:yellow, "", "")
call s:hi("StorageClass", s:purple, "", "")
call s:hi("Structure", s:yellow, "", "")
call s:hi("Typedef", s:yellow, "", "")
call s:hi("Special", s:cyan, "", "")
call s:hi("SpecialChar", s:orange, "", "")
call s:hi("Tag", s:blue, "", "")
call s:hi("Delimiter", s:fg, "", "")
call s:hi("Underlined", s:blue, "", "underline")
call s:hi("Bold", "", "", "bold")
call s:hi("Italic", "", "", "italic")
call s:hi("Error", s:red, "", "")
call s:hi("Todo", s:bg, s:yellow, "bold")
call s:hi("DiffAdd", "#1f6f43", "#e6f4ea", "")
call s:hi("DiffChange", "#8a5a00", "#fbf3d5", "")
call s:hi("DiffDelete", "#b42334", "#fdebec", "")
call s:hi("DiffText", s:blue, "#dbe8fb", "bold")
call s:hi("GitSignsAdd", s:green, s:bg, "")
call s:hi("GitSignsChange", s:orange, s:bg, "")
call s:hi("GitSignsDelete", s:red, s:bg, "")
call s:hi("DiagnosticError", s:red, "", "")
call s:hi("DiagnosticWarn", s:orange, "", "")
call s:hi("DiagnosticInfo", s:blue, "", "")
call s:hi("DiagnosticHint", s:cyan, "", "")
call s:hi("DiagnosticOk", s:green, "", "")
call s:hi("DiagnosticUnderlineError", "", "", "undercurl")
call s:hi("DiagnosticUnderlineWarn", "", "", "undercurl")
call s:hi("DiagnosticUnderlineInfo", "", "", "undercurl")
call s:hi("DiagnosticUnderlineHint", "", "", "undercurl")
call s:hi("LspReferenceText", "", s:bg3, "")
call s:hi("LspReferenceRead", "", s:bg3, "")
call s:hi("LspReferenceWrite", "", s:bg3, "")
call s:hi("IblIndent", "#d7dde7", "", "")
call s:hi("IblScope", "#aeb8c9", "", "")
call s:hi("@variable", s:fg, "", "")
call s:hi("@variable.builtin", s:red, "", "")
call s:hi("@constant", s:orange, "", "")
call s:hi("@constant.builtin", s:orange, "", "")
call s:hi("@module", s:fg, "", "")
call s:hi("@string", s:green, "", "")
call s:hi("@number", s:orange, "", "")
call s:hi("@boolean", s:orange, "", "")
call s:hi("@function", s:blue, "", "")
call s:hi("@function.builtin", s:cyan, "", "")
call s:hi("@function.call", s:blue, "", "")
call s:hi("@method", s:blue, "", "")
call s:hi("@keyword", s:purple, "", "")
call s:hi("@keyword.return", s:purple, "", "")
call s:hi("@keyword.function", s:purple, "", "")
call s:hi("@operator", s:cyan, "", "")
call s:hi("@property", s:red, "", "")
call s:hi("@field", s:red, "", "")
call s:hi("@parameter", s:fg, "", "")
call s:hi("@punctuation.bracket", s:fg, "", "")
call s:hi("@punctuation.delimiter", s:fg, "", "")
call s:hi("@tag", s:red, "", "")
call s:hi("@tag.attribute", s:orange, "", "")
call s:hi("@tag.delimiter", s:muted, "", "")
call s:hi("@type", s:yellow, "", "")
call s:hi("@type.builtin", s:yellow, "", "")
call s:hi("@constructor", s:blue, "", "")
delfunction s:hi


" Hibernus overrides
let s:bg = "#f4f6f6"
let s:fg = "#005661"
exe "hi Normal guifg=" . s:fg . " guibg=" . s:bg
exe "hi NormalNC guifg=" . s:fg . " guibg=" . s:bg
exe "hi NormalFloat guifg=" . s:fg . " guibg=" . s:bg
exe "hi LineNr guifg=" . "#5a7a7e" . " guibg=" . s:bg
exe "hi Comment guifg=" . "#5a7a7e" . " gui=italic"
exe "hi StatusLine guifg=" . s:fg . " guibg=" . s:bg
exe "hi TabLineSel guifg=" . s:fg . " guibg=" . s:bg . " gui=bold"

" Expose a compact main-color palette for theme selectors/previews
let g:minimal_theme_palette = [s:bg, s:fg, s:blue, s:purple, s:green, s:yellow, s:orange, s:muted]
