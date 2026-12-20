-- ===================================================================
-- Retro Amber Theme for Minimal Code Editor
-- Colorful retro on dark brown (#191008)
-- Palette + shared highlight body lives in minimal_colorscheme_lib;
-- this theme remaps the terminal ANSI colors and inverts picker
-- selection (amber selection bar on dark text).
-- ===================================================================
local lib = require("minimal_colorscheme_lib")

lib.build({
  name = "retro_crt",
  c = {
    bg = "#191008",
    bg_dark = "#110905",
    bg_sidebar = "#191008",
    bg_status = "#140c06",
    bg_surface = "#221608",
    bg_float = "#221608",
    bg_highlight = "#2d1d0d",
    bg_visual = "#452b14",
    fg = "#eed9a8",
    fg_dark = "#d3b578",
    fg_muted = "#a68a5c",
    fg_gutter = "#7d6440",
    border = "#382612",
    border_focus = "#e8b64c",
    border_float = "#6b4e2e",
    fn = "#e8b64c",
    type = "#6aae9f",
    kw = "#e0703a",
    str = "#b5bd62",
    const = "#d98a7a",
    op = "#c9a06a",
    preproc = "#a67aa0",
    var = "#eed9a8",
    comment = "#8a7a5c",
    git_add = "#b5bd62",
    git_change = "#e8b64c",
    git_delete = "#c94f42",
    error = "#c94f42",
    warn = "#d9a441",
    info = "#6aae9f",
    hint = "#b5bd62",
    diag_err_bg = "#2c130d",
    diag_warn_bg = "#2c1e0c",
    diag_info_bg = "#12201b",
    diag_hint_bg = "#1d1f12",
    raw_bg = "#201507",
  },
  palette = { "#191008", "#eed9a8", "#e8b64c", "#e0703a", "#b5bd62", "#6aae9f", "#a67aa0", "#d98a7a" },
  term15 = "#ffe9c4",
  term = { [1] = "error", [3] = "warn", [4] = "fn", [6] = "info", [11] = "const", [12] = "fn", [14] = "info" },
  mini = { Azure = "#d69f5e", Blue = "#c79c5e", Cyan = "#a8c0a0", Orange = "warn", Red = "error", Yellow = "fn" },
  overrides = function(hl, c)
    hl("PmenuSel", { fg = c.bg, bg = c.fn, bold = true, blend = 0 })
    hl("PmenuKindSel", { fg = c.bg, bg = c.fn, bold = true, blend = 0 })
    hl("PmenuExtraSel", { fg = c.bg, bg = c.fn, blend = 0 })
    hl("SnacksPickerSelected", { fg = c.bg, bg = c.fn, bold = true })
  end,
})
