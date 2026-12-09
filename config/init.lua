-- =============================================================================
-- Minimal Code Editor - Fast Bytecode-Cached Entrypoint (Linux)
-- Crafted by indiedev
-- =============================================================================

_G._minimal_start_hrtime = (vim.uv and vim.uv.hrtime) and vim.uv.hrtime() or nil

if vim.loader then
  vim.loader.enable()
end

-- Apply the saved GUI font before the UI is created. Neovide otherwise starts
-- with the generic "monospace" family (which does not exist on Windows), skips
-- it, and then re-shapes the whole grid when the config applies the font later
-- — that shows up as distorted text and a slow, redraw-heavy startup.
do
  -- Applied unconditionally: Neovide's `g:neovide` flag is only set once the UI
  -- attaches, which is later than this file, so a `vim.g.neovide` guard here
  -- never fires and the GUI keeps rendering with its own default font.
  pcall(function()
    local cfg_file = vim.fn.stdpath("state") .. "/font_config.json"
    if vim.fn.filereadable(cfg_file) == 1 then
      local ok, data = pcall(function()
        return vim.json.decode(table.concat(vim.fn.readfile(cfg_file), "\n"))
      end)
      local ed = ok and type(data) == "table" and data.editor or nil
      if ed and type(ed.family) == "string" and ed.family ~= "" then
        local family = ed.family
        if vim.fn.has("win32") == 1 then
          -- Drop stale/uninstalled families (e.g. CaskaydiaCove on a machine
          -- that only has JetBrainsMono) so the GUI never falls back mid-grid.
          family = vim.trim((family:match("^%s*([^,]*)") or family))
          local installed = {}
          local cache = vim.fn.stdpath("state") .. "/font_cache.json"
          if vim.fn.filereadable(cache) == 1 then
            local ok_c, list = pcall(function()
              return vim.json.decode(table.concat(vim.fn.readfile(cache), "\n"))
            end)
            if ok_c and type(list) == "table" then
              for _, f in ipairs(list) do installed[f:lower()] = f end
            end
          end
          if next(installed) and not installed[family:lower()] then
            for _, pref in ipairs({ "jetbrainsmono nfm", "jetbrainsmono nf", "caskaydiacove nerd font mono", "cascadia mono", "consolas" }) do
              if installed[pref] then family = installed[pref] break end
            end
          end
        end
        local font_str = family .. ":h" .. tostring(ed.size or "11.5")
        if ed.bold == true or ed.weight == "bold" then
          font_str = font_str .. ":b"
        end
        vim.o.guifont = font_str
      end
    end
  end)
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

-- Ensure bundled Neovim parsers (e.g. vim.so for cmdline highlighting) under
-- <prefix>/lib/nvim are on runtimepath when nvim binary is copied outside bin/.
do
  local vr = vim.env.VIMRUNTIME
  if vr and vr ~= "" then
    local rt_lib = vim.fn.fnamemodify(vr, ":h:h:h") .. "/lib/nvim"
    if vim.fn.isdirectory(rt_lib .. "/parser") == 1 and not vim.tbl_contains(vim.opt.runtimepath:get(), rt_lib) then
      vim.opt.runtimepath:append(rt_lib)
    end
  end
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
_G._minimal_site_dir = minimal_site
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
