" Mint Breeze - airy seafoam porcelain light & ocean cyan
hi clear
if exists("syntax_on")
  syntax reset
endif
let g:minimal_colors_pre_cleared = 1
runtime colors/daylight.vim
unlet g:minimal_colors_pre_cleared
let g:colors_name = "mint_breeze"

let s:bg = "#f3faf7"
let s:bg2 = "#e8f3ee"
let s:bg3 = "#dcece4"
let s:fg = "#1a2b26"
let s:muted = "#4e665c"
let s:blue = "#1f7a8c"
let s:cyan = "#0f8b8d"
let s:green = "#2f8f6a"
let s:orange = "#a06a1a"
let s:red = "#b43a4a"
let s:purple = "#6a5a8a"
let s:yellow = "#7a8a1f"
let s:sel = "#d6ece2"
let s:cursorline = "#eaf3ef"
let s:border = "#c9ddd3"

exe "hi Normal guifg=" . s:fg . " guibg=" . s:bg
exe "hi NormalNC guifg=" . s:fg . " guibg=" . s:bg
exe "hi NormalFloat guifg=" . s:fg . " guibg=" . s:bg2
exe "hi FloatBorder guifg=" . s:border . " guibg=" . s:bg2
exe "hi WinSeparator guifg=" . s:border . " guibg=NONE"
exe "hi VertSplit guifg=" . s:border . " guibg=NONE"
exe "hi SignColumn guibg=" . s:bg
exe "hi LineNr guifg=#5f786c guibg=" . s:bg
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
exe "hi Search guifg=" . s:fg . " guibg=#d8efe4"
exe "hi IncSearch guifg=" . s:bg . " guibg=" . s:blue . " gui=bold"
exe "hi MatchParen guifg=" . s:blue . " guibg=#dceee6 gui=bold"
exe "hi IblIndent guifg=#bfd6ca"
exe "hi IblScope guifg=#8aa89a"

exe "hi NonText guifg=#6a8278"
exe "hi SpecialKey guifg=#6a8278"
exe "hi Whitespace guifg=#95ada2"
exe "hi EndOfBuffer guifg=#95ada2"
exe "hi Folded guifg=#355048 guibg=" . s:bg2
exe "hi FoldColumn guifg=#5f786c guibg=" . s:bg
set background=light

" Expose a compact main-color palette for theme selectors/previews
let g:minimal_theme_palette = [s:bg, s:fg, s:blue, s:purple, s:green, s:yellow, s:orange, s:muted]
