-- =============================================================================
-- Minimal Code Editor - Fast Bytecode-Cached Entrypoint (Linux)
-- Crafted by indiedev
-- =============================================================================

if vim.loader then
  vim.loader.enable()
end

-- The leader is backslash everywhere in the docs (\kk, \sc, ...).
-- Space is kept as an alias via a remap in minimal_parity.lua.
-- It must be set BEFORE the first <Bslash> mapping is created, otherwise nvim
-- silently binds every documented shortcut to "" instead.
if vim.g.mapleader == nil or vim.g.mapleader == "" then
  vim.g.mapleader = " "
end

-- Apply the saved GUI font before the UI is created. Neovide otherwise starts
-- with the generic "monospace" family (which does not exist on Windows), skips
-- it, and then re-shapes the whole grid when the config applies the font later
-- — that shows up as distorted text and a slow, redraw-heavy startup.
do
  pcall(function()
    local cfg_file = vim.fn.stdpath("state") .. "/font_config.json"
    local f = io.open(cfg_file, "r")
    if f then
      local raw = f:read("*a")
      f:close()
      local ok, data = pcall(vim.json.decode, raw)
      local ed = ok and type(data) == "table" and data.editor or nil
      if ed and type(ed.family) == "string" and ed.family ~= "" then
        local family = ed.family
        if vim.fn.has("win32") == 1 then
          family = vim.trim((family:match("^%s*([^,]*)") or family))
          local installed = {}
          local cf = io.open(vim.fn.stdpath("state") .. "/font_cache.json", "r")
          if cf then
            local craw = cf:read("*a")
            cf:close()
            local ok_c, list = pcall(vim.json.decode, craw)
            if ok_c and type(list) == "table" then
              for _, fam_name in ipairs(list) do
                installed[fam_name:lower()] = fam_name
              end
            end
          end
          if next(installed) and not installed[family:lower()] then
            for _, pref in ipairs({
              "jetbrainsmono nfm",
              "jetbrainsmono nf",
              "caskaydiacove nerd font mono",
              "cascadia mono",
              "consolas",
            }) do
              if installed[pref] then
                family = installed[pref]
                break
              end
            end
          end
        end
        local font_str = family .. ":h" .. tostring(ed.size or "11.5")
        if ed.bold == true or ed.weight == "bold" then
          font_str = font_str .. ":b"
        elseif type(ed.weight) == "string" and ed.weight ~= "" and ed.weight ~= "regular" then
          font_str = font_str .. ":" .. ed.weight
        end
        vim.o.guifont = font_str
      end
    end
  end)
end

local uv_init = vim.uv or vim.loop
local function is_dir_fast(path)
  local st = path and path ~= "" and uv_init.fs_stat(path)
  return st ~= nil and st.type == "directory"
end
local function opt_has_path(opt_str, path)
  return opt_str == path
    or opt_str:find("," .. path .. ",", 1, true) ~= nil
    or opt_str:sub(1, #path + 1) == (path .. ",")
    or opt_str:sub(-(#path + 1)) == ("," .. path)
end

-- Ensure standard local bin directories are in PATH for LSPs and formatters
do
  local is_win = (vim.fn.has("win32") == 1)
  local path_sep = is_win and ";" or ":"
  local home = vim.fn.expand("~")
  local appname = (vim.env.NVIM_APPNAME and vim.env.NVIM_APPNAME ~= "") and vim.env.NVIM_APPNAME or "minimal"
  local extra_bins
  if is_win then
    local localapp = vim.env.LOCALAPPDATA or (home .. "\\AppData\\Local")
    local appdata = vim.env.APPDATA or (home .. "\\AppData\\Roaming")
    extra_bins = {
      localapp .. "\\" .. appname .. "-bin",
      localapp .. "\\" .. appname .. "-data\\lsp\\jdtls\\bin",
      appdata .. "\\npm",
      home .. "\\go\\bin",
      home .. "\\.cargo\\bin",
      home .. "\\.dotnet\\tools",
      localapp .. "\\nvim-data\\mason\\bin",
    }
  else
    local data_home = vim.fn.stdpath("data")
    extra_bins = {
      home .. "/.local/bin",
      data_home .. "/lsp/jdtls/bin",
      (vim.env.MINIMAL_ROOT and (vim.env.MINIMAL_ROOT .. "/lsp/jdtls/bin"))
        or (home .. "/.local/share/minimal/lsp/jdtls/bin"),
      home .. "/go/bin",
      home .. "/.cargo/bin",
      home .. "/.dotnet/tools",
      home .. "/.pub-cache/bin",
      home .. "/.ghcup/bin",
      home .. "/.local/share/nvim/mason/bin",
    }
  end
  local cur_path = vim.env.PATH or ""
  for i = #extra_bins, 1, -1 do
    local bin_dir = extra_bins[i]
    if not cur_path:find(bin_dir, 1, true) and is_dir_fast(bin_dir) then
      cur_path = bin_dir .. path_sep .. cur_path
    end
  end
  vim.env.PATH = cur_path
  vim.g._minimal_paths_added = true
end

-- Disable unused legacy remote plugin providers
vim.g.loaded_perl_provider = 0
vim.g.loaded_ruby_provider = 0
vim.g.loaded_node_provider = 0
vim.g.loaded_python3_provider = 0

-- Disable unused slow built-in Vim runtime plugins
vim.g.loaded_netrw = 1
vim.g.loaded_netrwPlugin = 1

-- TUI: do not query the terminal for its background color (DSR). Some
-- terminals do not answer, which stalls startup and leaves the screen blank.
-- The theme sets the real value later.
pcall(function() vim.o.t_RB = "" end)
pcall(function() vim.o.background = "dark" end)
vim.g.loaded_gzip = 1
vim.g.loaded_tarPlugin = 1
vim.g.loaded_zipPlugin = 1
vim.g.loaded_tutor_mode_plugin = 1
vim.g.loaded_2html_plugin = 1
vim.g.loaded_rplugin = 1
vim.g.loaded_man = 1
vim.g.loaded_spellfile_plugin = 1
vim.g.loaded_matchit = 1

-- Ensure standalone minimal packpath, config dir & parser runtimes are recognized without double-sourcing
local is_win_boot = (vim.fn.has("win32") == 1)
local minimal_site
do
  local mr = vim.env.MINIMAL_ROOT
  local data_site = vim.fn.stdpath("data") .. "/site"
  local gui_site = is_win_boot and ((vim.env.LOCALAPPDATA or vim.fn.expand("~")) .. "\\minimal-gui\\site")
    or vim.fn.expand("~/.local/share/minimal-gui/site")
  local legacy_site = is_win_boot and data_site or vim.fn.expand("~/.local/share/minimal/site")
  if mr and mr ~= "" and is_dir_fast(mr .. "/site") then
    minimal_site = mr .. "/site"
  elseif is_dir_fast(data_site .. "/pack") then
    minimal_site = data_site
  elseif is_dir_fast(gui_site) then
    minimal_site = gui_site
  elseif is_dir_fast(data_site) then
    minimal_site = data_site
  else
    minimal_site = legacy_site
  end
end
local minimal_cfg = vim.fn.stdpath("config")
local fallback_cfg = is_win_boot and ((vim.env.LOCALAPPDATA or vim.fn.expand("~")) .. "\\minimal")
  or vim.fn.expand("~/.config/minimal")
-- Bundle / direct `-u <dir>/init.lua` mode: prefer MINIMAL_ROOT/config, then this init.lua's own folder
local bundle_cfg = nil
local mr = vim.env.MINIMAL_ROOT
if mr and mr ~= "" and is_dir_fast(mr .. "/config/lua") then
  bundle_cfg = mr .. "/config"
end
local self_src = debug.getinfo(1, "S") and debug.getinfo(1, "S").source
local self_cfg = (type(self_src) == "string" and self_src:sub(1, 1) == "@")
    and vim.fs.dirname(vim.fs.normalize(self_src:sub(2)))
  or nil
if bundle_cfg then
  minimal_cfg = bundle_cfg
elseif self_cfg and is_dir_fast(self_cfg .. "/lua") then
  minimal_cfg = self_cfg
elseif not is_dir_fast(minimal_cfg .. "/lua") and is_dir_fast(fallback_cfg .. "/lua") then
  minimal_cfg = fallback_cfg
end
if not opt_has_path(vim.o.runtimepath, minimal_cfg) then
  vim.opt.runtimepath:prepend(minimal_cfg)
end

-- Ensure bundled Neovim parsers (e.g. vim.so for cmdline highlighting) under
-- <prefix>/lib/nvim are on runtimepath when nvim binary is copied outside bin/.
do
  local vr = vim.env.VIMRUNTIME
  if vr and vr ~= "" then
    local rt_lib = vim.fn.fnamemodify(vr, ":h:h:h") .. "/lib/nvim"
    if is_dir_fast(rt_lib .. "/parser") and not opt_has_path(vim.o.runtimepath, rt_lib) then
      vim.opt.runtimepath:append(rt_lib)
    end
  end
end

-- Migrate deferred plugins out of start/ into opt/ once so startup stays fast (~20-25ms)
local lazy_start_dir = minimal_site .. "/pack/plugins/start"
local lazy_opt_dir = minimal_site .. "/pack/plugins/opt"
if is_dir_fast(lazy_start_dir .. "/LuaSnip") or is_dir_fast(lazy_start_dir .. "/nvim-tree.lua") then
  vim.fn.mkdir(lazy_opt_dir, "p")
  for _, plugin_name in ipairs({
    "LuaSnip",
    "friendly-snippets",
    "nvim-cmp",
    "cmp-buffer",
    "cmp_luasnip",
    "cmp-nvim-lsp",
    "cmp-nvim-lua",
    "cmp-path",
    "nvim-autopairs",
    "emmet-vim",
    "conform.nvim",
    "color-picker.nvim",
    "nvim-colorizer.lua",
    "indent-blankline.nvim",
    "multiple-cursors.nvim",
    "nvim-lspconfig",
    "nvim-treesitter",
    "gitsigns.nvim",
    "rainbow-delimiters.nvim",
    "bufferline.nvim",
    "nvim-tree.lua",
    "nvim-web-devicons",
  }) do
    local src = lazy_start_dir .. "/" .. plugin_name
    local dst = lazy_opt_dir .. "/" .. plugin_name
    if is_dir_fast(src) and not is_dir_fast(dst) then
      vim.uv.fs_rename(src, dst)
    end
  end
end

local has_minimal_plugins = is_dir_fast(minimal_site .. "/pack/plugins/opt/nvim-tree.lua")
  or is_dir_fast(minimal_site .. "/pack/plugins/start/nvim-tree.lua")
if is_dir_fast(minimal_site) then
  if not opt_has_path(vim.o.packpath, minimal_site) then
    vim.opt.packpath:prepend(minimal_site)
  end
  if not opt_has_path(vim.o.runtimepath, minimal_site) then
    vim.opt.runtimepath:prepend(minimal_site)
  end
end
if not has_minimal_plugins then
  local nvim_site = is_win_boot and ((vim.env.LOCALAPPDATA or vim.fn.expand("~")) .. "\\nvim-data\\site")
    or vim.fn.expand("~/.local/share/nvim/site")
  if is_dir_fast(nvim_site) then
    if not opt_has_path(vim.o.packpath, nvim_site) then
      vim.opt.packpath:append(nvim_site)
    end
    if not opt_has_path(vim.o.runtimepath, nvim_site) then
      vim.opt.runtimepath:append(nvim_site)
    end
  end
end

-- Silence deprecation warning for vim.tbl_flatten across all plugins
-- Guarded: with a wrong/missing VIMRUNTIME, accessing vim.iter raises
-- (module 'vim.iter' not found) instead of returning nil, which would
-- abort the whole config before minimal_core loads. Never let this die.
pcall(function()
  if vim.iter then
    vim.tbl_flatten = function(t)
      return vim.iter(t):flatten(math.huge):totable()
    end
  end
end)

-- Ensure Treesitter queries runtime is always available in runtimepath
local ts_queries_dir = minimal_site .. "/pack/plugins/opt/nvim-treesitter/runtime"
if is_dir_fast(ts_queries_dir) and not opt_has_path(vim.o.runtimepath, ts_queries_dir) then
  vim.opt.runtimepath:append(ts_queries_dir)
end

require("minimal_core")
