" Warm Latte - glare-free warm parchment cream & espresso ink
hi clear
if exists("syntax_on")
  syntax reset
endif
let g:minimal_colors_pre_cleared = 1
runtime colors/daylight.vim
unlet g:minimal_colors_pre_cleared
let g:colors_name = "warm_latte"

let s:bg = "#f6f1e7"
let s:bg2 = "#efe7d8"
let s:bg3 = "#e6ddc8"
let s:fg = "#2a2118"
let s:muted = "#5f5342"
let s:blue = "#6b4f2a"
let s:cyan = "#3f7a6e"
let s:green = "#5a7a3a"
let s:orange = "#a0522d"
let s:red = "#a83a3a"
let s:purple = "#7a4f7a"
let s:yellow = "#8a6a1f"
let s:sel = "#e8ddc4"
let s:cursorline = "#f0e8d6"
let s:border = "#d8ccb2"

" Re-apply core groups with warm palette
exe "hi Normal guifg=" . s:fg . " guibg=" . s:bg
exe "hi NormalNC guifg=" . s:fg . " guibg=" . s:bg
exe "hi NormalFloat guifg=" . s:fg . " guibg=" . s:bg2
exe "hi FloatBorder guifg=" . s:border . " guibg=" . s:bg2
exe "hi WinSeparator guifg=" . s:border . " guibg=NONE"
exe "hi VertSplit guifg=" . s:border . " guibg=NONE"
exe "hi SignColumn guibg=" . s:bg
exe "hi LineNr guifg=#6a5d4a guibg=" . s:bg
exe "hi CursorLineNr guifg=" . s:blue . " guibg=" . s:bg . " gui=bold"
exe "hi CursorLine guibg=" . s:cursorline
exe "hi Visual guibg=" . s:sel
exe "hi Pmenu guifg=" . s:fg . " guibg=" . s:bg2
exe "hi PmenuSel guifg=" . s:fg . " guibg=" . s:sel . " gui=bold"
exe "hi PmenuSbar guibg=" . s:bg3
exe "hi StatusLine guifg=" . s:fg . " guibg=" . s:bg2
exe "hi StatusLineNC guifg=" . s:muted . " guibg=" . s:bg2
exe "hi TabLine guifg=" . s:muted . " guibg=" . s:bg2
exe "hi TabLineSel guifg=" . s:fg . " guibg=" . s:bg . " gui=bold"
exe "hi TabLineFill guibg=" . s:bg2
exe "hi Comment guifg=" . s:muted . " gui=italic"
exe "hi Directory guifg=" . s:blue . " gui=bold"
exe "hi Title guifg=" . s:blue . " gui=bold"
exe "hi Function guifg=" . s:blue
exe "hi Keyword guifg=" . s:purple
exe "hi Statement guifg=" . s:purple
exe "hi Type guifg=" . s:yellow
exe "hi Constant guifg=" . s:orange
exe "hi String guifg=" . s:green
exe "hi Number guifg=" . s:orange
exe "hi Operator guifg=" . s:cyan
exe "hi Special guifg=" . s:cyan
exe "hi Error guifg=" . s:red
exe "hi Todo guifg=" . s:bg . " guibg=" . s:yellow . " gui=bold"
exe "hi Search guifg=" . s:fg . " guibg=#f0e0b8"
exe "hi IncSearch guifg=" . s:bg . " guibg=" . s:blue . " gui=bold"
exe "hi MatchParen guifg=" . s:blue . " guibg=#efe0c8 gui=bold"
exe "hi IblIndent guifg=#d2c4a8"
exe "hi IblScope guifg=#9a8768"

exe "hi NonText guifg=#7a6d5a"
exe "hi SpecialKey guifg=#7a6d5a"
exe "hi Whitespace guifg=#a89a84"
exe "hi EndOfBuffer guifg=#a89a84"
exe "hi Folded guifg=#4a3f30 guibg=" . s:bg2
exe "hi FoldColumn guifg=#6a5d4a guibg=" . s:bg
set background=light

" Expose a compact main-color palette for theme selectors/previews
let g:minimal_theme_palette = [s:bg, s:fg, s:blue, s:purple, s:green, s:yellow, s:orange, s:muted]
