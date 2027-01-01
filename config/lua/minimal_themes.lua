-- =============================================================================
-- MINIMAL CODE EDITOR - THEME & FONT CONFIGURATION ENGINE
-- =============================================================================
local M = {}
if _G._minimal_themes_loaded and type(_G._minimal_themes_module) == "table" then
  return _G._minimal_themes_module
end
_G._minimal_themes_loaded = true
_G._minimal_themes_module = M
local _minimal_themes_loaded = true

local prefs = require("minimal_prefs")
local core_utils = require("minimal_core_utils")
local minimal_ui_state = require("minimal_ui_state")

local safe_autocmd = core_utils.safe_autocmd
local minimal_tree_sort = core_utils.minimal_tree_sort
local find_editor_win = core_utils.find_editor_win

-- Lazy require to avoid circular dependency (chrome -> themes -> chrome)
local function get_chrome()
  return require("minimal_chrome")
end

local ThemeEngine = {}
ThemeEngine.themes = {
  {
    id = "cyberaurora",
    name = "Aurora",
    desc = "High-contrast Electric Aurora on Deep Midnight",
    is_light = false,
    accent = "#00d9ff",
    palette = { "#07070f", "#e2ebf5", "#00e5ff", "#bf7af0", "#ff5ea0", "#ffd166", "#38ef7d", "#ff9f43" },
  },
  {
    id = "daylight",
    name = "Daylight",
    desc = "Crisp High-Clarity Light Theme on Clean Porcelain (#fafbfd)",
    is_light = true,
    accent = "#1e5bb8",
    palette = { "#fafbfd", "#1e2430", "#2468c8", "#7c47c2", "#2f7d4f", "#9a7b1f", "#b06a1a", "#c03545" },
  },
  {
    id = "nocturne",
    name = "Nocturne",
    desc = "Gothic Black Velvet, Mahogany & Dragon Ruby (#0b0709)",
    is_light = false,
    accent = "#c93048",
    palette = { "#0b0709", "#e2d9dd", "#e09f3e", "#e63946", "#70c1b3", "#b56576", "#ff9f1c", "#9d4edd" },
  },
  {
    id = "sakura",
    name = "Sakura",
    desc = "Velvet Nocturnal Plum & Blooming Cherry Neon (#0c0712)",
    is_light = false,
    accent = "#c96aee",
    palette = { "#0c0712", "#fce7f3", "#f472b6", "#ec4899", "#fbcfe8", "#c084fc", "#fbbf24", "#34d399" },
  },
  {
    id = "synthwave",
    name = "Synthwave",
    desc = "1984 Arcade Neon Fuchsia, Cyan & Sun Orange (#0d091a)",
    is_light = false,
    accent = "#ff00ff",
    palette = { "#0d091a", "#fdf4ff", "#00f0ff", "#ff2a85", "#05ffa1", "#ffaa00", "#ff7b00", "#ffee55" },
  },
  {
    id = "mint_breeze",
    name = "Mint Breeze",
    desc = "Airy Seafoam Porcelain Light & Ocean Cyan (#f3faf7)",
    is_light = true,
    accent = "#0f8b8d",
    palette = { "#f3faf7", "#1a2b26", "#1f7a8c", "#6a5a8a", "#2f8f6a", "#7a8a1f", "#a06a1a", "#b43a4a" },
  },
  {
    id = "bordo",
    name = "Noctis Bordo",
    desc = "Noctis dark warm rose (#272022)",
    is_light = false,
    accent = "#c93048",
    palette = { "#272022", "#cbbec2", "#e798b3", "#e66533", "#49e9a6", "#df769b", "#e69533", "#7a6a6f" },
  },
  {
    id = "noctis_lux",
    name = "Noctis Lux",
    desc = "Noctis light warm orange (#fef8ec)",
    is_light = true,
    accent = "#a06a1a",
    palette = { "#fef8ec", "#005661", "#0095a8", "#ff5792", "#00b368", "#f49725", "#b3694d", "#8ca6a6" },
  },
  {
    id = "material_ocean",
    name = "Material Ocean",
    desc = "Material Ocean - Darker blue-black blend (#0b0e17)",
    is_light = false,
    accent = "#2468c8",
    palette = { "#0b0e17", "#7a83a8", "#82aaff", "#c792ea", "#c3e88d", "#ffcb6b", "#f78c6c", "#89ddff" },
  },
  {
    id = "retro_crt",
    name = "Retro Amber",
    desc = "Colorful retro on dark brown (#191008)",
    is_light = false,
    accent = "#e8b64c",
    palette = { "#191008", "#eed9a8", "#e8b64c", "#e0703a", "#b5bd62", "#6aae9f", "#a67aa0", "#d98a7a" },
  },
  {
    id = "cosmos",
    name = "Cosmos",
    desc = "AstroNvim dark look, renamed (#1A1D23)",
    is_light = false,
    accent = "#50A4E9",
    palette = { "#1A1D23", "#9B9FA9", "#5EB7FF", "#DD97F1", "#87C05F", "#DFAB25", "#F5983A", "#4AC2B8" },
  },
  {
    id = "arctic_day",
    name = "Arctic Day",
    desc = "Bright arctic white with cool slate and blue (#fbfcfd)",
    is_light = true,
    accent = "#2e6ea8",
    palette = { "#fbfcfd", "#1f252b", "#2e6ea8", "#6a58b0", "#3a8058", "#8a7218", "#b06a2a", "#1f848a" },
  },
  {
    id = "blossom_paper",
    name = "Blossom Paper",
    desc = "Soft rose paper with plum and garden green (#fcf7f8)",
    is_light = true,
    accent = "#4a72b0",
    palette = { "#fcf7f8", "#2a2226", "#4a72b0", "#8058a8", "#4a8458", "#907020", "#b06a3a", "#2f8484" },
  },
  {
    id = "carbon_mint",
    name = "Carbon Mint",
    desc = "Carbon dark with mint and sky accents, crisp but soft (#121515)",
    is_light = false,
    accent = "#86b2e0",
    palette = { "#121515", "#dde6e3", "#86b2e0", "#b8a4de", "#9cd08e", "#e6d48a", "#deb27a", "#7fd4b0" },
  },
  {
    id = "clay_paper",
    name = "Clay Paper",
    desc = "Warm clay and terracotta on soft cream, gentle daylight (#faf6f0)",
    is_light = true,
    accent = "#3a6ea0",
    palette = { "#faf6f0", "#2a2420", "#3a6ea0", "#7a5aa0", "#4a7a48", "#8a6a18", "#a86228", "#2f7f78" },
  },
  {
    id = "cloud_blue",
    name = "Cloud Blue",
    desc = "Cool cloud white with calm blue ink (#f6f9fc)",
    is_light = true,
    accent = "#2f6fb0",
    palette = { "#f6f9fc", "#1f2730", "#2f6fb0", "#6f58b8", "#3a8458", "#8a7018", "#b06a28", "#1f8a8a" },
  },
  {
    id = "copper_veil",
    name = "Copper Dusk",
    desc = "Copper and teal on deep brown-black, warm and calm (#151210)",
    is_light = false,
    accent = "#8aaac2",
    palette = { "#151210", "#e4d9d0", "#8aaac2", "#c29ab8", "#9fbe86", "#d8c07a", "#d38a5a", "#7fbab0" },
  },
  {
    id = "dune_night",
    name = "Warm Dune",
    desc = "Warm sand and clay on charcoal, low contrast for late night (#171411)",
    is_light = false,
    accent = "#8fa6c4",
    palette = { "#171411", "#e6dccd", "#8fa6c4", "#c19ab0", "#a8bf86", "#e0c27a", "#d6a46a", "#8fbfae" },
  },
  {
    id = "ember_dusk",
    name = "Ember Dusk",
    desc = "Soft ember orange and rose on charcoal, warm late night (#161210)",
    is_light = false,
    accent = "#93a8c8",
    palette = { "#161210", "#eadfd7", "#93a8c8", "#c8a0bf", "#a8c28a", "#e4c87a", "#e09a6a", "#8fc0b2" },
  },
  {
    id = "everforest_dark",
    name = "Everforest",
    desc = "Soft warm forest charcoal with gentle sage and cream (#2d353b)",
    is_light = false,
    accent = "#7fbbb3",
    palette = { "#2d353b", "#d3c6aa", "#7fbbb3", "#d699b6", "#a7c080", "#dbbc7f", "#e69875", "#83c092" },
  },
  {
    id = "everforest_light",
    name = "Paper Forest",
    desc = "Warm parchment paper with soft olive, slate and terracotta (#f8f5e8)",
    is_light = true,
    accent = "#3a94c5",
    palette = { "#f8f5e8", "#4b565c", "#3a94c5", "#c06d95", "#6f9a00", "#b88400", "#e07a3d", "#35a77c" },
  },
  {
    id = "frost_peak",
    name = "Frost Peak",
    desc = "Cool blue-gray with icy cyan, clear and gentle (#101418)",
    is_light = false,
    accent = "#88aee0",
    palette = { "#101418", "#dce6ee", "#88aee0", "#b09ad8", "#92c9a0", "#e0d08a", "#d8b07a", "#88c7d8" },
  },
  {
    id = "github_dimmed",
    name = "GitHub Dimmed",
    desc = "Balanced soft neutral slate inspired by VS Code GitHub Dimmed (#22272e)",
    is_light = false,
    accent = "#6cb6ff",
    palette = { "#22272e", "#adbac7", "#6cb6ff", "#dcbdfb", "#8ddb8c", "#e3b341", "#f69d50", "#76d7c4" },
  },
  {
    id = "github_light",
    name = "GitHub Light",
    desc = "Clean soft paper inspired by VS Code GitHub Light (#ffffff)",
    is_light = true,
    accent = "#0969da",
    palette = { "#ffffff", "#24292f", "#0969da", "#8250df", "#1a7f37", "#9a6700", "#bc4c00", "#1b7c83" },
  },
  {
    id = "graphite_lime",
    name = "Graphite Sage",
    desc = "Neutral graphite with a fresh lime accent, low eye strain (#141515)",
    is_light = false,
    accent = "#8fb0d0",
    palette = { "#141515", "#dfe3df", "#8fb0d0", "#b8a6d4", "#b7d36a", "#e0d27a", "#d8b070", "#8ec9be" },
  },
  {
    id = "gruvbox_soft",
    name = "Warm Charcoal",
    desc = "Easy-on-eyes warm charcoal with soft olive and mustard (#32302f)",
    is_light = false,
    accent = "#7daea3",
    palette = { "#32302f", "#d4be98", "#7daea3", "#d3869b", "#a9b665", "#d8a657", "#e78a4e", "#89b482" },
  },
  {
    id = "honey_night",
    name = "Honey Evening",
    desc = "Golden honey on deep umber, warm and readable (#17140f)",
    is_light = false,
    accent = "#94aeda",
    palette = { "#17140f", "#eee6d2", "#94aeda", "#c2a0c8", "#a8c884", "#e2c06a", "#e2a85a", "#8ec8b4" },
  },
  {
    id = "ink_cobalt",
    name = "Cobalt Ink",
    desc = "Deep ink blue with cobalt and soft cyan highlights (#0f141b)",
    is_light = false,
    accent = "#6aa8f0",
    palette = { "#0f141b", "#dbe5f2", "#6aa8f0", "#b39ae4", "#90caa0", "#e4d07a", "#e0b06a", "#7cc8da" },
  },
  {
    id = "latte",
    name = "Soft Latte",
    desc = "Warm cream light theme with gentle sapphire, mauve and sage (#eff1f5)",
    is_light = true,
    accent = "#1e66f5",
    palette = { "#eff1f5", "#4c4f69", "#1e66f5", "#8839ef", "#40a02b", "#b87c14", "#fe640b", "#179299" },
  },
  {
    id = "lavender_dusk",
    name = "Lavender Dusk",
    desc = "Muted lavender and plum, soft contrast for night work (#14121a)",
    is_light = false,
    accent = "#90a8e2",
    palette = { "#14121a", "#e2deea", "#90a8e2", "#b7a2e0", "#9acc9e", "#e6d48a", "#e2b07a", "#86c8d4" },
  },
  {
    id = "lavender_mist",
    name = "Lavender Mist",
    desc = "Airy lavender light with soft violet ink (#f8f7fb)",
    is_light = true,
    accent = "#4a6fb0",
    palette = { "#f8f7fb", "#26232e", "#4a6fb0", "#6f5aa8", "#3f825a", "#8a701c", "#b06a30", "#2f8488" },
  },
  {
    id = "meadow_light",
    name = "Meadow Light",
    desc = "Fresh meadow white with green and soil tones (#f7faf6)",
    is_light = true,
    accent = "#3f6ea8",
    palette = { "#f7faf6", "#232a22", "#3f6ea8", "#6f5aa8", "#3f7a4a", "#8a7218", "#a86a2a", "#2f8080" },
  },
  {
    id = "midnight_sage",
    name = "Midnight Sage",
    desc = "Blue-green sage on midnight, quiet and focused (#101615)",
    is_light = false,
    accent = "#8aadd4",
    palette = { "#101615", "#d9e6e0", "#8aadd4", "#b4a2d6", "#9fce90", "#e2d08a", "#ddb07a", "#8fc4a4" },
  },
  {
    id = "mocha",
    name = "Soft Mocha",
    desc = "Cozy slate-plum dark with pastel sky, peach and mint (#1e1e2e)",
    is_light = false,
    accent = "#89b4fa",
    palette = { "#1e1e2e", "#cdd6f4", "#89b4fa", "#cba6f7", "#a6e3a1", "#f9e2af", "#fab387", "#94e2d5" },
  },
  {
    id = "moss_grove",
    name = "Moss Grove",
    desc = "Deep forest green with moss and warm amber, easy on eyes (#121613)",
    is_light = false,
    accent = "#7fb4ca",
    palette = { "#121613", "#d7e2d4", "#7fb4ca", "#b39bc8", "#8fbf7a", "#d7c47a", "#d4a46a", "#7fbf9e" },
  },
  {
    id = "nebula_drift",
    name = "Evening Plum",
    desc = "Indigo space with soft violet and cyan starlight (#12111a)",
    is_light = false,
    accent = "#8aa8f0",
    palette = { "#12111a", "#dddaea", "#8aa8f0", "#a78bfa", "#8fd4a8", "#e6d07a", "#e3a86a", "#7fd0d8" },
  },
  {
    id = "nord",
    name = "Nord",
    desc = "Cool arctic slate with soft frost blues and muted sage (#2e3440)",
    is_light = false,
    accent = "#81a1c1",
    palette = { "#2e3440", "#d8dee9", "#81a1c1", "#b48ead", "#a3be8c", "#ebcb8b", "#d08770", "#88c0d0" },
  },
  {
    id = "paper_sand",
    name = "Paper Sand",
    desc = "Warm sand paper with earthy ink, gentle daylight (#faf7f1)",
    is_light = true,
    accent = "#3a6ea8",
    palette = { "#faf7f1", "#2a2621", "#3a6ea8", "#7a5aa8", "#4a7a4a", "#8a6a1a", "#a8622a", "#2f7f7a" },
  },
  {
    id = "peach_cream",
    name = "Peach Cream",
    desc = "Warm peach-cream light, soft and friendly (#fcf8f5)",
    is_light = true,
    accent = "#4a70a8",
    palette = { "#fcf8f5", "#2b2421", "#4a70a8", "#7a5ea8", "#4a8058", "#94721c", "#c06a3a", "#2f8480" },
  },
  {
    id = "plum_noir",
    name = "Plum Noir",
    desc = "Deep plum with mauve and cream, rich but easy (#151018)",
    is_light = false,
    accent = "#96a8de",
    palette = { "#151018", "#e8deea", "#96a8de", "#c89ad2", "#9eca9a", "#e8d68a", "#e2b07a", "#8ac8cc" },
  },
  {
    id = "rose_dawn",
    name = "Rose Dawn",
    desc = "Sunlit soft linen with dusty rose, pine teal and muted plum (#faf4ed)",
    is_light = true,
    accent = "#286983",
    palette = { "#faf4ed", "#575279", "#286983", "#907aa9", "#56949f", "#c48735", "#d7827e", "#468e96" },
  },
  {
    id = "rose_pine",
    name = "Rose Pine",
    desc = "Soft twilight plum with dusty rose, iris and foam (#191724)",
    is_light = false,
    accent = "#9ccfd8",
    palette = { "#191724", "#e0def4", "#9ccfd8", "#c4a7e7", "#95b1ac", "#f6c177", "#ea9a97", "#8fc7d4" },
  },
  {
    id = "rosewood",
    name = "Rosewood",
    desc = "Dark rosewood with dusty pink and sage, gentle on eyes (#161213)",
    is_light = false,
    accent = "#9aaece",
    palette = { "#161213", "#eadedf", "#9aaece", "#c6a2cc", "#a4c89a", "#e4ce8a", "#deb07a", "#8ec4bc" },
  },
  {
    id = "sepia_dawn",
    name = "Sepia Dawn",
    desc = "Sepia-tinted light theme, warm and book-like (#fbf6ef)",
    is_light = true,
    accent = "#4a6ea0",
    palette = { "#fbf6ef", "#2d271f", "#4a6ea0", "#7a5a98", "#5a7a44", "#8a6e1e", "#8a5a2e", "#3a7f78" },
  },
  {
    id = "slate_amber",
    name = "Slate Amber",
    desc = "Slate blue-gray with amber focus color (#14171a)",
    is_light = false,
    accent = "#8eaee2",
    palette = { "#14171a", "#dee3e8", "#8eaee2", "#b8a2da", "#9cc89a", "#e4d486", "#e0b06a", "#88c8c0" },
  },
  {
    id = "tidal_pool",
    name = "Tidal Pool",
    desc = "Deep teal sea with coral and sand, calm and balanced (#0f1616)",
    is_light = false,
    accent = "#7fb0d8",
    palette = { "#0f1616", "#d8e6e3", "#7fb0d8", "#b7a0d4", "#8fce98", "#e4d08a", "#e0b07a", "#6fc2b8" },
  },
  {
    id = "tokyo_storm",
    name = "Indigo Storm",
    desc = "Muted indigo night with calm periwinkle and soft aqua (#24283b)",
    is_light = false,
    accent = "#7aa2f7",
    palette = { "#24283b", "#c0caf5", "#7aa2f7", "#bb9af7", "#9ece6a", "#e0af68", "#ff9e64", "#7dcfff" },
  },
  {
    id = "velvet_night",
    name = "Velvet Night",
    desc = "Deep indigo-black with violet and warm rose, easy on eyes (#13101a)",
    is_light = false,
    accent = "#8aa4e8",
    palette = { "#13101a", "#e4dfec", "#8aa4e8", "#b89ae8", "#8fd4a0", "#e4c878", "#e0a878", "#7fc8d8" },
  },
  {
    id = "wave",
    name = "Ink Wave",
    desc = "Calm ink navy with muted seafoam, sand and rose (#1f1f28)",
    is_light = false,
    accent = "#7e9cd8",
    palette = { "#1f1f28", "#dcd7ba", "#7e9cd8", "#957fb8", "#98bb6c", "#e6c384", "#ffa066", "#7aa89f" },
  },
}

function ThemeEngine.is_light_theme(theme_id)
  for _, t in ipairs(ThemeEngine.themes) do
    if t.id == theme_id then
      return t.is_light == true
    end
  end
  return theme_id == "daylight"
end

ThemeEngine.palette_cache = ThemeEngine.palette_cache or {}

-- TODO/FIXME marker state lives at module scope so clear_todos() can delete
-- matches created by previous apply_theme() calls (a function-local table
-- leaked 12 matchadds per window on every switch).
local _todo_pats = core_utils.TODO_PATTERNS
local _todo_win_ids = {}
function ThemeEngine.clear_todos()
  for win, ids in pairs(_todo_win_ids) do
    if vim.api.nvim_win_is_valid(win) then
      vim.api.nvim_win_call(win, function()
        for _, id in ipairs(ids) do
          pcall(vim.matchdelete, id)
        end
      end)
    end
  end
  _todo_win_ids = {}
end
function ThemeEngine.apply_todos()
  ThemeEngine.clear_todos()
  for _, win in ipairs(vim.api.nvim_list_wins()) do
    if vim.api.nvim_win_is_valid(win) then
      local buf = vim.api.nvim_win_get_buf(win)
      if vim.api.nvim_buf_is_valid(buf) and vim.bo[buf].buftype == "" then
        local ids = {}
        vim.api.nvim_win_call(win, function()
          for _, tp in ipairs(_todo_pats) do
            local mid = vim.fn.matchadd(tp.hl, tp.pat)
            table.insert(ids, mid)
          end
        end)
        _todo_win_ids[win] = ids
      end
    end
  end
end

function ThemeEngine.get_palette_colors(t)
  if not t then
    return {}
  end
  local cached = ThemeEngine.palette_cache[t.id]
  if type(cached) == "table" and #cached > 0 then
    return cached
  end
  if type(t.palette) == "table" and #t.palette > 0 then
    return t.palette
  end
  return { t.accent or "#abb2bf" }
end

function ThemeEngine.get_active_palette()
  local function hx(group, key, fallback)
    local ok, h = pcall(vim.api.nvim_get_hl, 0, { name = group, link = false })
    if ok and h and h[key] then
      return string.format("#%06x", h[key])
    end
    return fallback
  end
  local is_light = (vim.o.background == "light")
  local bg = hx("Normal", "bg", is_light and "#f6f1e7" or "#1e1e2e")
  local fg = hx("Normal", "fg", is_light and "#2a2118" or "#cdd6f4")
  local bg1 = hx("NormalFloat", "bg", bg)
  local bg2 = hx("CursorLine", "bg", bg1)
  local comment = hx("Comment", "fg", is_light and "#6a6258" or "#6c7086")
  local red = hx("DiagnosticError", "fg", is_light and "#b43a4a" or "#f38ba8")
  local green = hx("String", "fg", is_light and "#3f7a4a" or "#a6e3a1")
  local yellow = hx("DiagnosticWarn", "fg", is_light and "#8a6a1f" or "#f9e2af")
  local blue = hx("Function", "fg", is_light and "#2468c8" or "#89b4fa")
  local magenta = hx("Keyword", "fg", is_light and "#7c47c2" or "#f5c2e7")
  local cyan = hx("Type", "fg", is_light and "#0f7b7a" or "#94e2d5")
  return {
    bg0 = bg,
    bg = bg,
    bg1 = bg1,
    bg2 = bg2,
    fg0 = fg,
    fg = fg,
    grey0 = comment,
    red = red,
    green = green,
    yellow = yellow,
    blue = blue,
    magenta = magenta,
    cyan = cyan,
  }
end

function ThemeEngine.get_live_palette(t)
  if not t then
    return {}
  end
  local g = vim.g.minimal_theme_palette
  if vim.g.colors_name == t.id and type(g) == "table" and #g > 0 then
    local out = {}
    for _, v in ipairs(g) do
      if type(v) == "string" and v:match("^#%x%x%x%x%x%x$") then
        table.insert(out, v)
      end
    end
    if #out > 0 then
      return out
    end
  end
  return ThemeEngine.get_palette_colors(t)
end

function ThemeEngine.capture_palette(theme_id)
  local prev = vim.g.colors_name
  pcall(ThemeEngine.apply_theme, theme_id)
  local cols = nil
  local g = vim.g.minimal_theme_palette
  if type(g) == "table" then
    cols = {}
    for _, v in ipairs(g) do
      if type(v) == "string" and v:match("^#%x%x%x%x%x%x$") then
        table.insert(cols, v)
      end
    end
  end
  if not cols or #cols == 0 then
    local function color_of(group, key)
      local h = vim.api.nvim_get_hl(0, { name = group, link = false })
      if h and h[key] then
        return string.format("#%06x", h[key])
      end
      return nil
    end
    cols = {}
    local bg = color_of("Normal", "bg")
    if bg then
      table.insert(cols, bg)
    end
    local fg = color_of("Normal", "fg")
    if fg then
      table.insert(cols, fg)
    end
    for _, grp in ipairs({ "Function", "Keyword", "String", "Type", "Constant", "Comment" }) do
      local c = color_of(grp, "fg")
      if c then
        table.insert(cols, c)
      end
    end
  end
  -- dedupe
  local seen = {}
  local uniq = {}
  for _, c in ipairs(cols or {}) do
    if not seen[c] then
      seen[c] = true
      table.insert(uniq, c)
    end
  end
  if #uniq == 0 then
    uniq = { "#abb2bf" }
  end
  ThemeEngine.palette_cache[theme_id] = uniq
  if prev and prev ~= theme_id then
    pcall(ThemeEngine.apply_theme, prev)
  end
  return uniq
end

local theme_state_file = vim.fn.stdpath("state") .. "/active_theme.txt"

function ThemeEngine.get_active_theme()
  if vim.fn.filereadable(theme_state_file) == 1 then
    local lines = vim.fn.readfile(theme_state_file)
    if lines and lines[1] and lines[1]:match("%S") then
      local saved = vim.trim(lines[1])
      for _, t in ipairs(ThemeEngine.themes) do
        if t.id == saved then
          return saved
        end
      end
    end
  end
  return "cyberaurora"
end

function ThemeEngine.save_active_theme(theme_id)
  pcall(vim.fn.mkdir, vim.fn.fnamemodify(theme_state_file, ":p:h"), "p")
  vim.fn.writefile({ theme_id }, theme_state_file)
end

local function apply_theme_picker_highlights()
  local is_light = (vim.o.background == "light")

  -- Light-theme readability pass: keep text readable but use each theme's
  -- own accent colours so light themes do not all look the same.
  if is_light then
    local function hx(group, key, fallback)
      local ok, h = pcall(vim.api.nvim_get_hl, 0, { name = group, link = false })
      if ok and h and h[key] then
        return string.format("#%06x", h[key])
      end
      return fallback
    end
    local norm = vim.api.nvim_get_hl(0, { name = "Normal", link = false })
    local norm_fg = (norm and norm.fg) and string.format("#%06x", norm.fg) or "#1e2430"
    local norm_bg = (norm and norm.bg) and string.format("#%06x", norm.bg) or "#fafbfd"
    -- Floating windows / menus share the editor background (no separate fill).
    local float_bg = norm_bg
    local chrome_hl = vim.api.nvim_get_hl(0, { name = "TabLine", link = false })
    local chrome_bg = (chrome_hl and chrome_hl.bg) and string.format("#%06x", chrome_hl.bg) or norm_bg
    local vis_hl_light = vim.api.nvim_get_hl(0, { name = "Visual", link = false })
    local sel_band = (vis_hl_light and vis_hl_light.bg) and string.format("#%06x", vis_hl_light.bg) or "#d6e6ff"
    local muted = hx("Comment", "fg", "#4f5968")
    local dim = hx("LineNr", "fg", "#5f6b7a")
    local accent = hx("Function", "fg", hx("Title", "fg", "#1e5bb8"))
    local accent2 = hx("Keyword", "fg", hx("Statement", "fg", "#7c47c2"))
    local green = hx("String", "fg", "#2f7d4f")
    local cyan = hx("Type", "fg", "#0f7b8a")
    -- Core text
    vim.api.nvim_set_hl(0, "Normal", { fg = norm_fg, bg = norm_bg })
    vim.api.nvim_set_hl(0, "NormalNC", { fg = norm_fg, bg = norm_bg })
    vim.api.nvim_set_hl(0, "NormalFloat", { fg = norm_fg, bg = norm_bg })
    vim.api.nvim_set_hl(0, "FloatBorder", { fg = dim, bg = norm_bg })
    vim.api.nvim_set_hl(0, "FloatTitle", { fg = muted, bg = norm_bg })
    vim.api.nvim_set_hl(0, "FloatFooter", { fg = muted, bg = norm_bg })
    vim.api.nvim_set_hl(0, "MsgArea", { fg = norm_fg })
    vim.api.nvim_set_hl(0, "ModeMsg", { fg = norm_fg, bold = true })
    vim.api.nvim_set_hl(0, "MoreMsg", { fg = green, bold = true })
    vim.api.nvim_set_hl(0, "Question", { fg = green, bold = true })
    vim.api.nvim_set_hl(0, "Title", { fg = accent, bold = true })
    -- Secondary / UI chrome text
    vim.api.nvim_set_hl(0, "Comment", { fg = muted, italic = false })
    vim.api.nvim_set_hl(0, "LineNr", { fg = dim, bg = norm_bg })
    vim.api.nvim_set_hl(0, "CursorLineNr", { fg = accent, bg = norm_bg, bold = true })
    vim.api.nvim_set_hl(0, "NonText", { fg = dim })
    vim.api.nvim_set_hl(0, "SpecialKey", { fg = dim })
    vim.api.nvim_set_hl(0, "Whitespace", { fg = dim })
    vim.api.nvim_set_hl(0, "EndOfBuffer", { fg = dim })
    vim.api.nvim_set_hl(0, "Folded", { fg = muted, bg = chrome_bg })
    vim.api.nvim_set_hl(0, "StatusLine", { fg = norm_fg, bg = "NONE", reverse = false })
    vim.api.nvim_set_hl(0, "StatusLineNC", { fg = muted, bg = "NONE", reverse = false })
    vim.api.nvim_set_hl(0, "StatusLineSep", { fg = muted, bg = "NONE" })
    vim.api.nvim_set_hl(0, "StatusLineAccent", { fg = accent, bg = "NONE", bold = true })
    vim.api.nvim_set_hl(0, "StatusLineModeInsert", { fg = cyan, bg = "NONE", bold = true })
    vim.api.nvim_set_hl(0, "StatusLineModeNormal", { fg = accent, bg = "NONE", bold = true })
    vim.api.nvim_set_hl(0, "StatusLineFileName", { fg = norm_fg, bg = "NONE", bold = true })
    vim.api.nvim_set_hl(0, "StatusLineLang", { fg = accent2, bg = "NONE", bold = true })
    vim.api.nvim_set_hl(0, "StatusLineMuted", { fg = dim, bg = "NONE" })
    vim.api.nvim_set_hl(0, "StatusLineGit", { fg = "#d29b2a", bg = "NONE", bold = true })
    vim.api.nvim_set_hl(0, "StatusLineModified", { fg = "#c46a2a", bg = "NONE", bold = true })
    vim.api.nvim_set_hl(0, "TabLine", { fg = muted, bg = chrome_bg })
    vim.api.nvim_set_hl(0, "TabLineSel", { fg = norm_fg, bg = norm_bg, bold = true })
    vim.api.nvim_set_hl(0, "TabLineFill", { bg = chrome_bg })
    vim.api.nvim_set_hl(0, "WinBar", { fg = norm_fg, bg = norm_bg, bold = true })
    vim.api.nvim_set_hl(0, "WinBarNC", { fg = muted, bg = norm_bg })
    vim.api.nvim_set_hl(0, "Pmenu", { fg = norm_fg, bg = norm_bg })
    vim.api.nvim_set_hl(0, "PmenuSel", { fg = norm_fg, bg = sel_band, bold = true, blend = 0 })
    vim.api.nvim_set_hl(0, "PmenuKind", { fg = accent, bg = norm_bg })
    vim.api.nvim_set_hl(0, "PmenuKindSel", { fg = accent, bg = sel_band, bold = true, blend = 0 })
    vim.api.nvim_set_hl(0, "PmenuExtra", { fg = muted, bg = norm_bg })
    vim.api.nvim_set_hl(0, "PmenuExtraSel", { fg = muted, bg = sel_band, blend = 0 })
    -- Sidebar / explorer text
    vim.api.nvim_set_hl(0, "NvimTreeNormal", { fg = norm_fg, bg = "NONE" })
    vim.api.nvim_set_hl(0, "NvimTreeNormalNC", { fg = norm_fg, bg = "NONE" })
    vim.api.nvim_set_hl(0, "NvimTreeRootFolder", { fg = accent, bold = true })
    vim.api.nvim_set_hl(0, "NvimTreeFolderName", { fg = accent })
    vim.api.nvim_set_hl(0, "NvimTreeOpenedFolderName", { fg = accent, bold = true })
    vim.api.nvim_set_hl(0, "NvimTreeEmptyFolderName", { fg = muted })
    vim.api.nvim_set_hl(0, "NvimTreeSymlink", { fg = cyan })
    vim.api.nvim_set_hl(0, "NvimTreeIndentMarker", { fg = dim })
    vim.api.nvim_set_hl(0, "NvimTreeGitIgnored", { fg = dim })
    vim.api.nvim_set_hl(0, "NvimTreeFileName", { fg = norm_fg })
    vim.api.nvim_set_hl(0, "NvimTreeOpenedFile", { fg = norm_fg, bold = true })
    -- Diagnostics virtual text & virtual lines (keep readable on light bg)
    vim.api.nvim_set_hl(
      0,
      "DiagnosticVirtualTextError",
      { fg = hx("DiagnosticError", "fg", "#b42334"), bg = "NONE" }
    )
    vim.api.nvim_set_hl(0, "DiagnosticVirtualTextWarn", { fg = "#8a5a00", bg = "NONE" })
    vim.api.nvim_set_hl(0, "DiagnosticVirtualTextInfo", { fg = accent, bg = "NONE" })
    vim.api.nvim_set_hl(0, "DiagnosticVirtualTextHint", { fg = "#0f7b7a", bg = "NONE" })
    vim.api.nvim_set_hl(0, "DiagnosticVirtualLinesError", { fg = "#b42334", bg = "NONE" })
    vim.api.nvim_set_hl(0, "DiagnosticVirtualLinesWarn", { fg = "#8a5a00", bg = "NONE" })
    vim.api.nvim_set_hl(0, "DiagnosticVirtualLinesInfo", { fg = accent, bg = "NONE" })
    vim.api.nvim_set_hl(0, "DiagnosticVirtualLinesHint", { fg = "#0f7b7a", bg = "NONE" })
  end
  -- Statusline highlights (apply to both light and dark themes)
  local sl_norm = vim.api.nvim_get_hl(0, { name = "Normal", link = false })
  local sl_float = vim.api.nvim_get_hl(0, { name = "NormalFloat", link = false })
  local sl_fg = (sl_norm and sl_norm.fg) and string.format("#%06x", sl_norm.fg) or "#abb2bf"
  local sl_bg = (sl_float and sl_float.bg) and string.format("#%06x", sl_float.bg) or "#1e222a"
  local sl_muted = "#7a8696"
  vim.api.nvim_set_hl(0, "StatusLineSep", { fg = sl_muted, bg = "NONE" })
  vim.api.nvim_set_hl(0, "StatusLineAccent", { fg = "#61afef", bg = "NONE", bold = true })
  -- Logo colours: cyan (#00d9ff) for Insert, blue (#2468c8 -> #61afef) for Normal.
  vim.api.nvim_set_hl(0, "StatusLineModeInsert", { fg = "#00d9ff", bg = "NONE", bold = true })
  vim.api.nvim_set_hl(0, "StatusLineModeNormal", { fg = "#61afef", bg = "NONE", bold = true })
  vim.api.nvim_set_hl(0, "StatusLineFileName", { fg = "#e2ebf5", bg = "NONE", bold = true })
  vim.api.nvim_set_hl(0, "StatusLineLang", { fg = "#c792ea", bg = "NONE", bold = true })
  vim.api.nvim_set_hl(0, "StatusLineMuted", { fg = sl_muted, bg = "NONE" })
  vim.api.nvim_set_hl(0, "StatusLineGit", { fg = "#e5c07b", bg = "NONE", bold = true })
  vim.api.nvim_set_hl(0, "StatusLineModified", { fg = "#fab387", bg = "NONE", bold = true })
  -- Theme picker color palette swatches (filled color blocks, all main colors per theme)
  local float_bg = sl_bg
  for i, t in ipairs(ThemeEngine.themes) do
    local cols = ThemeEngine.get_live_palette(t)
    if #cols == 0 then
      cols = { t.accent or "#abb2bf" }
    end
    for j = 1, 5 do
      local col = cols[j]
      if col then
        vim.api.nvim_set_hl(0, "ThemePalSwatch" .. i .. "_" .. j, { fg = col, bg = col })
      else
        vim.api.nvim_set_hl(0, "ThemePalSwatch" .. i .. "_" .. j, { fg = float_bg, bg = float_bg })
      end
    end
  end
  local fn_hl = vim.api.nvim_get_hl(0, { name = "Function", link = false })
  local norm_hl = vim.api.nvim_get_hl(0, { name = "Normal", link = false })
  local comm_hl = vim.api.nvim_get_hl(0, { name = "Comment", link = false })
  local arrow_fg = (fn_hl and fn_hl.fg) and string.format("#%06x", fn_hl.fg) or (is_light and "#1e5bb8" or "#61afef")
  local norm_fg = (norm_hl and norm_hl.fg) and string.format("#%06x", norm_hl.fg)
    or (is_light and "#1e2430" or "#abb2bf")
  local desc_fg = (comm_hl and comm_hl.fg) and string.format("#%06x", comm_hl.fg)
    or (is_light and "#5f6672" or "#5c6370")

  vim.api.nvim_set_hl(0, "ThemeItemArrow", { fg = arrow_fg, bold = true })
  vim.api.nvim_set_hl(0, "ThemeItemActive", { fg = "#ffffff", bold = true })
  vim.api.nvim_set_hl(0, "ThemeItemName", { fg = norm_fg })
  vim.api.nvim_set_hl(0, "ThemeItemDesc", { fg = desc_fg, italic = false })
  local vis_hl = vim.api.nvim_get_hl(0, { name = "Visual", link = false })
  local vis_bg = (vis_hl and vis_hl.bg) and string.format("#%06x", vis_hl.bg) or (is_light and "#c8d4e4" or "#3e4451")
  local sel_bg = is_light and "#7aaee8" or "#3e4451"
  vim.api.nvim_set_hl(0, "ThemeItemSel", { bg = sel_bg, blend = 0 })

  -- Normalize every floating surface (windows, pickers, panels, menus) so it
  -- never paints a separate themed background around the border/content:
  -- float border, title and popup backgrounds all follow the editor `Normal`
  -- background. Filled content highlights keep blend=0 so they stay visible
  -- even when the float background is transparent (translucent Neovide).
  do
    local fnorm = vim.api.nvim_get_hl(0, { name = "Normal", link = false }) or {}
    local bg = fnorm.bg
    local fvis = vim.api.nvim_get_hl(0, { name = "Visual", link = false }) or {}
    local band = fvis.bg
    local function with_bg(group)
      local cur = vim.api.nvim_get_hl(0, { name = group, link = false }) or {}
      cur.link = nil
      cur.bg = bg
      pcall(vim.api.nvim_set_hl, 0, group, cur)
    end
    for _, g in ipairs({ "NormalFloat", "FloatBorder", "FloatTitle", "FloatFooter", "Pmenu", "PmenuKind", "PmenuExtra" }) do
      with_bg(g)
    end
    for _, g in ipairs({ "PmenuSel", "PmenuKindSel", "PmenuExtraSel" }) do
      local cur = vim.api.nvim_get_hl(0, { name = g, link = false }) or {}
      cur.link = nil
      if band ~= nil and (cur.bg == nil or cur.bg == bg) then
        cur.bg = band
      end
      cur.blend = 0
      pcall(vim.api.nvim_set_hl, 0, g, cur)
    end
    for _, g in ipairs({ "FolderPickerSelected", "ThemeItemSel", "FontTargetActive", "FontTargetInactive" }) do
      local cur = vim.api.nvim_get_hl(0, { name = g, link = false }) or {}
      cur.link = nil
      if cur.bg ~= nil then
        cur.blend = 0
        pcall(vim.api.nvim_set_hl, 0, g, cur)
      end
    end
  end
end

function ThemeEngine.apply_theme(theme_id, opts)
  opts = opts or {}
  if
    not opts.force
    and ThemeEngine._last_applied == theme_id
    and ThemeEngine._last_applied_bg == vim.o.background
    and vim.g.colors_name == theme_id
  then
    return
  end
  _minimal_theme_applying = true
  _minimal_theme_apply_started_at = (vim.uv or vim.loop).now()
  local want_bg = ThemeEngine.is_light_theme(theme_id) and "light" or "dark"
  if vim.o.background ~= want_bg then
    vim.o.background = want_bg
  end
  if vim.g.colors_name ~= theme_id then
    local ok = pcall(vim.cmd, "colorscheme " .. theme_id)
    if not ok then
      -- Fallback so we never leave a mismatched (dark-on-light) palette.
      local fallback = (want_bg == "light") and "morning" or "habamax"
      pcall(vim.cmd, "colorscheme " .. fallback)
    end
    ThemeEngine._highlighted_comment_backup = nil
    ThemeEngine._highlighted_comment_backup_key = nil
  end

  -- Capture real palette from the active colorscheme for the theme picker.
  local gpal = vim.g.minimal_theme_palette
  if type(gpal) == "table" and #gpal > 0 then
    local cols = {}
    local seen = {}
    for _, v in ipairs(gpal) do
      if type(v) == "string" and v:match("^#%x%x%x%x%x%x$") and not seen[v] then
        seen[v] = true
        table.insert(cols, v)
      end
    end
    if #cols > 0 then
      ThemeEngine.palette_cache[theme_id] = cols
    end
  end

  local is_light = (vim.o.background == "light")

  -- Subtle slim separation border line matching theme
  local border_hl = vim.api.nvim_get_hl(0, { name = "FloatBorder", link = false })
  local subtle_grey = (border_hl and border_hl.fg) and string.format("#%06x", border_hl.fg)
    or (is_light and "#b8b1a2" or "#2c313c")
  vim.api.nvim_set_hl(0, "WinSeparator", { fg = subtle_grey, bg = "NONE", bold = false })
  vim.api.nvim_set_hl(0, "VertSplit", { fg = subtle_grey, bg = "NONE", bold = false })
  vim.api.nvim_set_hl(0, "NvimTreeWinSeparator", { fg = subtle_grey, bg = "NONE", bold = false })

  -- Minimal Homescreen Highlights matching theme accents
  local fn_hl = vim.api.nvim_get_hl(0, { name = "Function", link = false })
  local fn_fg = (fn_hl and fn_hl.fg) and string.format("#%06x", fn_hl.fg) or (is_light and "#1e5bb8" or "#61afef")
  local kw_hl = vim.api.nvim_get_hl(0, { name = "Keyword", link = false })
  local kw_fg = (kw_hl and kw_hl.fg) and string.format("#%06x", kw_hl.fg) or (is_light and "#6a3aa8" or "#e5c07b")
  local norm_hl = vim.api.nvim_get_hl(0, { name = "Normal", link = false })
  local norm_fg = (norm_hl and norm_hl.fg) and string.format("#%06x", norm_hl.fg)
    or (is_light and "#1e2430" or "#abb2bf")
  local norm_bg = (norm_hl and norm_hl.bg) and string.format("#%06x", norm_hl.bg)
    or (is_light and "#eef1f6" or "#1e222a")
  local comm_hl = vim.api.nvim_get_hl(0, { name = "Comment", link = false })
  local comm_fg = (comm_hl and comm_hl.fg) and string.format("#%06x", comm_hl.fg)
    or (is_light and "#7b8294" or "#7f848e")
  local float_hl = vim.api.nvim_get_hl(0, { name = "NormalFloat", link = false })
  local float_bg = (float_hl and float_hl.bg) and string.format("#%06x", float_hl.bg)
    or (is_light and "#e6eaf2" or "#1e222a")
  local vis_hl = vim.api.nvim_get_hl(0, { name = "Visual", link = false })
  local vis_bg = (vis_hl and vis_hl.bg) and string.format("#%06x", vis_hl.bg) or (is_light and "#c8d4e4" or "#3e4451")

  vim.api.nvim_set_hl(0, "MinimalHomeBanner", { fg = fn_fg, bold = true })
  vim.api.nvim_set_hl(0, "MinimalHomeTagline", { fg = comm_fg, italic = false })
  vim.api.nvim_set_hl(0, "MinimalHomeSubtitle", { fg = comm_fg, italic = false })
  vim.api.nvim_set_hl(0, "MinimalHomeKey", { fg = kw_fg, bold = true })
  vim.api.nvim_set_hl(0, "MinimalHomeDesc", { fg = norm_fg })
  vim.api.nvim_set_hl(0, "MinimalHomeHint", { fg = comm_fg })
  vim.api.nvim_set_hl(0, "MinimalHomeHeader", { fg = fn_fg, bold = true })
  vim.api.nvim_set_hl(0, "MinimalHomeRecent", { fg = fn_fg })
  vim.api.nvim_set_hl(0, "MinimalHomeArrow", { fg = fn_fg, bold = true })

  -- Multi-Cursor & Menu Picker Highlights
  vim.api.nvim_set_hl(0, "MultipleCursorsCursor", { bg = fn_fg, fg = norm_bg, bold = true })
  vim.api.nvim_set_hl(0, "MultipleCursorsLockedCursor", { bg = kw_fg, fg = norm_bg, bold = true })
  vim.api.nvim_set_hl(0, "MultipleCursorsVisual", { bg = vis_bg })
  vim.api.nvim_set_hl(0, "MenuCursorHidden", { blend = 100, nocombine = true, fg = float_bg, bg = float_bg })

  -- Apply theme-picker highlights first so the Unified Minimal UI Foundation pass below stays authoritative
  apply_theme_picker_highlights()

  -- Unified Minimal UI Foundation: derive every color strictly from the active theme's own palette.
  -- Never stamp a hardcoded fallback bg onto FloatBorder/FloatTitle/CursorLine so transparent themes stay transparent.
  local function _hex_to_int(s)
    local h = type(s) == "string" and s:match("^#?(%x%x%x%x%x%x)$")
    return h and tonumber(h, 16) or nil
  end
  local function _blend_hex(c1, c2, t)
    local a, b = _hex_to_int(c1), _hex_to_int(c2)
    if not a or not b then return nil end
    local r1, g1, b1 = math.floor(a / 65536) % 256, math.floor(a / 256) % 256, a % 256
    local r2, g2, b2 = math.floor(b / 65536) % 256, math.floor(b / 256) % 256, b % 256
    local r = math.floor(r1 + (r2 - r1) * t + 0.5)
    local g = math.floor(g1 + (g2 - g1) * t + 0.5)
    local bl = math.floor(b1 + (b2 - b1) * t + 0.5)
    return string.format("#%02x%02x%02x", r, g, bl)
  end

  local pal1 = (type(gpal) == "table" and type(gpal[1]) == "string" and gpal[1]:match("^#%x%x%x%x%x%x$")) and gpal[1] or nil
  local theme_norm_bg = (norm_hl and norm_hl.bg) and string.format("#%06x", norm_hl.bg) or pal1
  local theme_float_bg = (float_hl and float_hl.bg) and string.format("#%06x", float_hl.bg) or "NONE"
  local blend_base_float = (float_hl and float_hl.bg) and string.format("#%06x", float_hl.bg) or theme_norm_bg

  if theme_norm_bg then
    local hairline = _blend_hex(theme_norm_bg, comm_fg, is_light and 0.28 or 0.34)
    local float_border = _blend_hex(blend_base_float, comm_fg, is_light and 0.30 or 0.36)
    local line_nr_fg = _blend_hex(theme_norm_bg, comm_fg, is_light and 0.44 or 0.50)
    local indent_fg = _blend_hex(theme_norm_bg, comm_fg, is_light and 0.16 or 0.20)
    local scope_fg = _blend_hex(theme_norm_bg, fn_fg, is_light and 0.26 or 0.32)

    if hairline then
      vim.api.nvim_set_hl(0, "WinSeparator", { fg = hairline, bg = "NONE", bold = false })
      vim.api.nvim_set_hl(0, "VertSplit", { fg = hairline, bg = "NONE", bold = false })
      vim.api.nvim_set_hl(0, "NvimTreeWinSeparator", { fg = hairline, bg = "NONE", bold = false })
      vim.api.nvim_set_hl(0, "MinimalMenuRule", { fg = hairline, bg = theme_float_bg })
    end
    -- Match the active theme's Normal / NormalFloat background verbatim (NONE when transparent,
    -- exact theme bg when opaque) — never override Pmenu or PmenuSel.
    vim.api.nvim_set_hl(0, "MinimalFloatSurface", { link = "NormalFloat" })
    local f_rule = _blend_hex(blend_base_float, comm_fg, is_light and 0.28 or 0.34)
    if f_rule then
      vim.api.nvim_set_hl(0, "MinimalMenuRule", { fg = f_rule, bg = theme_float_bg })
    end
    vim.api.nvim_set_hl(0, "MinimalMenuSection", { fg = comm_fg, bg = theme_float_bg })
    local menu_sel_bg = _blend_hex(blend_base_float, fn_fg, is_light and 0.11 or 0.16)
    if menu_sel_bg then
      vim.api.nvim_set_hl(0, "MinimalMenuSelBg", { bg = menu_sel_bg })
      vim.api.nvim_set_hl(0, "MinimalMenuSelBar", { fg = fn_fg, bg = menu_sel_bg, bold = true })
      vim.api.nvim_set_hl(0, "MinimalMenuSelLabel", { fg = is_light and norm_fg or "#ffffff", bg = menu_sel_bg, bold = true })
      vim.api.nvim_set_hl(0, "MinimalMenuSelVal", { fg = fn_fg, bg = menu_sel_bg, bold = true })
    end
    if float_border then
      vim.api.nvim_set_hl(0, "FloatBorder", { fg = float_border, bg = theme_float_bg })
    end
    vim.api.nvim_set_hl(0, "FloatTitle", { fg = comm_fg, bg = theme_float_bg })
    if line_nr_fg then
      vim.api.nvim_set_hl(0, "LineNr", { fg = line_nr_fg, bg = "NONE" })
    end
    vim.api.nvim_set_hl(0, "CursorLineNr", { fg = fn_fg, bg = "NONE", bold = false })
    if indent_fg then
      vim.api.nvim_set_hl(0, "IblIndent", { fg = indent_fg, nocombine = true })
      vim.api.nvim_set_hl(0, "IndentBlanklineChar", { fg = indent_fg, nocombine = true })
    end
    if scope_fg then
      vim.api.nvim_set_hl(0, "IblScope", { fg = scope_fg, nocombine = true })
    end
    -- Gently mute inactive splits so focus snaps naturally to the active editor window
    local nc_fg = _blend_hex(theme_norm_bg, norm_fg, is_light and 0.62 or 0.68)
    if nc_fg then
      vim.api.nvim_set_hl(0, "NormalNC", { fg = nc_fg, bg = (norm_hl and norm_hl.bg) and string.format("#%06x", norm_hl.bg) or "NONE" })
    end
  end

  -- Populate persistent ThemeLiveAccent_* groups so vim.cmd("hi clear") inside previews never wipes the picker ribbon
  for k, th in ipairs(ThemeEngine.themes) do
    local raw_cols = ThemeEngine.get_live_palette(th)
    local accent_cols = {}
    local start_slot = (#raw_cols >= 7) and 3 or 1
    for s = start_slot, math.min(#raw_cols, start_slot + 4) do
      table.insert(accent_cols, raw_cols[s])
    end
    if #accent_cols == 0 then
      accent_cols = { th.accent or fn_fg }
    end
    for j = 1, 5 do
      local col = accent_cols[j] or accent_cols[((j - 1) % #accent_cols) + 1]
      pcall(vim.api.nvim_set_hl, 0, "ThemeLiveAccent_" .. k .. "_" .. j, { fg = col, bg = "NONE" })
    end
  end

  vim.api.nvim_set_hl(0, "FolderCursorHidden", { blend = 100, fg = vis_bg, bg = vis_bg })
  vim.api.nvim_set_hl(0, "FolderPickerSelected", { fg = is_light and norm_fg or "#ffffff", bg = vis_bg, bold = true, blend = 0 })
  if _G.apply_statusline_capsule_highlights then
    pcall(_G.apply_statusline_capsule_highlights)
  end

  if get_chrome().apply_nvimtree_theme_highlights then
    get_chrome().apply_nvimtree_theme_highlights()
  end
  if get_chrome().apply_bufferline_theme_highlights then
    get_chrome().apply_bufferline_theme_highlights()
  end
  if get_chrome().reapply_all_icon_colors then
    get_chrome().reapply_all_icon_colors()
  end
  local minimal_markdown = package.loaded["minimal_markdown"]
  if minimal_markdown and minimal_markdown.apply_markdown_highlights then
    minimal_markdown.apply_markdown_highlights()
  end
  if get_chrome().apply_rainbow_hls then
    get_chrome().apply_rainbow_hls()
  end
  if _G.apply_breadcrumb_highlights then
    pcall(_G.apply_breadcrumb_highlights)
  end
  if _G.apply_statusline_capsule_highlights then
    pcall(_G.apply_statusline_capsule_highlights)
  end
  if _G.apply_homescreen_highlights then
    pcall(_G.apply_homescreen_highlights)
  end
  do
    local ok_u, ui_m = pcall(require, "minimal_ui")
    if ok_u and ui_m and ui_m.apply_float_gradient_hls then
      pcall(ui_m.apply_float_gradient_hls)
    end
  end
  if _G.apply_spell_highlights then
    pcall(_G.apply_spell_highlights)
  end

  -- Re-sync contrast-safe ANSI palette & cursor across light, dark & OLED themes.
  if _G.apply_terminal_ansi_colors then
    pcall(_G.apply_terminal_ansi_colors)
  end

  if not opts.skip_redraw then
    -- Force a full UI repaint so no stale (dark) highlights linger after switching.
    pcall(vim.cmd, "redraw!")
    pcall(vim.cmd, "redrawstatus!")
    pcall(vim.cmd, "redrawtabline")
  end

  -- Re-apply TODO/FIXME/HACK editor highlights (capitalized only) so they survive theme switches
  for _, tp in ipairs(_todo_pats) do
    pcall(vim.api.nvim_set_hl, 0, tp.hl, { fg = tp.fg, bg = tp.bg, bold = true, blend = 0 })
  end
  ThemeEngine.apply_todos()
  -- Sync the host terminal's background color to the theme so any terminal
  -- emulator padding blends in instead of showing a contrasting border.
  if vim.g.neovide ~= true then
    local osc_bg = norm_bg
    if type(osc_bg) == "string" and osc_bg:match("^#%x%x%x%x%x%x$") then
      pcall(vim.api.nvim_chan_send, vim.v.stderr, "\027]11;" .. osc_bg .. "\007")
    end
  end

  -- Disable slanted/italic typography across all highlight groups from every theme & plugin.
  -- On boot (skip_redraw), defer the full highlight-table scan by 1 tick to speed up first paint.
  local function _strip_all_italics()
    local all_hls = vim.api.nvim_get_hl(0, {})
    for hl_name, hl_def in pairs(all_hls) do
      if type(hl_def) == "table" and not hl_def.link and (hl_def.italic == true or (type(hl_def.cterm) == "table" and hl_def.cterm.italic == true)) then
        hl_def.italic = false
        hl_def.default = nil
        if type(hl_def.cterm) == "table" then
          hl_def.cterm.italic = false
        end
        pcall(vim.api.nvim_set_hl, 0, hl_name, hl_def)
      end
    end
  end
  local function _finalize_theme_typography()
    _strip_all_italics()
    if ThemeEngine.apply_highlighted_comments_highlights then
      pcall(ThemeEngine.apply_highlighted_comments_highlights)
    end
  end
  if opts and opts.skip_redraw then
    vim.schedule(_finalize_theme_typography)
  else
    _finalize_theme_typography()
  end

  ThemeEngine._last_applied = theme_id
  ThemeEngine._last_applied_bg = vim.o.background
  _minimal_theme_applied_at = (vim.uv or vim.loop).now()
  _minimal_theme_applying = false
end

-- Highlighted Comments: zero-cost when off; frosted cards, bars, rules & pills when on.
local _highlighted_comment_groups = {
  "Comment",
  "@comment",
  "@lsp.type.comment",
  "SpecialComment",
  "@comment.documentation",
  "@lsp.typemod.comment.documentation",
  "Todo",
  "@comment.todo",
  "@comment.note",
  "@comment.warning",
  "@comment.error",
  "MinimalCommentBand",
  "MinimalCommentBar",
  "MinimalCommentDocBand",
  "MinimalCommentDocBar",
  "MinimalCommentHeaderBand",
  "MinimalCommentHeaderBar",
  "MinimalCommentHeaderRule",
  "MinimalCommentTodoBand",
  "MinimalCommentTodoBar",
  "MinimalCommentTodoPill",
  "MinimalCommentFixBand",
  "MinimalCommentFixBar",
  "MinimalCommentFixPill",
  "MinimalCommentWarnBand",
  "MinimalCommentWarnBar",
  "MinimalCommentWarnPill",
  "MinimalCommentNoteBand",
  "MinimalCommentNoteBar",
  "MinimalCommentNotePill",
  "MinimalCommentPerfBand",
  "MinimalCommentPerfBar",
  "MinimalCommentPerfPill",
}

function ThemeEngine.restore_highlighted_comments_highlights()
  local backup = ThemeEngine._highlighted_comment_backup
  local cur_key = (vim.g.colors_name or "") .. ":" .. vim.o.background
  if backup and ThemeEngine._highlighted_comment_backup_key == cur_key then
    for _, name in ipairs(_highlighted_comment_groups) do
      local def = backup[name]
      if type(def) == "table" and next(def) ~= nil then
        pcall(vim.api.nvim_set_hl, 0, name, def)
      else
        pcall(vim.api.nvim_set_hl, 0, name, {})
      end
    end
  end
  ThemeEngine._highlighted_comment_backup = nil
  ThemeEngine._highlighted_comment_backup_key = nil
  local mc = package.loaded["minimal_comments"]
  if mc and mc.disable then
    pcall(mc.disable)
  end
end

function ThemeEngine.apply_highlighted_comments_highlights()
  local p = _G.minimal_prefs or {}
  if p.highlightedComments ~= true then
    ThemeEngine.restore_highlighted_comments_highlights()
    return
  end

  local cur_key = (vim.g.colors_name or "") .. ":" .. vim.o.background
  if ThemeEngine._highlighted_comment_backup_key ~= cur_key then
    local snap = {}
    for _, name in ipairs(_highlighted_comment_groups) do
      local ok, def = pcall(vim.api.nvim_get_hl, 0, { name = name, link = true })
      snap[name] = (ok and type(def) == "table") and def or {}
    end
    ThemeEngine._highlighted_comment_backup = snap
    ThemeEngine._highlighted_comment_backup_key = cur_key
  end

  local is_light = (vim.o.background == "light")
  local norm = vim.api.nvim_get_hl(0, { name = "Normal", link = false }) or {}
  local fn_hl = vim.api.nvim_get_hl(0, { name = "Function", link = false }) or {}
  local kw_hl = vim.api.nvim_get_hl(0, { name = "Keyword", link = false }) or {}
  local type_hl = vim.api.nvim_get_hl(0, { name = "Type", link = false }) or {}
  local str_hl = vim.api.nvim_get_hl(0, { name = "String", link = false }) or {}
  local hint_hl = vim.api.nvim_get_hl(0, { name = "DiagnosticHint", link = false }) or {}
  local info_hl = vim.api.nvim_get_hl(0, { name = "DiagnosticInfo", link = false }) or {}
  local warn_hl = vim.api.nvim_get_hl(0, { name = "DiagnosticWarn", link = false }) or {}
  local err_hl = vim.api.nvim_get_hl(0, { name = "DiagnosticError", link = false }) or {}
  local const_hl = vim.api.nvim_get_hl(0, { name = "Constant", link = false }) or {}

  local function rgb(hl, fallback_hex)
    if hl and type(hl.fg) == "number" then
      return hl.fg
    end
    return core_utils.hex_to_int(fallback_hex)
  end

  local function to_hex(c)
    return string.format("#%06x", c)
  end

  local function mix_hex(c1, c2, t)
    return to_hex(core_utils.blend_rgb(c1, c2, t))
  end

  local base_bg_int = nil
  if p.oledBlack == true then
    base_bg_int = 0x000000
  elseif p.highContrast == true then
    base_bg_int = is_light and 0xffffff or 0x000000
  elseif norm and type(norm.bg) == "number" then
    base_bg_int = norm.bg
  end
  local tint_base = base_bg_int or (is_light and 0xf4f6fa or 0x10131d)
  local pill_ink = is_light and "#ffffff" or to_hex(core_utils.blend_rgb(tint_base, 0x000000, 0.35))

  local norm_fg_int = rgb(norm, is_light and "#1e2430" or "#d8dee9")
  local accent_main = rgb(hint_hl, is_light and "#0f766e" or "#5eead4")
  local accent_doc = rgb(info_hl, (fn_hl and fn_hl.fg) and to_hex(fn_hl.fg) or (is_light and "#1d4ed8" or "#82aaff"))
  local accent_todo = rgb(warn_hl, (type_hl and type_hl.fg) and to_hex(type_hl.fg) or (is_light and "#b45309" or "#ffcb6b"))
  local accent_warn = rgb(const_hl, is_light and "#c2410c" or "#f78c6c")
  local accent_err = rgb(err_hl, is_light and "#be123c" or "#f07178")
  local accent_note = rgb(kw_hl, is_light and "#6d28d9" or "#c792ea")
  local accent_perf = rgb(str_hl, is_light and "#15803d" or "#c3e88d")

  local contrast_anchor = is_light and 0x0f172a or norm_fg_int
  local comm_fg = mix_hex(accent_main, contrast_anchor, is_light and 0.16 or 0.12)
  local doc_fg = mix_hex(accent_doc, is_light and 0x0f172a or 0xffffff, is_light and 0.10 or 0.18)
  local todo_fg = to_hex(accent_todo)
  local note_fg = mix_hex(accent_note, is_light and 0x0f172a or 0xffffff, is_light and 0.10 or 0.14)
  local warn_fg = to_hex(accent_warn)
  local err_fg = to_hex(accent_err)
  local perf_fg = mix_hex(accent_perf, is_light and 0x0f172a or 0xffffff, is_light and 0.10 or 0.10)

  local comm_band = base_bg_int and mix_hex(base_bg_int, accent_main, is_light and 0.08 or 0.09) or "NONE"
  local doc_band = base_bg_int and mix_hex(base_bg_int, accent_doc, is_light and 0.10 or 0.12) or "NONE"
  local hdr_band = base_bg_int and mix_hex(base_bg_int, accent_note, is_light and 0.11 or 0.14) or "NONE"
  local todo_band = base_bg_int and mix_hex(base_bg_int, accent_todo, is_light and 0.11 or 0.12) or "NONE"
  local fix_band = base_bg_int and mix_hex(base_bg_int, accent_err, is_light and 0.11 or 0.13) or "NONE"
  local warn_band = base_bg_int and mix_hex(base_bg_int, accent_warn, is_light and 0.11 or 0.13) or "NONE"
  local note_band = base_bg_int and mix_hex(base_bg_int, accent_note, is_light and 0.10 or 0.12) or "NONE"
  local perf_band = base_bg_int and mix_hex(base_bg_int, accent_perf, is_light and 0.10 or 0.11) or "NONE"

  local hl = vim.api.nvim_set_hl
  hl(0, "Comment", { fg = comm_fg, bg = comm_band, italic = true, cterm = { italic = true } })
  hl(0, "@comment", { fg = comm_fg, bg = comm_band, italic = true, cterm = { italic = true } })
  hl(0, "@lsp.type.comment", { link = "@comment" })
  hl(0, "SpecialComment", { fg = doc_fg, bg = doc_band, italic = true, bold = true, cterm = { italic = true, bold = true } })
  hl(0, "@comment.documentation", { fg = doc_fg, bg = doc_band, italic = true, bold = true, cterm = { italic = true, bold = true } })
  hl(0, "@lsp.typemod.comment.documentation", { link = "@comment.documentation" })
  hl(0, "Todo", { fg = pill_ink, bg = todo_fg, italic = true, bold = true, cterm = { italic = true, bold = true } })
  hl(0, "@comment.todo", { fg = pill_ink, bg = todo_fg, italic = true, bold = true, cterm = { italic = true, bold = true } })
  hl(0, "@comment.note", { fg = pill_ink, bg = note_fg, italic = true, bold = true, cterm = { italic = true, bold = true } })
  hl(0, "@comment.warning", { fg = pill_ink, bg = warn_fg, italic = true, bold = true, cterm = { italic = true, bold = true } })
  hl(0, "@comment.error", { fg = pill_ink, bg = err_fg, italic = true, bold = true, cterm = { italic = true, bold = true } })

  hl(0, "MinimalCommentBand", { bg = comm_band })
  hl(0, "MinimalCommentBar", { fg = mix_hex(accent_main, is_light and 0x0f172a or 0xffffff, 0.12), bg = comm_band, bold = true })
  hl(0, "MinimalCommentDocBand", { bg = doc_band })
  hl(0, "MinimalCommentDocBar", { fg = doc_fg, bg = doc_band, bold = true })
  hl(0, "MinimalCommentHeaderBand", { bg = hdr_band, bold = true })
  hl(0, "MinimalCommentHeaderBar", { fg = note_fg, bg = hdr_band, bold = true })
  hl(0, "MinimalCommentHeaderRule", { fg = mix_hex(tint_base, accent_note, is_light and 0.42 or 0.48), bg = hdr_band })

  hl(0, "MinimalCommentTodoBand", { bg = todo_band })
  hl(0, "MinimalCommentTodoBar", { fg = todo_fg, bg = todo_band, bold = true })
  hl(0, "MinimalCommentTodoPill", { fg = pill_ink, bg = todo_fg, bold = true, cterm = { bold = true } })

  hl(0, "MinimalCommentFixBand", { bg = fix_band })
  hl(0, "MinimalCommentFixBar", { fg = err_fg, bg = fix_band, bold = true })
  hl(0, "MinimalCommentFixPill", { fg = pill_ink, bg = err_fg, bold = true, cterm = { bold = true } })

  hl(0, "MinimalCommentWarnBand", { bg = warn_band })
  hl(0, "MinimalCommentWarnBar", { fg = warn_fg, bg = warn_band, bold = true })
  hl(0, "MinimalCommentWarnPill", { fg = pill_ink, bg = warn_fg, bold = true, cterm = { bold = true } })

  hl(0, "MinimalCommentNoteBand", { bg = note_band })
  hl(0, "MinimalCommentNoteBar", { fg = note_fg, bg = note_band, bold = true })
  hl(0, "MinimalCommentNotePill", { fg = pill_ink, bg = note_fg, bold = true, cterm = { bold = true } })

  hl(0, "MinimalCommentPerfBand", { bg = perf_band })
  hl(0, "MinimalCommentPerfBar", { fg = perf_fg, bg = perf_band, bold = true })
  hl(0, "MinimalCommentPerfPill", { fg = pill_ink, bg = perf_fg, bold = true, cterm = { bold = true } })

  local ok_mc, mc = pcall(require, "minimal_comments")
  if ok_mc and mc and mc.enable then
    pcall(mc.enable)
  end
end
_G.apply_highlighted_comments_highlights = ThemeEngine.apply_highlighted_comments_highlights

M.open_theme_picker = function()
  if _G.active_menu_close_fn then
    local prev_fn = _G.active_menu_close_fn
    _G.active_menu_close_fn = nil
    pcall(prev_fn)
  end
  local prev_theme = vim.g.colors_name or ThemeEngine.get_active_theme()
  local active_id = prev_theme
  local active_sel = 1
  local filtered = {}

  local buf = vim.api.nvim_create_buf(false, true)
  vim.b[buf].is_picker = true
  vim.bo[buf].buftype = "nofile"
  vim.bo[buf].bufhidden = "wipe"
  vim.bo[buf].undolevels = -1

  -- Build dark-only list for the picker (light theme files stay intact on disk)
  local visible_themes = {}
  for _, t in ipairs(ThemeEngine.themes) do
    if not t.is_light then
      table.insert(visible_themes, t)
    end
  end
  for i, t in ipairs(visible_themes) do
    if t.id == active_id then
      active_sel = i
      break
    end
  end

  local ui = vim.api.nvim_list_uis()[1] or { width = 120, height = 40 }
  local width = math.min(54, ui.width - 8)
  local height = math.min(ui.height - 6, #visible_themes + 5)
  local row = math.max(1, math.floor((ui.height - height) / 3))
  local col = math.max(1, math.floor((ui.width - width) / 2))

  local win = vim.api.nvim_open_win(buf, true, {
    relative = "editor",
    row = row,
    col = col,
    width = width,
    height = height,
    style = "minimal",
    border = "none",
  })
  pcall(vim.api.nvim_set_current_win, win)
  vim.cmd("stopinsert")
  vim.wo[win].cursorline = false
  vim.wo[win].wrap = false
  vim.wo[win].winhighlight = "Normal:MinimalFloatSurface,NormalFloat:MinimalFloatSurface"
  local chrome = get_chrome()
  local style_fn = chrome.style_minimal_float_win or _G.style_minimal_float_win
  if style_fn then
    style_fn(win)
  else
    pcall(function()
      vim.wo[win].winblend = 6
    end)
  end

  local confirmed = false

  local _picker_closed = false
  local function cancel_selection()
    if _picker_closed then
      return
    end
    _picker_closed = true
    if not confirmed then
      ThemeEngine.apply_theme(prev_theme)
    end
    pcall(vim.api.nvim_win_close, win, true)
    local ed = find_editor_win()
    if ed and vim.api.nvim_win_is_valid(ed) then
      vim.api.nvim_set_current_win(ed)
    end
    local _cb = vim.api.nvim_get_current_buf()
    if
      _cb
      and vim.api.nvim_buf_is_valid(_cb)
      and vim.bo[_cb].buftype == ""
      and vim.bo[_cb].modifiable
      and not vim.bo[_cb].readonly
      and vim.bo[_cb].filetype ~= "minimal_home"
      and not vim.b[_cb].is_homescreen
    then
      pcall(vim.cmd, "startinsert")
    end
    _G.active_menu_close_fn = nil
    minimal_ui_state.clear_active_menu(cancel_selection)
  end

  minimal_ui_state.register_active_menu(cancel_selection, win)
  _G.active_menu_close_fn = cancel_selection

  apply_theme_picker_highlights()
  if _G.apply_statusline_capsule_highlights then
    pcall(_G.apply_statusline_capsule_highlights)
  end

  local sb = nil

  local function render(update_preview)
    if not vim.api.nvim_buf_is_valid(buf) then
      return
    end
    local query = sb and sb.get_text() or ""
    filtered = {}
    for _, t in ipairs(visible_themes) do
      if query == "" or t.name:lower():find(query:lower(), 1, true) or t.id:lower():find(query:lower(), 1, true) then
        table.insert(filtered, t)
      end
    end
    if #filtered > 0 then
      if active_sel > #filtered then
        active_sel = #filtered
      end
      if active_sel < 1 then
        active_sel = 1
      end
    end
    -- Apply preview (debounced) so rapid key repeats don't thrash the colorscheme.
    if update_preview ~= false and #filtered > 0 then
      local sel = filtered[active_sel]
      if sel then
        local sid = sel.id
        if _theme_preview_timer then
          pcall(vim.fn.timer_stop, _theme_preview_timer)
        end
        _theme_preview_timer = vim.fn.timer_start(120, function()
          vim.schedule(function()
            ThemeEngine.apply_theme(sid)
            if not _picker_closed and vim.api.nvim_buf_is_valid(buf) then
              render(false)
            end
          end)
        end)
      end
    end

    -- Rebuild floating card surface cleanly when switching themes inside picker
    local search_line = sb and sb.get_display_line("  / ", "Filter themes...") or "  / ▏"
    local count_s = string.format("%d", #filtered)
    local h_gap = math.max(2, width - 2 - vim.fn.strdisplaywidth(search_line) - #count_s)
    local header_line = search_line .. string.rep(" ", h_gap) .. count_s .. "  "
    local rule_line = "  " .. string.rep("─", math.max(10, width - 4))
    local lines = {
      "",
      header_line,
      rule_line,
      "",
    }

    local hl_ops = {
      { group = "FolderPickerSearch", line = 1, s = 0, e = 4 },
      { group = "MinimalMenuSection", line = 1, s = #header_line - #count_s - 2, e = #header_line },
      { group = "MinimalMenuRule", line = 2, s = 0, e = #rule_line },
    }
    if #filtered == 0 then
      table.insert(lines, "    No matching themes")
    else
      local theme_idx = {}
      for k, th in ipairs(ThemeEngine.themes) do
        theme_idx[th.id] = k
      end

      -- Seamless continuous 5-color accent strip (2 cols each, zero gaps, skips bg & grey fg!)
      local swatch_w = 2
      local palette_w = 5 * swatch_w
      local right_pad = 2
      local left_width = width - palette_w - right_pad - 2
      if left_width < 18 then
        left_width = 18
      end
      local ns_pal = vim.api.nvim_create_namespace("theme_picker_hl")
      for i, t in ipairs(filtered) do
        local is_sel = (i == active_sel)
        local is_saved = (t.id == prev_theme)
        local prefix = "    "
        local name = t.name
        local saved_dot = is_saved and " •" or ""
        local max_name = left_width - vim.fn.strdisplaywidth(prefix) - vim.fn.strdisplaywidth(saved_dot) - 1
        if vim.fn.strdisplaywidth(name) > max_name then
          name = vim.fn.strcharpart(name, 0, math.max(4, max_name - 1)) .. "…"
        end
        local left = prefix .. name .. saved_dot
        local pad = math.max(1, left_width - vim.fn.strdisplaywidth(left))
        left = left .. string.rep(" ", pad)
        local left_end = #left

        if is_sel then
          local raw_cols = ThemeEngine.get_live_palette(t)
          -- Prefer vibrant accent slots 3..7 (skip background [1] and dull foreground [2])
          local accent_cols = {}
          local start_slot = (#raw_cols >= 7) and 3 or 1
          for s = start_slot, math.min(#raw_cols, start_slot + 4) do
            table.insert(accent_cols, raw_cols[s])
          end
          if #accent_cols == 0 then
            accent_cols = { t.accent or "#61afef" }
          end
          local right = ""
          local right_start = #left
          local cx = 0
          local swatch_ops = {}
          for j = 1, 5 do
            local col = accent_cols[j] or accent_cols[((j - 1) % #accent_cols) + 1]
            local block = string.rep("█", swatch_w)
            local sg = "ThemeLiveAccent_" .. theme_idx[t.id] .. "_" .. j
            pcall(vim.api.nvim_set_hl, 0, sg, { fg = col, bg = "NONE" })
            table.insert(swatch_ops, { group = sg, s = right_start + cx, e = right_start + cx + #block })
            right = right .. block
            cx = cx + #block
          end
          local row_str = left .. right .. string.rep(" ", right_pad)
          table.insert(lines, row_str)
          local l_idx = #lines - 1
          table.insert(hl_ops, { group = "MinimalMenuSelBg", line = l_idx, s = 1, e = #row_str - 1 })
          table.insert(hl_ops, { group = "MinimalMenuSelBar", line = l_idx, s = 1, e = #prefix })
          table.insert(hl_ops, { group = "MinimalMenuSelLabel", line = l_idx, s = #prefix, e = left_end })
          for _, so in ipairs(swatch_ops) do
            table.insert(hl_ops, { group = so.group, line = l_idx, s = so.s, e = so.e })
          end
        else
          local row_str = left .. string.rep(" ", palette_w + right_pad)
          table.insert(lines, row_str)
          local l_idx = #lines - 1
          table.insert(hl_ops, { group = "ThemeItemName", line = l_idx, s = #prefix, e = left_end })
        end
      end
      table.insert(lines, "")
      local _ = ns_pal
    end
    vim.bo[buf].modifiable = true
    vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
    vim.bo[buf].modifiable = false

    local ns_id = vim.api.nvim_create_namespace("theme_picker_hl")
    vim.api.nvim_buf_clear_namespace(buf, ns_id, 0, -1)
    for _, op in ipairs(hl_ops) do
      pcall(vim.api.nvim_buf_add_highlight, buf, ns_id, op.group, op.line, op.s, op.e)
    end

    if #filtered > 0 and vim.api.nvim_win_is_valid(win) then
      pcall(vim.api.nvim_win_set_cursor, win, { 4 + active_sel, 1 })
    end
  end

  local pickers = require("minimal_pickers")
  sb = pickers.make_searchbar("", function()
    active_sel = 1
    render(true)
  end)

  pickers.bind_searchbar_keys(buf, sb)

  render(false)
  if vim.api.nvim__redraw then
    pcall(vim.api.nvim__redraw, { win = win, flush = true })
  end
  pcall(vim.cmd, "redraw!")
  pcall(vim.cmd, "redrawstatus!")
  pcall(vim.cmd, "redrawtabline")

  local function confirm_selection()
    if _picker_closed then
      return
    end
    _picker_closed = true
    confirmed = true
    if #filtered > 0 then
      local sel = filtered[active_sel] or filtered[1]
      ThemeEngine.apply_theme(sel.id)
      ThemeEngine.save_active_theme(sel.id)
    else
      ThemeEngine.apply_theme(prev_theme)
    end
    pcall(vim.api.nvim_win_close, win, true)
    local ed = find_editor_win()
    if ed and vim.api.nvim_win_is_valid(ed) then
      vim.api.nvim_set_current_win(ed)
    end
    local _cb = vim.api.nvim_get_current_buf()
    if
      _cb
      and vim.api.nvim_buf_is_valid(_cb)
      and vim.bo[_cb].buftype == ""
      and vim.bo[_cb].modifiable
      and not vim.bo[_cb].readonly
      and vim.bo[_cb].filetype ~= "minimal_home"
      and not vim.b[_cb].is_homescreen
    then
      pcall(vim.cmd, "startinsert")
    end
    _G.active_menu_close_fn = nil
    minimal_ui_state.clear_active_menu(cancel_selection)
  end

  local function move_up()
    if #filtered == 0 then
      return
    end
    active_sel = active_sel - 1
    if active_sel < 1 then
      active_sel = #filtered
    end
    render(true)
  end

  local function move_down()
    if #filtered == 0 then
      return
    end
    active_sel = active_sel + 1
    if active_sel > #filtered then
      active_sel = 1
    end
    render(true)
  end

  local _picker_opened_at = (vim.uv or vim.loop).now()
  safe_autocmd("WinLeave", {
    buffer = buf,
    once = true,
    callback = function()
      if (vim.uv or vim.loop).now() - _picker_opened_at < 800 then
        return
      end
      cancel_selection()
    end,
  })

  vim.keymap.set({ "n", "i", "s", "v" }, "<CR>", confirm_selection, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "<Esc>", cancel_selection, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "<C-c>", cancel_selection, { buffer = buf, nowait = true })

  vim.keymap.set({ "n", "i", "s", "v" }, "<Up>", move_up, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "<C-p>", move_up, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "<Down>", move_down, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "<C-n>", move_down, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "<ScrollWheelUp>", move_up, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "<ScrollWheelDown>", move_down, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "<ScrollWheelLeft>", "<nop>", { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "<ScrollWheelRight>", "<nop>", { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "<LeftMouse>", function()
    local ok_m, mp = pcall(vim.fn.getmousepos)
    if ok_m and mp and mp.winid == win then
      local idx = (mp.line or 0) - 4
      if idx >= 1 and idx <= #filtered then
        active_sel = idx
        confirm_selection()
      end
    else
      cancel_selection()
    end
  end, { buffer = buf, nowait = true })

  -- The picker is often opened from a scheduled insert-mode chord; force a
  -- paint so it appears at once instead of waiting for the next input event.
  vim.schedule(function()
    pcall(vim.cmd, "redraw")
  end)
end

-- =============================================================================
-- UNIFIED APPEARANCE & FONT CONFIGURATION ENGINE (Ctrl+K Ctrl+F)
-- Multi-target control:
--   1: Editor   -> Family (live filter), Size (9..24pt), Weight (b/w500/w600), Spacing
--   2: Sidebar  -> Combined Scale Presets, Width, Icon Padding, Indent Depth, Chevrons, Git Badges
--   3: Terminal -> Drawer Height, Shell Profile, Line Spacing
-- =============================================================================
M.FontEngine = {}
local FontEngine = M.FontEngine
FontEngine.config_file = vim.fn.stdpath("state") .. "/font_config.json"
FontEngine.legacy_file = vim.fn.stdpath("state") .. "/active_font.txt"
FontEngine.cached_fonts = nil
FontEngine._fonts_verified = false
FontEngine._font_refresh_waiters = {}

FontEngine.font_sizes =
  { "9", "9.5", "10", "10.5", "11", "11.5", "12", "12.5", "13", "14", "15", "16", "18", "20", "24" }

-- Neovide guifont weight suffix. Names like ":medium" are ignored by
-- fontconfig (falls back to Regular); numeric ":weight=N" selects the real
-- face: 50=Light, 80=Regular, 100=Medium, 180=SemiBold. Bold keeps ":b".
-- Fonts without a face (e.g. Hermit has no Medium) fall back to the nearest.
FontEngine.weight_suffix = function(weight, bold_flag)
  local w = tostring(weight or "")
  if bold_flag or w == "bold" then
    return ":b"
  end
  local num = { light = 50, regular = 80, medium = 100, semibold = 180, demibold = 180, normal = 80 }
  if num[w] then
    return (w == "regular" or w == "normal") and "" or (":weight=" .. num[w])
  end
  local n = tonumber(w)
  if n then
    return (n == 80) and "" or (":weight=" .. math.floor(n))
  end
  return ""
end
FontEngine.font_weights = {
  { id = "light", name = "Light", weight_num = 50 },
  { id = "regular", name = "Regular", weight_num = 80 },
  { id = "medium", name = "Medium", weight_num = 100 },
  { id = "semibold", name = "SemiBold", weight_num = 180 },
  { id = "bold", name = "Bold", bold = true, weight_num = 200 },
}
FontEngine.line_spacings = {
  { val = -2, name = "Compact (-2 px)" },
  { val = 0, name = "Standard (0 px)" },
  { val = 2, name = "Relaxed (+2 px)" },
  { val = 4, name = "Spacious (+4 px)" },
}

FontEngine.scale_presets = {
  { id = "compact", name = "Compact (20 cols, 1-sp icon, 1-sp indent)", width = 20, padding = " ", indent = 1 },
  { id = "standard", name = "Standard (24 cols, 1-sp icon, 2-sp indent)", width = 24, padding = " ", indent = 2 },
  {
    id = "comfortable",
    name = "Comfortable (28 cols, 2-sp icon, 2-sp indent)",
    width = 28,
    padding = "  ",
    indent = 2,
  },
  { id = "spacious", name = "Spacious (32 cols, 2-sp icon, 3-sp indent)", width = 32, padding = "  ", indent = 3 },
  { id = "expanded", name = "Expanded (36 cols, 3-sp icon, 4-sp indent)", width = 36, padding = "   ", indent = 4 },
  { id = "roomy", name = "Roomy (40 cols, 3-sp icon, 4-sp indent)", width = 40, padding = "   ", indent = 4 },
}

FontEngine.sidebar_widths = {
  { val = 20, name = "20 columns (Ultra-compact)" },
  { val = 24, name = "24 columns (Standard compact)" },
  { val = 28, name = "28 columns (Medium comfortable)" },
  { val = 32, name = "32 columns (Spacious wide)" },
  { val = 36, name = "36 columns (Expanded wide)" },
  { val = 40, name = "40 columns (Extra roomy)" },
}

FontEngine.icon_paddings = {
  { val = "", name = "None (0 spaces - flush with folder arrows)" },
  { val = " ", name = "Compact (1 space - clean standard)" },
  { val = "  ", name = "Spacious (2 spaces - distinct separation)" },
  { val = "   ", name = "Expanded (3 spaces - wide layout)" },
}

FontEngine.indent_widths = {
  { val = 1, name = "1 space (Tight tree)" },
  { val = 2, name = "2 spaces (Standard clean tree)" },
  { val = 3, name = "3 spaces (Spacious stepped tree)" },
  { val = 4, name = "4 spaces (Deep indented hierarchy)" },
}

FontEngine.chevron_styles = {
  { id = "sleek", name = "Minimalist Sleek (› / ⌄)", closed = "›", open = "⌄" },
  { id = "nerd", name = "Nerd Font Angles ( / )", closed = "", open = "" },
  { id = "arrows", name = "Solid Triangles (▶ / ▼)", closed = "▶", open = "▼" },
  { id = "plusminus", name = "Plus / Minus (+ / -)", closed = "+", open = "-" },
  { id = "hidden", name = "Hidden (No arrows, folder icons only)", closed = " ", open = " " },
}

FontEngine.git_badge_styles = {
  { id = "dot", name = "Subtle Badge Dot (●)", placement = "after", show = true, style = "dot" },
  {
    id = "after",
    name = "After Filename (Clean ASCII: M, A, U, !)",
    placement = "after",
    show = true,
    style = "letters",
  },
  {
    id = "hidden",
    name = "Hidden (Distraction-Free, no git clutter)",
    placement = "after",
    show = false,
    style = "none",
  },
}

FontEngine.terminal_heights = {
  { val = 10, name = "10 rows (Compact drawer)" },
  { val = 14, name = "14 rows (Small drawer)" },
  { val = 18, name = "18 rows (Standard balanced)" },
  { val = 22, name = "22 rows (Medium comfort)" },
  { val = 26, name = "26 rows (Large workstation)" },
  { val = 30, name = "30 rows (Expanded drawer)" },
}

FontEngine.terminal_shells = (vim.fn.has("win32") == 1)
    and {
      { id = "auto", name = "Auto-Detect Default Shell" },
      { id = "pwsh", name = "PowerShell 7 (pwsh.exe)" },
      { id = "powershell", name = "Windows PowerShell (powershell.exe)" },
      { id = "cmd", name = "Command Prompt (cmd.exe)" },
      { id = "bash", name = "Git Bash (bash.exe)" },
    }
  or {
    { id = "auto", name = "Auto-Detect Default Shell" },
    { id = "bash", name = "Bash (/bin/bash)" },
    { id = "zsh", name = "Zsh (/usr/bin/zsh)" },
    { id = "sh", name = "Standard POSIX Shell (/bin/sh)" },
    { id = "fish", name = "Fish (fish)" },
  }

FontEngine.terminal_line_spacings = {
  { val = -2, name = "Compact (-2 px)" },
  { val = 0, name = "Standard (0 px)" },
  { val = 2, name = "Relaxed (+2 px)" },
}

local _font_defaults = {
  "0xProto Nerd Font",
  "CaskaydiaCove Nerd Font",
  "FiraCode Nerd Font",
  "JetBrainsMono Nerd Font",
  "VictorMono Nerd Font",
  "GeistMono Nerd Font",
  "CommitMono Nerd Font",
  "Monospace",
}

-- Fonts that are unsuitable for a code editor grid: emoji/color/symbol/icon
-- fonts are wide, colorful, or non-text glyphs that break alignment. Matched
-- by category pattern so users never have to maintain a per-font denylist --
-- Noto Color Emoji, Apple Color Emoji, Segoe UI Emoji, symbol/icon/dingbat
-- fonts all fall out automatically regardless of the user's installed set.
FontEngine.font_exclude_patterns = {
  "emoji",
  "color",
  "symbol",
  "icon",
  "dingbat",
  "wingdings",
  "webdings",
}

local function is_excluded_font(name)
  local lc = name:lower()
  for _, pat in ipairs(FontEngine.font_exclude_patterns) do
    if lc:find(pat, 1, true) then
      return true
    end
  end
  return false
end

local function parse_font_lines(list)
  local filtered = {}
  local seen = {}
  local seen_lc = {}
  for _, line in ipairs(list or {}) do
    -- fc-list prints comma-separated aliases per font; keep only the primary
    -- (first) name so the picker stays short and readable.
    local primary = tostring(line):match("^[^,\r\n]*") or tostring(line)
    local f = vim.trim(primary):gsub("^%s+", ""):gsub("%s+$", "")
    if f ~= "" and not f:match("^[%.@]") and not is_excluded_font(f) then
      local lc = f:lower()
      if not seen_lc[lc] then
        seen_lc[lc] = true
        seen[f] = true
        table.insert(filtered, f)
      end
    end
  end
  if #filtered == 0 then
    return vim.deepcopy(_font_defaults)
  end
  table.sort(filtered)
  return filtered
end

local _font_refresh_inflight = false
local function notify_font_waiters(list)
  local waiters = FontEngine._font_refresh_waiters
  FontEngine._font_refresh_waiters = {}
  for _, cb in ipairs(waiters) do
    pcall(cb, list)
  end
end

function FontEngine.refresh_installed_fonts(on_done)
  if type(on_done) == "function" then
    table.insert(FontEngine._font_refresh_waiters, on_done)
  end
  local is_win = (vim.fn.has("win32") == 1)
  -- No font lister available: keep the known defaults for the picker, but do
  -- NOT treat them as verified installed fonts (they are only guesses).
  if not is_win and vim.fn.executable("fc-list") == 0 then
    FontEngine.cached_fonts = vim.deepcopy(_font_defaults)
    FontEngine._fonts_verified = false
    if not _font_refresh_inflight then
      _font_refresh_inflight = true
      vim.schedule(function()
        _font_refresh_inflight = false
        notify_font_waiters(FontEngine.cached_fonts)
      end)
    end
    return FontEngine.cached_fonts
  end

  local cmd_argv
  if is_win then
    if vim.fn.executable("powershell.exe") == 1 then
      cmd_argv = {
        "powershell.exe",
        "-NoLogo",
        "-NoProfile",
        "-Command",
        "Add-Type -AssemblyName System.Drawing; (New-Object System.Drawing.Text.InstalledFontCollection).Families | ForEach-Object { $_.Name }",
      }
    else
      local ps_cmd = (vim.fn.executable("pwsh.exe") == 1) and "pwsh.exe" or "powershell"
      cmd_argv = {
        ps_cmd,
        "-NoLogo",
        "-NoProfile",
        "-Command",
        "Get-ItemProperty 'HKLM:\\SOFTWARE\\Microsoft\\Windows NT\\CurrentVersion\\Fonts','HKCU:\\SOFTWARE\\Microsoft\\Windows NT\\CurrentVersion\\Fonts' -ErrorAction SilentlyContinue | ForEach-Object { $_.PSObject.Properties } | Where-Object { $_.Name -notmatch '^PS' } | ForEach-Object { ($_.Name -replace '\\s*\\([^)]*\\)$','').Trim() } | Sort-Object -Unique",
      }
    end
  else
    cmd_argv = { "fc-list", ":spacing=100", "family" }
  end

  local function finish(raw_lines)
    local has_lines = type(raw_lines) == "table" and #raw_lines > 0
    local filtered = parse_font_lines(has_lines and raw_lines or {})
    FontEngine.cached_fonts = filtered
    FontEngine._fonts_verified = has_lines
    if has_lines then
      local cache_path = vim.fn.stdpath("state") .. "/font_cache_v2.json"
      pcall(vim.fn.mkdir, vim.fn.fnamemodify(cache_path, ":p:h"), "p")
      pcall(vim.fn.writefile, { vim.fn.json_encode(filtered) }, cache_path)
    end
    notify_font_waiters(filtered)
    return filtered
  end

  if vim.system then
    if not _font_refresh_inflight then
      _font_refresh_inflight = true
      local ok_spawn = pcall(
        vim.system,
        cmd_argv,
        { text = true },
        function(res)
          _font_refresh_inflight = false
          local lines = {}
          if res and res.code == 0 and res.stdout then
            lines = vim.split(res.stdout, "\n", { plain = true, trimempty = true })
          end
          vim.schedule(function()
            finish(lines)
          end)
        end
      )
      if not ok_spawn then
        _font_refresh_inflight = false
        FontEngine._fonts_verified = false
        vim.schedule(function()
          notify_font_waiters(FontEngine.cached_fonts or vim.deepcopy(_font_defaults))
        end)
      end
    end
    return FontEngine.cached_fonts or vim.deepcopy(_font_defaults)
  end

  local list = vim.fn.systemlist(cmd_argv)
  return finish(list)
end

function FontEngine.get_installed_fonts(on_ready)
  if FontEngine.cached_fonts then
    return FontEngine.cached_fonts
  end
  -- Read both cache versions so existing installs keep working.
  local state_dir = vim.fn.stdpath("state")
  for _, cache_name in ipairs({ "font_cache_v2.json", "font_cache.json" }) do
    local cache_path = state_dir .. "/" .. cache_name
    if vim.fn.filereadable(cache_path) == 1 then
      local lines = vim.fn.readfile(cache_path)
      if lines and #lines > 0 then
        local ok, data = pcall(vim.fn.json_decode, table.concat(lines, "\n"))
        if ok and type(data) == "table" and #data > 0 then
          local clean = {}
          for _, f in ipairs(data) do
            if type(f) == "string" and f ~= "" then
              clean[#clean + 1] = f
            end
          end
          if #clean > 0 then
            FontEngine.cached_fonts = clean
            FontEngine._fonts_verified = true
            return clean
          end
        end
      end
    end
  end
  return FontEngine.refresh_installed_fonts(on_ready)
end

local _font_cfg_cache = nil
local _font_cfg_mtime = nil
local function font_cfg_mtime_key()
  local uv = vim.uv or vim.loop
  local a = uv.fs_stat(FontEngine.config_file)
  local b = uv.fs_stat(FontEngine.legacy_file)
  local ka = a and a.mtime and (a.mtime.sec .. ":" .. a.mtime.nsec) or "none"
  local kb = b and b.mtime and (b.mtime.sec .. ":" .. b.mtime.nsec) or "none"
  return ka .. "|" .. kb
end

function FontEngine.get_config()
  local mkey = font_cfg_mtime_key()
  if _font_cfg_cache and _font_cfg_mtime == mkey then
    return vim.deepcopy(_font_cfg_cache)
  end
  local legacy_name = "CaskaydiaCove Nerd Font"
  if vim.fn.filereadable(FontEngine.legacy_file) == 1 then
    local l = vim.fn.readfile(FontEngine.legacy_file)
    if l and l[1] and l[1]:match("%S") then
      legacy_name = vim.trim(l[1])
    end
  end

  local cfg = {
    target = 1,
    editor = {
      family = legacy_name,
      size = "11.5",
      bold = false,
      weight = "regular",
      line_space = 0,
    },
    sidebar = {
      scale = 2,
      width = 24,
      icon_padding = " ",
      indent_width = 2,
      chevron_style = 1,
      git_badge = 1,
    },
    terminal = {
      height = 24,
      shell = "auto",
      line_space = 0,
    },
  }

  if vim.fn.filereadable(FontEngine.config_file) == 1 then
    local content = vim.fn.readfile(FontEngine.config_file)
    if content and #content > 0 then
      local ok, data = pcall(vim.fn.json_decode, table.concat(content, "\n"))
      if ok and type(data) == "table" then
        if data.editor and type(data.editor) == "table" then
          cfg.editor.family = tostring(data.editor.family or cfg.editor.family)
          cfg.editor.size = tostring(data.editor.size or cfg.editor.size)
          cfg.editor.weight = tostring(data.editor.weight or cfg.editor.weight)
          cfg.editor.bold = (data.editor.bold == true or cfg.editor.weight == "bold")
          cfg.editor.line_space = tonumber(data.editor.line_space) or 0
        elseif data.family then
          cfg.editor.family = tostring(data.family)
          cfg.editor.size = tostring(data.size or "11.5")
          cfg.editor.weight = tostring(data.weight or "regular")
          cfg.editor.bold = (data.bold == true or cfg.editor.weight == "bold")
          cfg.editor.line_space = tonumber(data.line_space) or 0
        end

        if data.sidebar and type(data.sidebar) == "table" then
          cfg.sidebar.scale = tonumber(data.sidebar.scale) or cfg.sidebar.scale
          cfg.sidebar.width = tonumber(data.sidebar.width) or cfg.sidebar.width
          if data.sidebar.icon_padding ~= nil then
            cfg.sidebar.icon_padding = data.sidebar.icon_padding
          end
          cfg.sidebar.indent_width = tonumber(data.sidebar.indent_width) or cfg.sidebar.indent_width
          cfg.sidebar.chevron_style = tonumber(data.sidebar.chevron_style) or cfg.sidebar.chevron_style
          cfg.sidebar.git_badge = tonumber(data.sidebar.git_badge) or cfg.sidebar.git_badge
        end

        if data.terminal and type(data.terminal) == "table" then
          cfg.terminal.height = tonumber(data.terminal.height) or cfg.terminal.height
          if data.terminal.shell then
            cfg.terminal.shell = tostring(data.terminal.shell)
          end
          cfg.terminal.line_space = tonumber(data.terminal.line_space) or cfg.terminal.line_space
        end

        cfg.target = tonumber(data.target) or 1
      end
    end
  end

  cfg.family = cfg.editor.family
  cfg.size = cfg.editor.size
  cfg.weight = cfg.editor.weight
  cfg.bold = cfg.editor.bold
  cfg.line_space = cfg.editor.line_space

  _font_cfg_cache = vim.deepcopy(cfg)
  _font_cfg_mtime = mkey
  return cfg
end

function FontEngine.save_config(cfg)
  if not cfg then
    return
  end
  pcall(vim.fn.mkdir, vim.fn.fnamemodify(FontEngine.config_file, ":p:h"), "p")
  local ed = cfg.editor
    or {
      family = cfg.family or "CaskaydiaCove Nerd Font",
      size = cfg.size or "11.5",
      weight = cfg.weight or "regular",
      bold = cfg.bold or false,
      line_space = cfg.line_space or 0,
    }
  local out = {
    target = cfg.target or 1,
    editor = ed,
    sidebar = cfg.sidebar or {
      scale = 2,
      width = 24,
      icon_padding = " ",
      indent_width = 2,
      chevron_style = 1,
      git_badge = 1,
    },
    terminal = cfg.terminal or {
      height = 24,
      shell = "auto",
      line_space = 0,
    },
  }
  local encoded = vim.fn.json_encode(out)
  vim.fn.writefile({ encoded }, FontEngine.config_file)
  _font_cfg_cache = nil
  _font_cfg_mtime = nil
  pcall(vim.fn.writefile, { ed.family }, FontEngine.legacy_file)
end

-- Preferred fallback fonts, in order. Used when the saved font family is not
-- installed so the app never passes a missing family to Neovide (which shows
-- a startup error dialog for any family it cannot load).
FontEngine.font_preferences = {
  "CaskaydiaCove Nerd Font Mono",
  "CaskaydiaCove Nerd Font",
  "CaskaydiaMono Nerd Font Mono",
  "CaskaydiaMono Nerd Font",
  "JetBrainsMono Nerd Font Mono",
  "JetBrainsMono Nerd Font",
  "JetBrainsMono NFM",
  "JetBrainsMono NF",
  "FiraCode Nerd Font Mono",
  "FiraCode Nerd Font",
  "0xProto Nerd Font",
  "VictorMono Nerd Font",
  "GeistMono Nerd Font",
  "CommitMono Nerd Font",
  "Cascadia Mono",
  "Consolas",
  "DejaVu Sans Mono",
  "Liberation Mono",
  "Ubuntu Mono",
  "Noto Sans Mono",
  "Source Code Pro",
  "Menlo",
  "Monaco",
}

local function font_looks_monospace(name)
  local lc = tostring(name or ""):lower()
  return lc:find("mono", 1, true) ~= nil
    or lc:find("nerd", 1, true) ~= nil
    or lc:find("code", 1, true) ~= nil
    or lc:find("consolas", 1, true) ~= nil
    or lc:find("courier", 1, true) ~= nil
    or lc:match(" nfm$") ~= nil
    or lc:match(" nf$") ~= nil
end

-- Resolve a requested family to an actually installed family name, or nil.
function FontEngine.resolve_family(fam, installed)
  if type(installed) ~= "table" or #installed == 0 then
    return nil
  end
  local by_lower = {}
  for _, f in ipairs(installed) do
    if type(f) == "string" and f ~= "" then
      by_lower[f:lower()] = f
    end
  end
  local base = vim.trim(tostring(fam or ""):match("^%s*([^,]*)") or "")
  if base ~= "" then
    if by_lower[base:lower()] then
      return by_lower[base:lower()]
    end
    -- Accept common "Nerd Font"/"NF" spelling variants.
    local alt = base:gsub("Nerd Font Mono", "NFM"):gsub("Nerd Font", "NF")
    if by_lower[alt:lower()] then
      return by_lower[alt:lower()]
    end
    alt = base:gsub(" NFM$", " Nerd Font Mono"):gsub(" NF$", " Nerd Font")
    if by_lower[alt:lower()] then
      return by_lower[alt:lower()]
    end
  end
  for _, pref in ipairs(FontEngine.font_preferences) do
    if by_lower[pref:lower()] then
      return by_lower[pref:lower()]
    end
  end
  for _, f in ipairs(installed) do
    if font_looks_monospace(f) then
      return f
    end
  end
  return nil
end

function FontEngine.sanitize_family(fam)
  fam = tostring(fam or "")
  if fam == "" then
    return fam
  end
  local installed = FontEngine.get_installed_fonts() or {}
  if FontEngine._fonts_verified then
    local resolved = FontEngine.resolve_family(fam, installed)
    if resolved then
      return resolved
    end
  end
  return fam
end

function FontEngine.apply_config(cfg, opts)
  opts = opts or {}
  if not cfg then
    return
  end
  local ed = cfg.editor or cfg
  if ed and ed.family and ed.family ~= "" then
    local function apply_resolved_font()
      local installed = FontEngine.get_installed_fonts() or {}
      local fam = FontEngine.resolve_family(ed.family, installed)
      if not fam then
        return
      end
      -- Set exactly ONE verified installed family. Extra fallback families
      -- that are not installed make Neovide raise a font error on startup.
      local font_str = fam .. ":h" .. (ed.size or "11.5")
      font_str = font_str .. FontEngine.weight_suffix(ed.weight, ed.bold)
      if vim.o.guifont == font_str then
        -- init.lua already applied this exact font pre-paint; re-setting it
        -- would make Neovide re-shape every glyph (visible horizontal shift).
        FontEngine._last_font_str = font_str
      elseif FontEngine._last_font_str ~= font_str then
        FontEngine._last_font_str = font_str
        pcall(function()
          vim.o.guifont = font_str
        end)
        if not opts.skip_redraw then
          pcall(vim.cmd, "redraw")
        end
      end
      if vim.g.neovide then
        pcall(function()
          vim.g.neovide_line_space = tonumber(ed.line_space) or 0
        end)
      end
    end
    if FontEngine._fonts_verified then
      apply_resolved_font()
    elseif not FontEngine._auto_refreshing_fonts then
      -- First launch: no verified installed-font list yet. Refresh once in the
      -- background, then apply only if the list is real.
      FontEngine._auto_refreshing_fonts = true
      FontEngine.refresh_installed_fonts(function()
        FontEngine._auto_refreshing_fonts = false
        if FontEngine._fonts_verified then
          vim.schedule(function()
            if FontEngine._fonts_verified then
              apply_resolved_font()
            end
          end)
        end
      end)
    end
  end

  local sb = cfg.sidebar
  if sb then
    if sb.width then
      _sidebar_width = tonumber(sb.width) or 24
      local ok_c, ch = pcall(get_chrome)
      if ok_c and ch and not vim.g._minimal_saved_sidebar_width then
        ch.sidebar_width = _sidebar_width
      end
    end
    local _xp = (require("minimal_prefs").prefs or {})
    local sb_sig = table.concat({
      tostring(_sidebar_width),
      tostring(sb.indent_width or 2),
      tostring(sb.icon_padding or " "),
      tostring(sb.chevron_style or 1),
      tostring(sb.git_badge or 1),
      tostring(_xp.showFileIcons ~= false),
      tostring(_xp.showFolderIcons ~= false),
      tostring(_xp.explorerGroupEmpty == true),
    }, "|")
    local tree_loaded = package.loaded["nvim-tree"]
    -- Record the signature even before nvim-tree loads: the tree is then
    -- created with _sidebar_width directly, and a later identical
    -- apply_config must not re-setup + resize + reload it (layout shift).
    local _sb_sig_changed = FontEngine._last_sidebar_sig ~= sb_sig
    if _sb_sig_changed then
      FontEngine._last_sidebar_sig = sb_sig
    end
    if tree_loaded and _sb_sig_changed then
      local ok_api, api = pcall(require, "nvim-tree.api")
      local was_visible = ok_api and api.tree and pcall(api.tree.is_visible) and api.tree.is_visible() or false
      local prev_win = vim.api.nvim_get_current_win()
      local prev_buf = vim.api.nvim_win_is_valid(prev_win) and vim.api.nvim_win_get_buf(prev_win) or nil
      local was_tree_focused = prev_buf
          and vim.api.nvim_buf_is_valid(prev_buf)
          and vim.bo[prev_buf].filetype == "NvimTree"
        or false
      local chev = FontEngine.chevron_styles[sb.chevron_style] or FontEngine.chevron_styles[1]
      local git_opt = FontEngine.git_badge_styles[sb.git_badge] or FontEngine.git_badge_styles[1]
      local git_glyphs = {
        unstaged = (git_opt.style == "dot") and "●" or "M",
        staged = (git_opt.style == "dot") and "●" or "A",
        unmerged = "!",
        renamed = "R",
        untracked = (git_opt.style == "dot") and "●" or "U",
        deleted = "D",
        ignored = "·",
      }
      local decorators = get_chrome().minimal_icon_decorator
          and {
            "Git",
            "Open",
            "Hidden",
            "Modified",
            "Bookmark",
            "Diagnostics",
            "Copied",
            get_chrome().minimal_icon_decorator,
            "Cut",
          }
        or nil

      pcall(function()
        local ok_nt_cfg, nt_cfg = pcall(require, "nvim-tree.config")
        local prev_u = (ok_nt_cfg and nt_cfg.u_clone and nt_cfg.u_clone()) or {}
        tree_loaded.setup(vim.tbl_deep_extend("force", prev_u, {
          sort = minimal_tree_sort,
          git = {
            enable = true,
            ignore = false,
            show_on_dirs = true,
            show_on_open_dirs = false,
            timeout = 400,
          },
          view = {
            width = _sidebar_width,
            side = "left",
            signcolumn = "no",
            cursorline = true,
            preserve_window_proportions = true,
          },
          renderer = {
            group_empty = ((require("minimal_prefs").prefs or {}).explorerGroupEmpty == true),
            root_folder_label = false, -- Completely hides root folder / path from sidebar
            indent_width = tonumber(sb.indent_width) or 2,
            decorators = decorators,
            icons = {
              padding = sb.icon_padding or " ",
              git_placement = git_opt.placement or "after",
              modified_placement = "after",
              show = {
                file = ((require("minimal_prefs").prefs or {}).showFileIcons ~= false),
                folder = ((require("minimal_prefs").prefs or {}).showFolderIcons ~= false),
                folder_arrow = (chev.id ~= "hidden"),
                git = git_opt.show,
                modified = true,
                diagnostics = true,
              },
              glyphs = {
                folder = {
                  arrow_closed = chev.closed or "›",
                  arrow_open = chev.open or "⌄",
                },
                git = git_glyphs,
              },
            },
          },
        }))
        if ok_api and api.tree then
          if was_visible and not api.tree.is_visible() then
            pcall(api.tree.open, { focus = was_tree_focused })
          end
          if api.tree.is_visible() then
            pcall(api.tree.resize, { width = _sidebar_width })
            pcall(api.tree.reload)
          end
          if not was_tree_focused and prev_win and vim.api.nvim_win_is_valid(prev_win) then
            pcall(vim.api.nvim_set_current_win, prev_win)
          end
        end
      end)
    end
  end

  local tm = cfg.terminal
  if tm and tm.height then
    local th = tonumber(tm.height) or 24
    local set_h = _G.set_term_height or _G.minimal_set_term_height
    if set_h then
      pcall(set_h, th)
    end
    local get_tw = _G.get_term_win or _G.minimal_get_term_win
    local tw = get_tw and get_tw() or nil
    if tw and vim.api.nvim_win_is_valid(tw) then
      local cur_h = vim.api.nvim_win_get_height(tw)
      if th >= 4 and th <= 80 and th ~= cur_h then
        pcall(vim.api.nvim_win_set_height, tw, th)
      end
    end
  end
end

function FontEngine.get_active_font()
  return FontEngine.get_config().family
end

function FontEngine.apply_font(font_name)
  local cfg = FontEngine.get_config()
  cfg.editor.family = font_name
  cfg.family = font_name
  FontEngine.apply_config(cfg)
end

function FontEngine.save_active_font(font_name)
  local cfg = FontEngine.get_config()
  cfg.editor.family = font_name
  cfg.family = font_name
  FontEngine.save_config(cfg)
end

function FontEngine.adjust_size(delta)
  local cfg = FontEngine.get_config()
  if delta == 0 then
    cfg.editor.size = "11.5"
  else
    local cur = tonumber(cfg.editor.size) or 11.5
    local new_sz = math.max(8.0, math.min(30.0, cur + delta))
    cfg.editor.size = string.format(new_sz % 1 == 0 and "%.0f" or "%.1f", new_sz)
  end
  cfg.size = cfg.editor.size
  FontEngine.save_config(cfg)
  FontEngine.apply_config(cfg)
  vim.notify("Font size: " .. cfg.editor.size .. "pt", vim.log.levels.INFO)
end

function FontEngine.apply_preset(font_name)
  local cfg = FontEngine.get_config()
  cfg.editor.family = font_name
  cfg.family = font_name
  FontEngine.save_config(cfg)
  FontEngine.apply_config(cfg)
  vim.notify("Active Font: " .. font_name, vim.log.levels.INFO)
end

-- Live Font Size Scaler Keymaps: Ctrl+= (Zoom In), Ctrl+- (Zoom Out), Ctrl+0 (Reset)
vim.keymap.set({ "n", "i", "v", "s" }, "<C-=>", function()
  FontEngine.adjust_size(1)
end, { desc = "Zoom In Font Size" })
vim.keymap.set({ "n", "i", "v", "s" }, "<C-+>", function()
  FontEngine.adjust_size(1)
end, { desc = "Zoom In Font Size" })
vim.keymap.set({ "n", "i", "v", "s" }, "<C-->", function()
  FontEngine.adjust_size(-1)
end, { desc = "Zoom Out Font Size" })
vim.keymap.set({ "n", "i", "v", "s" }, "<C-0>", function()
  FontEngine.adjust_size(0)
end, { desc = "Reset Font Size" })

vim.api.nvim_create_user_command("FontSize", function(opts)
  local arg = tonumber(opts.args)
  if arg then
    local cfg = FontEngine.get_config()
    cfg.editor.size = tostring(arg)
    cfg.size = tostring(arg)
    FontEngine.save_config(cfg)
    FontEngine.apply_config(cfg)
    vim.notify("Font size: " .. cfg.editor.size .. "pt", vim.log.levels.INFO)
  end
end, { nargs = 1 })

vim.api.nvim_create_user_command("FontPreset", function(opts)
  if opts.args and opts.args ~= "" then
    FontEngine.apply_preset(opts.args)
  end
end, { nargs = 1 })

M.open_font_picker = function()
  require("minimal_panels").open_font_family_picker()
end

M.ThemeEngine = ThemeEngine
M.FontEngine = FontEngine
M.get_active_palette = ThemeEngine.get_active_palette
return M
