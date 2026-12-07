-- =============================================================================
-- Minimal Code Editor - Fast Bytecode-Cached Entrypoint (Linux)
-- Crafted by indiedev
-- =============================================================================

if vim.loader then
  vim.loader.enable()
end

-- Ensure standard local bin directories are in PATH for LSPs and formatters
do
  local is_win = (vim.fn.has("win32") == 1)
  local path_sep = is_win and ";" or ":"
  local home = vim.fn.expand("~")
  local extra_bins
  if is_win then
    local localapp = vim.env.LOCALAPPDATA or (home .. "\\AppData\\Local")
    local appdata = vim.env.APPDATA or (home .. "\\AppData\\Roaming")
    extra_bins = {
      localapp .. "\\minimal-bin",
      localapp .. "\\minimal-data\\lsp\\jdtls\\bin",
      appdata .. "\\npm",
      home .. "\\go\\bin",
      home .. "\\.cargo\\bin",
      home .. "\\.dotnet\\tools",
      localapp .. "\\nvim-data\\mason\\bin",
    }
  else
    extra_bins = {
      home .. "/.local/bin",
      home .. "/.local/share/minimal/lsp/jdtls/bin",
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
    if not cur_path:find(bin_dir, 1, true) and vim.fn.isdirectory(bin_dir) == 1 then
      cur_path = bin_dir .. path_sep .. cur_path
    end
  end
  vim.env.PATH = cur_path
end

-- Disable unused legacy remote plugin providers
vim.g.loaded_perl_provider = 0
vim.g.loaded_ruby_provider = 0
vim.g.loaded_node_provider = 0
vim.g.loaded_python3_provider = 0

-- Disable unused slow built-in Vim runtime plugins
vim.g.loaded_netrw = 1
vim.g.loaded_netrwPlugin = 1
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
  if mr and mr ~= "" and vim.fn.isdirectory(mr .. "/site") == 1 then
    minimal_site = mr .. "/site"
  else
    minimal_site = is_win_boot and (vim.fn.stdpath("data") .. "/site") or vim.fn.expand("~/.local/share/minimal/site")
  end
end
local minimal_cfg = vim.fn.stdpath("config")
local fallback_cfg = is_win_boot and ((vim.env.LOCALAPPDATA or vim.fn.expand("~")) .. "\\minimal") or vim.fn.expand("~/.config/minimal")
-- Bundle mode: config lives next to the launcher (MINIMAL_ROOT/config)
local bundle_cfg = nil
local mr = vim.env.MINIMAL_ROOT
if mr and mr ~= "" and vim.fn.isdirectory(mr .. "/config/lua") == 1 then
  bundle_cfg = mr .. "/config"
end
if bundle_cfg then
  minimal_cfg = bundle_cfg
elseif vim.fn.isdirectory(minimal_cfg .. "/lua") == 0 and vim.fn.isdirectory(fallback_cfg .. "/lua") == 1 then
  minimal_cfg = fallback_cfg
end
if not vim.tbl_contains(vim.opt.runtimepath:get(), minimal_cfg) then
  vim.opt.runtimepath:prepend(minimal_cfg)
end

-- Migrate deferred plugins out of start/ into opt/ once so startup stays fast (~20-25ms)
local lazy_start_dir = minimal_site .. "/pack/plugins/start"
local lazy_opt_dir = minimal_site .. "/pack/plugins/opt"
if vim.fn.isdirectory(lazy_start_dir .. "/LuaSnip") == 1 or vim.fn.isdirectory(lazy_start_dir .. "/nvim-tree.lua") == 1 then
  vim.fn.mkdir(lazy_opt_dir, "p")
  for _, plugin_name in ipairs({
    "LuaSnip", "friendly-snippets", "nvim-cmp", "cmp-buffer",
    "cmp_luasnip", "cmp-nvim-lsp", "cmp-nvim-lua", "cmp-path",
    "nvim-autopairs", "emmet-vim", "conform.nvim", "color-picker.nvim",
    "nvim-colorizer.lua", "indent-blankline.nvim", "multiple-cursors.nvim",
    "nvim-lspconfig", "nvim-treesitter", "gitsigns.nvim", "rainbow-delimiters.nvim",
    "bufferline.nvim", "nvim-tree.lua", "nvim-web-devicons",
  }) do
    local src = lazy_start_dir .. "/" .. plugin_name
    local dst = lazy_opt_dir .. "/" .. plugin_name
    if vim.fn.isdirectory(src) == 1 and vim.fn.isdirectory(dst) == 0 then
      vim.uv.fs_rename(src, dst)
    end
  end
end

local has_minimal_plugins = vim.fn.isdirectory(minimal_site .. "/pack/plugins/opt/nvim-tree.lua") == 1
  or vim.fn.isdirectory(minimal_site .. "/pack/plugins/start/nvim-tree.lua") == 1
if vim.fn.isdirectory(minimal_site) == 1 then
  if not vim.tbl_contains(vim.opt.packpath:get(), minimal_site) then
    vim.opt.packpath:prepend(minimal_site)
  end
  if not vim.tbl_contains(vim.opt.runtimepath:get(), minimal_site) then
    vim.opt.runtimepath:prepend(minimal_site)
  end
end
if not has_minimal_plugins then
  local nvim_site = is_win_boot and ((vim.env.LOCALAPPDATA or vim.fn.expand("~")) .. "\\nvim-data\\site") or vim.fn.expand("~/.local/share/nvim/site")
  if vim.fn.isdirectory(nvim_site) == 1 then
    if not vim.tbl_contains(vim.opt.packpath:get(), nvim_site) then
      vim.opt.packpath:append(nvim_site)
    end
    if not vim.tbl_contains(vim.opt.runtimepath:get(), nvim_site) then
      vim.opt.runtimepath:append(nvim_site)
    end
  end
end

-- Silence deprecation warning for vim.tbl_flatten across all plugins
if vim.iter then
  vim.tbl_flatten = function(t)
    return vim.iter(t):flatten(math.huge):totable()
  end
end

-- Ensure Treesitter queries runtime is always available in runtimepath
local ts_queries_dir = minimal_site .. "/pack/plugins/opt/nvim-treesitter/runtime"
if vim.fn.isdirectory(ts_queries_dir) == 1 and not vim.tbl_contains(vim.opt.runtimepath:get(), ts_queries_dir) then
  vim.opt.runtimepath:append(ts_queries_dir)
end

require("minimal_core")
