-- ===================================================================
-- Noctis Bordo Theme for Minimal Code Editor
-- Noctis Bordo - VS Code port
-- Palette + shared highlight body lives in minimal_colorscheme_lib
-- ===================================================================
local lib = require("minimal_colorscheme_lib")

lib.build({
  name = "bordo",
  c = {
    bg = "#272022",
    bg_dark = "#1a1517",
    bg_sidebar = "#272022",
    bg_status = "#332a2d",
    bg_surface = "#3d3236",
    bg_float = "#3d3236",
    bg_highlight = "#4a3d42",
    bg_visual = "#88445c",
    fg = "#cbbec2",
    fg_dark = "#a8989c",
    fg_muted = "#7a6a6f",
    fg_gutter = "#47393e",
    border = "#3a2f33",
    border_focus = "#df769b",
    border_float = "#4a3d42",
    fn = "#e798b3",
    type = "#df769b",
    kw = "#e66533",
    str = "#49e9a6",
    const = "#e69533",
    op = "#a8989c",
    preproc = "#e798b3",
    var = "#cbbec2",
    comment = "#7a6a6f",
    git_add = "#49e9a6",
    git_change = "#e69533",
    git_delete = "#e66533",
    error = "#e66533",
    warn = "#e69533",
    info = "#e798b3",
    hint = "#49e9a6",
    diag_err_bg = "#2a1818",
    diag_warn_bg = "#2a1f10",
    diag_info_bg = "#221a22",
    diag_hint_bg = "#182018",
  },
  palette = { "#272022", "#cbbec2", "#e798b3", "#e66533", "#49e9a6", "#df769b", "#e69533", "#7a6a6f" },
})
