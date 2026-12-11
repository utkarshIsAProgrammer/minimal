-- =============================================================================
-- MINIMAL TERMINAL COLORS MODULE - ANSI Color Palette
-- =============================================================================
local M = {}

local function _term_hex_to_rgb(c)
  c = c:gsub("#", "")
  return tonumber(c:sub(1, 2), 16), tonumber(c:sub(3, 4), 16), tonumber(c:sub(5, 6), 16)
end

local function _term_rgb_to_hex(r, g, b)
  return string.format("#%02x%02x%02x", math.floor(r + 0.5), math.floor(g + 0.5), math.floor(b + 0.5))
end

local function _term_rel_lum(hex)
  local r, g, b = _term_hex_to_rgb(hex)
  local function lin(c) c = c / 255; return c <= 0.03928 and c / 12.92 or ((c + 0.055) / 1.055) ^ 2.4 end
  return 0.2126 * lin(r) + 0.7152 * lin(g) + 0.0722 * lin(b)
end

local function _term_contrast(hex_a, hex_b)
  local l1 = _term_rel_lum(hex_a)
  local l2 = _term_rel_lum(hex_b)
  return (math.max(l1, l2) + 0.05) / (math.min(l1, l2) + 0.05)
end

local function _term_mix_hex(hex_a, hex_b, t)
  local r1, g1, b1 = _term_hex_to_rgb(hex_a)
  local r2, g2, b2 = _term_hex_to_rgb(hex_b)
  return _term_rgb_to_hex(r1 + (r2 - r1) * t, g1 + (g2 - g1) * t, b1 + (b2 - b1) * t)
end

local function _term_ensure_contrast(hex, ref_bgs, min_ratio, target_hex)
  for _, bg in ipairs(ref_bgs) do
    if _term_contrast(hex, bg) < min_ratio then
      hex = _term_mix_hex(hex, target_hex, 0.15)
    end
  end
  return hex
end

M.apply = function()
  local ok_t, theme = pcall(require, "minimal_themes")
  if not ok_t or not theme.get_active_palette then return end
  local p = theme.get_active_palette()

  local bg = p.bg0 or p.bg or "#1e1e2e"
  local fg = p.fg0 or p.fg or "#cdd6f4"
  local red = p.red or "#f38ba8"
  local green = p.green or "#a6e3a1"
  local yellow = p.yellow or "#f9e2af"
  local blue = p.blue or "#89b4fa"
  local magenta = p.magenta or "#f5c2e7"
  local cyan = p.cyan or "#94e2d5"
  local bright_black = p.grey0 or "#45475a"

  local ref_bgs = { bg, p.bg1 or "#24273a", p.bg2 or "#2e2e3e" }
  local min_ratio = 4.5

  red = _term_ensure_contrast(red, ref_bgs, min_ratio, fg)
  green = _term_ensure_contrast(green, ref_bgs, min_ratio, fg)
  yellow = _term_ensure_contrast(yellow, ref_bgs, min_ratio, bg)
  blue = _term_ensure_contrast(blue, ref_bgs, min_ratio, fg)
  magenta = _term_ensure_contrast(magenta, ref_bgs, min_ratio, fg)
  cyan = _term_ensure_contrast(cyan, ref_bgs, min_ratio, bg)
  bright_black = _term_ensure_contrast(bright_black, ref_bgs, min_ratio, fg)

  local palette = {
    [0] = bg, [1] = red, [2] = green, [3] = yellow, [4] = blue,
    [5] = magenta, [6] = cyan, [7] = fg, [8] = bright_black, [9] = red,
    [10] = green, [11] = yellow, [12] = blue, [13] = magenta, [14] = cyan, [15] = fg,
  }

  if vim.fn.has("nvim-0.10") == 1 then
    for i = 0, 15 do
      vim.g["terminal_color_" .. i] = palette[i]
    end
  else
    local t = {}
    for i = 0, 15 do t[i + 1] = palette[i] end
    vim.g.terminal_ansi_colors = t
  end
end

_G.apply_terminal_ansi_colors = M.apply

return M