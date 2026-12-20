-- ===================================================================
-- Nocturne Theme for Minimal Code Editor
-- Gothic Black Velvet, Mahogany & Dragon Ruby (#0b0709)
-- Palette + shared highlight body lives in minimal_colorscheme_lib
-- ===================================================================
local lib = require("minimal_colorscheme_lib")

lib.build({
  name = "nocturne",
  c = {
    bg = "#0b0709",
    bg_dark = "#070406",
    bg_sidebar = "#0b0709",
    bg_status = "#110b0e",
    bg_surface = "#191015",
    bg_float = "#1e131a",
    bg_highlight = "#271822",
    bg_visual = "#3d2235",
    fg = "#e2d9dd",
    fg_dark = "#b59fad",
    fg_muted = "#7d6575",
    fg_gutter = "#4a3643",
    border = "#271721",
    border_focus = "#e63946",
    border_float = "#382130",
    fn = "#e09f3e",
    type = "#b56576",
    kw = "#e63946",
    str = "#70c1b3",
    const = "#ff9f1c",
    op = "#c08497",
    preproc = "#9d4edd",
    var = "#dfd3d9",
    comment = "#78596b",
    git_add = "#70c1b3",
    git_change = "#e09f3e",
    git_delete = "#e63946",
    error = "#e63946",
    warn = "#ff9f1c",
    info = "#c08497",
    hint = "#70c1b3",
    diag_err_bg = "#291114",
    diag_warn_bg = "#281b10",
    diag_info_bg = "#22141f",
    diag_hint_bg = "#12201e",
  },
  palette = { "#0b0709", "#e2d9dd", "#e09f3e", "#e63946", "#70c1b3", "#b56576", "#ff9f1c", "#9d4edd" },
})
