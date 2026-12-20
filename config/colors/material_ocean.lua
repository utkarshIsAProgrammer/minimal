-- ===================================================================
-- Material Ocean Theme for Minimal Code Editor
-- Material Ocean - Deep ocean dark, VS Code port
-- Palette + shared highlight body lives in minimal_colorscheme_lib
-- ===================================================================
local lib = require("minimal_colorscheme_lib")

lib.build({
  name = "material_ocean",
  c = {
    bg = "#0b0e17",
    bg_dark = "#060810",
    bg_sidebar = "#0b0e17",
    bg_status = "#080b14",
    bg_surface = "#121622",
    bg_float = "#121622",
    bg_highlight = "#181d2e",
    bg_visual = "#2a3148",
    fg = "#7a83a8",
    fg_dark = "#5e6688",
    fg_muted = "#3a4060",
    fg_gutter = "#3a4060",
    border = "#151a28",
    border_focus = "#82aaff",
    border_float = "#2a3148",
    fn = "#82aaff",
    type = "#ffcb6b",
    kw = "#c792ea",
    str = "#c3e88d",
    const = "#f78c6c",
    op = "#6fa8dc",
    preproc = "#c792ea",
    var = "#7a83a8",
    comment = "#3a4060",
    git_add = "#c3e88d",
    git_change = "#ffcb6b",
    git_delete = "#f07178",
    error = "#f07178",
    warn = "#ffcb6b",
    info = "#82aaff",
    hint = "#89ddff",
    diag_err_bg = "#1a1014",
    diag_warn_bg = "#1a1810",
    diag_info_bg = "#101420",
    diag_hint_bg = "#101820",
  },
  palette = { "#0b0e17", "#7a83a8", "#82aaff", "#c792ea", "#c3e88d", "#ffcb6b", "#f78c6c", "#89ddff" },
})
