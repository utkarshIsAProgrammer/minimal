-- =============================================================================
-- Minimal Code Editor - Fast Bytecode-Cached Entrypoint (Linux)
-- =============================================================================

do
  local uv = vim.uv or vim.loop
  if uv and uv.hrtime then
    vim.g._minimal_boot_start_hr = uv.hrtime()
  end
end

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

-- Some state files are written before the first frame. Make sure the state
-- directory exists even on a fresh install where nothing created it yet.
pcall(vim.fn.mkdir, vim.fn.stdpath("state"), "p")

-- Apply the saved GUI font before the UI is created, but ONLY when the font
-- family is verified as installed. Neovide shows a startup error dialog (and
-- exits quickly) when any family in guifont is missing, so never guess here.
do
  pcall(function()
    local state_dir = vim.fn.stdpath("state")
    local function read_json(path)
      local f = io.open(path, "r")
      if not f then
        return nil
      end
      local raw = f:read("*a")
      f:close()
      local ok, data = pcall(vim.json.decode, raw)
      if ok then
        return data
      end
      return nil
    end

    local data = read_json(state_dir .. "/font_config.json")
    local ed = type(data) == "table" and data.editor or nil
    if not ed and type(data) == "table" and type(data.family) == "string" then
      ed = { family = data.family, size = data.size, weight = data.weight, bold = data.bold }
    end
    if not (type(ed) == "table" and type(ed.family) == "string" and ed.family ~= "") then
      return
    end

    local is_win = (vim.fn.has("win32") == 1)
    local installed = {}
    local verified = false
    for _, cache_name in ipairs({ "font_cache_v2.json", "font_cache.json" }) do
      local list = read_json(state_dir .. "/" .. cache_name)
      if type(list) == "table" and #list > 0 then
        for _, name in ipairs(list) do
          if type(name) == "string" and name ~= "" then
            installed[#installed + 1] = name
          end
        end
        if #installed > 0 then
          verified = true
          break
        end
      end
    end

    local function clean_family(s)
      return vim.trim(tostring(s or ""):match("^%s*([^,]*)") or "")
    end
    local by_lower = {}
    for _, name in ipairs(installed) do
      by_lower[name:lower()] = name
    end

    local preferred = {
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

    local family = nil
    local base = clean_family(ed.family)
    if verified then
      if base ~= "" and by_lower[base:lower()] then
        family = by_lower[base:lower()]
      end
      if not family and base ~= "" then
        local alt = base:gsub("Nerd Font Mono", "NFM"):gsub("Nerd Font", "NF")
        family = by_lower[alt:lower()]
      end
      if not family then
        for _, cand in ipairs(preferred) do
          if by_lower[cand:lower()] then
            family = by_lower[cand:lower()]
            break
          end
        end
      end
      if not family then
        for _, name in ipairs(installed) do
          local lc = name:lower()
          if lc:find("mono", 1, true) or lc:find("code", 1, true) or lc:find("nerd", 1, true) or lc:find(" nf", 1, true) then
            family = name
            break
          end
        end
      end
    elseif is_win then
      -- Unverified list on Windows: Consolas ships with every Windows install.
      family = "Consolas"
    end
    if not family then
      -- Leave the GUI default font alone instead of passing a missing family.
      return
    end

    local font_str = family .. ":h" .. tostring(ed.size or "11.5")
    if ed.bold == true or ed.weight == "bold" then
      font_str = font_str .. ":b"
    elseif type(ed.weight) == "string" and ed.weight ~= "" and ed.weight ~= "regular" then
      local wmap = { light = 50, medium = 100, semibold = 180, demibold = 180 }
      local w = wmap[ed.weight]
      if w then
        font_str = font_str .. ":weight=" .. w
      end
    end
    vim.o.guifont = font_str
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
-- Skip Neovim's built-in runtime/plugin/*.{vim,lua} & startup pack scan (~34ms saved);
-- essential built-ins (autoread, editorconfig, matchparen) are loaded lazily after first paint.
vim.go.loadplugins = false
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
vim.g.loaded_zip = 1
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

-- Silence deprecation warning for vim.tbl_flatten across all plugins without
-- eagerly requiring vim.iter (~12-15ms saved on every cold boot).
vim.tbl_flatten = function(t)
  local ok_iter, iter = pcall(require, "vim.iter")
  if ok_iter and iter then
    return iter(t):flatten(math.huge):totable()
  end
  local out = {}
  local function flat(tbl)
    for _, v in ipairs(tbl) do
      if type(v) == "table" then
        flat(v)
      else
        out[#out + 1] = v
      end
    end
  end
  flat(t)
  return out
end

-- Ensure Treesitter queries runtime is always available in runtimepath
local ts_queries_dir = minimal_site .. "/pack/plugins/opt/nvim-treesitter/runtime"
if is_dir_fast(ts_queries_dir) and not opt_has_path(vim.o.runtimepath, ts_queries_dir) then
  vim.opt.runtimepath:append(ts_queries_dir)
end

-- Lazily load the few useful built-in Neovim runtime plugins after first paint
vim.schedule(function()
  vim.defer_fn(function()
    local rt = vim.env.VIMRUNTIME
    if not rt or rt == "" then return end
    for _, rel in ipairs({
      "plugin/autoread.lua",
      "plugin/editorconfig.lua",
      "plugin/matchparen.lua",
      "plugin/shada.lua",
    }) do
      local fp = rt .. "/" .. rel
      if (vim.uv or vim.loop).fs_stat(fp) then
        pcall(vim.cmd.source, fp)
      end
    end
  end, 30)
end)

-- Load the main config. On interactive clean launches with no file args
-- (not reload / not crash recovery), render the themed Homescreen FIRST
-- (~35-50ms) and load minimal_core/runtime/session on the very next tick.
local _load_core_now = function()
  local _ok_core, _err_core = pcall(require, "minimal_core")
  if not _ok_core then
    local _state_dir = vim.fn.stdpath("state")
    pcall(vim.fn.mkdir, _state_dir, "p")
    local _log = io.open(_state_dir .. "/startup_error.log", "a")
    if _log then
      _log:write(os.date("%Y-%m-%d %H:%M:%S") .. " init.lua: " .. tostring(_err_core) .. "\n")
      _log:close()
    end
    pcall(function()
      vim.o.number = true
      vim.o.ruler = true
      vim.o.showcmd = true
      vim.o.termguicolors = true
      vim.o.laststatus = 2
      vim.o.mouse = "a"
    end)
    vim.schedule(function()
      pcall(vim.notify, "Minimal failed to load its config (see :MinimalLogs and startup_error.log): " .. tostring(_err_core), vim.log.levels.ERROR)
    end)
  end
  return _ok_core
end

local _fast_home_boot = false
do
  local is_interactive = (#vim.api.nvim_list_uis() > 0) or (vim.g._minimal_force_fast_boot == true)
  local real_argc = 0
  for _, a in ipairs(vim.fn.argv()) do
    if a ~= "-p" then real_argc = real_argc + 1 end
  end
  local sd = vim.fn.stdpath("state")
  local has_reload = (vim.fn.filereadable(sd .. "/minimal_reload_pending") == 1)
  local has_crash = (vim.fn.filereadable(sd .. "/minimal_crash_flag") == 1)
  if is_interactive and real_argc == 0 and not has_reload and not has_crash then
    _fast_home_boot = true
    pcall(function()
      vim.o.termguicolors = true
      vim.o.cmdheight = 0
      vim.o.showmode = false
      vim.o.ruler = false
      vim.o.laststatus = 0
      vim.o.showtabline = 0
      vim.opt.fillchars = { eob = " ", stl = " ", stlnc = " ", vert = "│", horiz = "─" }
      local active_id = "cosmos"
      local tf = io.open(sd .. "/active_theme.txt", "r")
      if tf then
        local raw = tf:read("*l")
        tf:close()
        if raw and raw:match("%S") then active_id = vim.trim(raw) end
      end
      local light_themes = { daylight = true, mint_breeze = true, noctis_lux = true }
      vim.o.background = light_themes[active_id] and "light" or "dark"
      pcall(vim.cmd, "colorscheme " .. active_id)
      local ok_hs, hs = pcall(require, "minimal_homescreen")
      if ok_hs and hs and hs.open_homescreen then
        hs.open_homescreen()
      end
    end)
    vim.schedule(function()
      if _load_core_now() then
        pcall(function() require("minimal_runtime").boot_after_paint() end)
        pcall(function()
          local ok_s, sess = pcall(require, "minimal_session")
          if ok_s and type(sess) == "table" and sess.start_after_fast_boot then
            sess.start_after_fast_boot()
          end
        end)
        pcall(function()
          local ok_p, pill = pcall(require, "minimal_pill")
          if ok_p and pill and pill.refresh then pill.refresh() end
        end)
      end
    end)
  end
end

if not _fast_home_boot then
  _load_core_now()
end
pcall(require, "minimal_bootstrap")
