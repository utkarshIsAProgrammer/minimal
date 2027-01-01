-- =============================================================================
-- MINIMAL CODE EDITOR - LAZY LSP, TREESITTER, COMPLETION & FORMATTER ENGINE
-- =============================================================================
local M = {}
if _G._minimal_lsp_loaded then return M end
_G._minimal_lsp_loaded = true
local _minimal_lsp_loaded = true

local prefs = require("minimal_prefs")
local ui_state = require("minimal_ui_state")
local diagnostics = require("minimal_diagnostics")
local themes = require("minimal_themes")
local folding = require("minimal_folding")
local core_utils = require("minimal_core_utils")

local packadd_safe = core_utils.packadd_safe
local safe_autocmd = core_utils.safe_autocmd
local ensure_code_spell = ui_state.ensure_code_spell
local prose_spell_fts = {}
for _, _f in ipairs(_G._prose_spell_fts or core_utils._prose_spell_fts or { "markdown", "text", "gitcommit", "rst", "tex", "plaintex", "org", "asciidoc" }) do prose_spell_fts[_f] = true end

-- Lazy require to avoid circular dependency (chrome -> lsp -> chrome)
local function get_chrome() return require("minimal_chrome") end

-- 4. Syntax Highlighting & Full Dev Stack Language Support (immediate so files never flash uncolored)
vim.cmd("filetype plugin indent on")
pcall(vim.cmd, "syntax enable")

vim.filetype.add({
  extension = {
    redis = "conf",
    env = "sh",
    conf = "conf",
    md = "markdown",
    mdx = "markdown",
    markdown = "markdown",
    svelte = "svelte",
    vue = "vue",
    jsx = "javascriptreact",
    tsx = "typescriptreact",
    gradle = "groovy",
    properties = "jproperties",
    jsonl = "json",
    geojson = "json",
    json5 = "jsonc",
    avsc = "json",
    mongodb = "javascript",
    pgsql = "sql",
    psql = "sql",
    hcl = "hcl",
    tf = "terraform",
    tfvars = "terraform",
    proto = "proto",
    prisma = "prisma",
    astro = "astro",
    gleam = "gleam",
    wgsl = "wgsl",
    glsl = "glsl",
    vert = "glsl",
    frag = "glsl",
    comp = "glsl",
    razor = "razor",
    cshtml = "razor",
    v = "v",
    typ = "typst",
  },
  filename = {
    ["docker-compose.yml"] = "yaml.docker-compose",
    ["docker-compose.yaml"] = "yaml.docker-compose",
    ["compose.yml"] = "yaml.docker-compose",
    ["compose.yaml"] = "yaml.docker-compose",
    ["Dockerfile"] = "dockerfile",
    [".env"] = "sh",
    [".env.local"] = "sh",
    [".env.development"] = "sh",
    [".env.production"] = "sh",
    ["tailwind.config.js"] = "javascript",
    ["tailwind.config.ts"] = "typescript",
    ["tailwind.config.mjs"] = "javascript",
    ["tsconfig.json"] = "jsonc",
    ["jsconfig.json"] = "jsonc",
    ["Cargo.lock"] = "toml",
    [".prettierrc"] = "json",
    [".eslintrc"] = "json",
    ["mvnw"] = "sh",
    ["gradlew"] = "sh",
    ["mongod.conf"] = "yaml",
    ["mongodb.conf"] = "yaml",
    ["postgresql.conf"] = "conf",
    ["pg_hba.conf"] = "conf",
    ["pg_service.conf"] = "conf",
    [".pgpass"] = "conf",
    ["redis.conf"] = "conf",
    ["sentinel.conf"] = "conf",
    ["valkey.conf"] = "conf",
    ["rabbitmq.conf"] = "conf",
    ["advanced.config"] = "erlang",
    ["enabled_plugins"] = "erlang",
    ["definitions.json"] = "json",
    ["server.properties"] = "jproperties",
    ["consumer.properties"] = "jproperties",
    ["producer.properties"] = "jproperties",
    ["kraft.properties"] = "jproperties",
    ["Chart.yaml"] = "yaml",
    ["Chart.lock"] = "yaml",
    ["kustomization.yaml"] = "yaml",
    ["kustomization.yml"] = "yaml",
    ["helmfile.yaml"] = "yaml",
    ["helmfile.yml"] = "yaml",
    ["skaffold.yaml"] = "yaml",
  },
  pattern = {
    [".*%.env%..*"] = "sh",
    ["tsconfig%..*%.json"] = "jsonc",
    ["docker%-compose%..*%.ya?ml"] = "yaml.docker-compose",
    ["compose%..*%.ya?ml"] = "yaml.docker-compose",
    [".*connect%-[^/]+%.properties"] = "jproperties",
    [".*/templates/.*%.ya?ml"] = function(path)
      if vim.fs.find("Chart.yaml", { path = path, upward = true })[1] then
        return "helm"
      end
      return "yaml"
    end,
    [".*/templates/.*%.tpl"] = function(path)
      if vim.fs.find("Chart.yaml", { path = path, upward = true })[1] then
        return "helm"
      end
    end,
    [".*values.*%.ya?ml"] = function(path)
      if vim.fs.find("Chart.yaml", { path = path, upward = true })[1] then
        return "yaml.helm-values"
      end
      return "yaml"
    end,
    [".*%.k8s%.ya?ml"] = "yaml",
  },
})

local ts_configured = false
local ts_install_attempted = {}
local function ensure_treesitter_configured()
  packadd_safe("nvim-treesitter")
  if ts_configured then return true end
  local ok_ts, ts = pcall(require, "nvim-treesitter")
  if not ok_ts then return false end
  ts_configured = true
  local minimal_site = vim.fn.stdpath("data") .. "/site"
  if vim.fn.isdirectory(minimal_site) ~= 1 then
    local mr = vim.env.MINIMAL_ROOT
    if mr and mr ~= "" and vim.fn.isdirectory(mr .. "/site") == 1 then
      minimal_site = mr .. "/site"
    else
      local legacy = vim.fn.expand("~/.local/share/minimal/site")
      if vim.fn.isdirectory(legacy) == 1 then minimal_site = legacy end
    end
  end
  if vim.fn.isdirectory(minimal_site) == 1 then
    pcall(ts.setup, { install_dir = minimal_site })
  else
    pcall(ts.setup)
  end
  return true
end

local ts_parser_cache = {}
local function has_ts_parser(ft)
  local lang = vim.treesitter.language.get_lang(ft) or ft
  local cached = ts_parser_cache[lang]
  if cached ~= nil then return cached end
  local ext = (vim.fn.has("win32") == 1) and "dll" or "so"
  cached = #vim.api.nvim_get_runtime_file("parser/" .. lang .. "." .. ext, false) > 0
  ts_parser_cache[lang] = cached
  return cached
end

-- nvim-treesitter is pre-configured during boot; start highlighting immediately
local function start_treesitter_sync(b)
  if vim.g.minimal_no_ts then return false end
  if not b or not vim.api.nvim_buf_is_valid(b) or not vim.api.nvim_buf_is_loaded(b) then
    return false
  end
  local ft = vim.bo[b].filetype
  if ft == "" or ft == "NvimTree" or ft == "minimal_home" or vim.bo[b].buftype ~= "" then
    return false
  end
  if vim.b[b].minimal_large_file then return false end
  local name = vim.api.nvim_buf_get_name(b)
  if name ~= "" then
    local st = (vim.uv or vim.loop).fs_stat(name)
    if st and st.size > 0 then
      local mb = math.max(0.25, tonumber((prefs.prefs and prefs.prefs.largeFileLimitMB) or 1.5) or 1.5)
      local limit_bytes = math.floor(mb * 1024 * 1024)
      if st.size > limit_bytes then
        vim.b[b].minimal_large_file = true
        return false
      end
    end
  end
  if has_ts_parser(ft) then
    local started = pcall(vim.treesitter.start, b)
    if started then
      if _G.apply_spell_highlights then pcall(_G.apply_spell_highlights) end
      return true
    end
  end
  return false
end

local function has_c_toolchain()
  for _, cc in ipairs({ "zig", "gcc", "clang", "cc", "cl" }) do
    if vim.fn.executable(cc) == 1 then return true end
  end
  return false
end

local ts_cli_ok = nil
local function has_working_ts_cli()
  if ts_cli_ok ~= nil then return ts_cli_ok end
  ts_cli_ok = false
  if vim.fn.executable("tree-sitter") ~= 1 then return false end
  local ok, res = pcall(function()
    if type(vim.system) ~= "function" then
      vim.fn.system({ "tree-sitter", "--version" })
      return vim.v.shell_error == 0
    end
    local out = vim.system({ "tree-sitter", "--version" }, { text = true }):wait(3000)
    return out ~= nil and out.code == 0
  end)
  ts_cli_ok = ok and res == true
  return ts_cli_ok
end

local function maybe_install_treesitter_parser(ft)
  if not ft or ft == "" then return end
  if not has_working_ts_cli() then return end
  -- nvim-treesitter ships parser sources only. Without a C toolchain the build
  -- always fails, and each attempt clones a repo and stalls the editor, so skip.
  if not has_c_toolchain() then return end
  local lang = vim.treesitter.language.get_lang(ft) or ft
  if not lang or lang == "" or ts_install_attempted[lang] then return end
  ts_install_attempted[lang] = true

  local parser_ext = (vim.fn.has("win32") == 1) and ".dll" or ".so"
  if #vim.api.nvim_get_runtime_file("parser/" .. lang .. parser_ext, false) > 0 then
    return
  end

  local ok_parsers, parsers = pcall(require, "nvim-treesitter.parsers")
  if not ok_parsers or not parsers[lang] then return end

  local ok_ts, ts = pcall(require, "nvim-treesitter")
  if not ok_ts or type(ts.install) ~= "function" then return end

  local ok_task, task = pcall(ts.install, { lang }, { force = true })
  if ok_task and task and type(task.await) == "function" then
    task:await(function()
      vim.schedule(function()
        for _, buf in ipairs(vim.api.nvim_list_bufs()) do
          if vim.api.nvim_buf_is_valid(buf) and vim.api.nvim_buf_is_loaded(buf) then
            local bft = vim.bo[buf].filetype
            local blang = vim.treesitter.language.get_lang(bft) or bft
            if blang == lang then
              pcall(vim.treesitter.start, buf, lang)
              ensure_code_spell(buf, vim.fn.bufwinid(buf))
            end
          end
        end
      end)
    end)
  end
end

safe_autocmd("FileType", {
  pattern = "*",
  callback = function(args)
    local b = args.buf
    local ft = vim.bo[b].filetype
    if ft == "NvimTree" or ft == "minimal_home" or vim.bo[b].buftype ~= "" then return end
    if vim.b[b].minimal_large_file then return end
    -- Start Tree-sitter synchronously so the very first painted frame uses the full theme palette
    local started = start_treesitter_sync(b)
    vim.schedule(function()
      if not vim.api.nvim_buf_is_valid(b) then return end
      if not started and vim.v.vim_did_enter ~= 0 then
        maybe_install_treesitter_parser(ft)
      end
      ensure_code_spell(b, vim.fn.bufwinid(b))
    end)
  end,
})

vim.api.nvim_create_user_command("TSInstallLang", function(opts)
  local langs = vim.split(vim.trim(opts.args or ""), "%s+", { trimempty = true })
  if #langs == 0 then
    vim.notify("Usage: :TSInstallLang <lang> [lang2 ...]", vim.log.levels.INFO)
    return
  end
  if not ensure_treesitter_configured() then
    vim.notify("nvim-treesitter is not available", vim.log.levels.ERROR)
    return
  end
  if vim.fn.executable("tree-sitter") ~= 1 then
    vim.notify("Need tree-sitter CLI", vim.log.levels.WARN)
    return
  end
  if not has_working_ts_cli() then
    vim.notify("tree-sitter CLI cannot run (missing binary). Reinstall tree-sitter-cli.", vim.log.levels.WARN)
    return
  end
  if not has_c_toolchain() then
    vim.notify("Need a C compiler for Tree-sitter", vim.log.levels.WARN)
    return
  end
  local ok_ts, ts = pcall(require, "nvim-treesitter")
  if ok_ts and type(ts.install) == "function" then
    vim.notify("Installing Tree-sitter parser(s): " .. table.concat(langs, ", "), vim.log.levels.INFO)
    local task = ts.install(langs, { summary = true })
    if task and type(task.await) == "function" then
      task:await(function(err)
        vim.schedule(function()
          if err then
            vim.notify("Tree-sitter install error: " .. tostring(err), vim.log.levels.ERROR)
          else
            vim.notify("Tree-sitter parser(s) ready: " .. table.concat(langs, ", "), vim.log.levels.INFO)
            for _, buf in ipairs(vim.api.nvim_list_bufs()) do
              if vim.api.nvim_buf_is_valid(buf) and vim.api.nvim_buf_is_loaded(buf) and vim.bo[buf].buftype == "" then
                pcall(vim.treesitter.start, buf)
                ensure_code_spell(buf, vim.fn.bufwinid(buf))
              end
            end
          end
        end)
      end)
    end
  end
end, { nargs = "+", desc = "Install Tree-sitter parser(s) for language(s)" })

-- Visual Color Highlighting & Color Decorators (lazy-loaded on first editable file buffer)
local _colorizer_loaded = false
local function ensure_colorizer()
  if _colorizer_loaded then return end
  _colorizer_loaded = true
  packadd_safe("nvim-colorizer.lua")
  local ok_colorizer, colorizer = pcall(require, "colorizer")
  if ok_colorizer then
    colorizer.setup({
      "*",
      "!NvimTree",
      "!minimal_home",
      css = { rgb_fn = true, hsl_fn = true, css = true, css_fn = true },
      html = { names = false },
      javascript = { rgb_fn = true, hsl_fn = true },
      typescript = { rgb_fn = true, hsl_fn = true },
      javascriptreact = { rgb_fn = true, hsl_fn = true },
      typescriptreact = { rgb_fn = true, hsl_fn = true },
      svelte = { rgb_fn = true, hsl_fn = true },
      vue = { rgb_fn = true, hsl_fn = true },
    })
  end
end
safe_autocmd({ "BufReadPost", "BufNewFile" }, {
  once = true,
  callback = function(ev)
    local b = ev.buf
    if b and vim.api.nvim_buf_is_valid(b) and vim.bo[b].buftype == "" and vim.bo[b].filetype ~= "minimal_home" then
      vim.schedule(ensure_colorizer)
    end
  end,
})


-- 6. Diagnostics, Clean Gutter & Inline / Multiline Hints
if diagnostics.apply_config then
  diagnostics.apply_config()
end

-- Guard diagnostic handlers against out-of-bounds line numbers (e.g. stale diagnostics on buffer switch)
for _, handler_name in ipairs({ "underline", "virtual_text", "signs" }) do
  local handler = vim.diagnostic.handlers[handler_name]
  if handler and handler.show then
    local orig_show = handler.show
    handler.show = function(namespace, bufnr, diagnostics, opts)
      bufnr = (bufnr == 0 or not bufnr) and vim.api.nvim_get_current_buf() or bufnr
      if not bufnr or not vim.api.nvim_buf_is_valid(bufnr) or not vim.api.nvim_buf_is_loaded(bufnr) then
        return
      end
      local line_count = vim.api.nvim_buf_line_count(bufnr)
      local safe_diags = {}
      for _, d in ipairs(diagnostics or {}) do
        if d and d.lnum and d.lnum >= 0 and d.lnum < line_count then
          if d.end_lnum and d.end_lnum >= line_count then
            local copy = vim.tbl_extend("force", {}, d)
            copy.end_lnum = line_count - 1
            table.insert(safe_diags, copy)
          else
            table.insert(safe_diags, d)
          end
        end
      end
      pcall(orig_show, namespace, bufnr, safe_diags, opts)
    end
  end
  if handler and handler.hide then
    local orig_hide = handler.hide
    handler.hide = function(namespace, bufnr)
      pcall(orig_hide, namespace, bufnr)
    end
  end
end

-- Subtle fg-only diagnostic virtual text & virtual lines (respecting light/dark themes)
if vim.o.background ~= "light" then
  vim.api.nvim_set_hl(0, "DiagnosticVirtualTextError", { fg = "#e06c75", bg = "NONE" })
  vim.api.nvim_set_hl(0, "DiagnosticVirtualTextWarn", { fg = "#e5c07b", bg = "NONE" })
  vim.api.nvim_set_hl(0, "DiagnosticVirtualTextInfo", { fg = "#61afef", bg = "NONE" })
  vim.api.nvim_set_hl(0, "DiagnosticVirtualTextHint", { fg = "#5c6370", bg = "NONE" })

  vim.api.nvim_set_hl(0, "DiagnosticVirtualLinesError", { link = "DiagnosticError" })
  vim.api.nvim_set_hl(0, "DiagnosticVirtualLinesWarn", { link = "DiagnosticWarn" })
  vim.api.nvim_set_hl(0, "DiagnosticVirtualLinesInfo", { link = "DiagnosticInfo" })
  vim.api.nvim_set_hl(0, "DiagnosticVirtualLinesHint", { link = "DiagnosticHint" })

  vim.api.nvim_set_hl(0, "DiagnosticSignError", { fg = "#f38ba8", bold = true })
  vim.api.nvim_set_hl(0, "DiagnosticSignWarn", { fg = "#fab387", bold = true })
  vim.api.nvim_set_hl(0, "DiagnosticSignInfo", { fg = "#89dceb" })
  vim.api.nvim_set_hl(0, "DiagnosticSignHint", { fg = "#a6e3a1" })

  vim.api.nvim_set_hl(0, "DiagnosticUnderlineError", { undercurl = true, sp = "#f38ba8" })
  vim.api.nvim_set_hl(0, "DiagnosticUnderlineWarn", { undercurl = true, sp = "#fab387" })
  vim.api.nvim_set_hl(0, "DiagnosticUnderlineInfo", { undercurl = true, sp = "#89dceb" })
  vim.api.nvim_set_hl(0, "DiagnosticUnderlineHint", { undercurl = true, sp = "#a6e3a1" })
else
  vim.api.nvim_set_hl(0, "DiagnosticVirtualLinesError", { fg = "#b42334", bg = "NONE" })
  vim.api.nvim_set_hl(0, "DiagnosticVirtualLinesWarn", { fg = "#8a5a00", bg = "NONE" })
  vim.api.nvim_set_hl(0, "DiagnosticVirtualLinesInfo", { fg = "#1e5bb8", bg = "NONE" })
  vim.api.nvim_set_hl(0, "DiagnosticVirtualLinesHint", { fg = "#0f7b7a", bg = "NONE" })
end

-- 7 & 8. Deferred Setup for Auto-Pairs, Snippets & Completions (after first paint)
local ok_autopairs, autopairs = false, nil
local ok_luasnip, luasnip = false, nil

-- 9. Emmet Configuration (VS Code-Style HTML/CSS Expansion including '!')
vim.g.user_emmet_mode = "a"
vim.g.user_emmet_leader_key = "<C-y>"
vim.g.user_emmet_install_global = 0

local function move_cursor_inside_empty_quotes(prefer_before)
  local win = vim.api.nvim_get_current_win()
  if not vim.api.nvim_win_is_valid(win) then return end
  local cur = vim.api.nvim_win_get_cursor(win)
  local row, col0 = cur[1], cur[2]
  local line = vim.api.nvim_buf_get_lines(0, row - 1, row, false)[1] or ""
  if col0 >= 2 and line:sub(col0 - 1, col0) == '""' then
    vim.api.nvim_win_set_cursor(win, { row, col0 - 1 })
    return true
  elseif col0 >= 3 and line:sub(col0 - 2, col0) == '"")' then
    vim.api.nvim_win_set_cursor(win, { row, col0 - 2 })
    return true
  elseif prefer_before then
    local q = line:find('""', math.max(1, col0), true) or line:find('""', 1, true)
    if q then
      vim.api.nvim_win_set_cursor(win, { row, q })
      return true
    end
  end
  return false
end

M.move_cursor_inside_empty_quotes = move_cursor_inside_empty_quotes

local emmet_fts = {
  html = true, htmldjango = true, css = true, scss = true, less = true,
  javascriptreact = true, typescriptreact = true, vue = true,
  svelte = true, astro = true, php = true, xml = true,
  heex = true, eelixir = true, blade = true, razor = true,
  eruby = true, templ = true, njk = true, jinja = true,
}

local emmet_common_tags = {
  ["!"] = true, div = true, span = true, p = true, a = true, ul = true, ol = true, li = true,
  h1 = true, h2 = true, h3 = true, h4 = true, h5 = true, h6 = true,
  section = true, header = true, footer = true, main = true, nav = true, article = true,
  aside = true, form = true, input = true, button = true, label = true, select = true,
  option = true, textarea = true, img = true, video = true, audio = true, table = true,
  tr = true, td = true, th = true, script = true, style = true, link = true, meta = true,
  df = true, fdc = true, jcc = true, aic = true, m0 = true, p0 = true, bgc = true,
}

local function try_emmet_expand()
  local ft = vim.bo.filetype
  if emmet_fts[ft] then
    local ok, is_exp = pcall(vim.fn["emmet#isExpandable"])
    if ok and is_exp == 1 then
      local ok2, _ = pcall(vim.fn["emmet#expandAbbr"], 0, "")
      if ok2 then
        move_cursor_inside_empty_quotes(true)
        return true
      end
    end
  end
  return false
end

-- 10. Native LSP Setup (Auto-Imports & Diagnostics for all Languages - deferred for fast cold boot)
local _lsp_avail_cache = {}
local function is_lsp_available(bin, allow_local_node)
  local cwd_key = ""
  if allow_local_node then
    cwd_key = (core_utils.safe_getcwd and core_utils.safe_getcwd()) or vim.fn.getcwd()
  end
  local ck = (allow_local_node and "L" or "P") .. "|" .. cwd_key .. "|" .. bin
  local hit = _lsp_avail_cache[ck]
  if hit ~= nil then return hit end
  local result = false
  if vim.fn.executable(bin) == 1 then
    result = true
  elseif allow_local_node then
    local uv = vim.uv or vim.loop
    local search_paths = { cwd_key }
    local first_arg = vim.fn.argv(0)
    if type(first_arg) == "string" and first_arg ~= "" then
      table.insert(search_paths, vim.fn.fnamemodify(first_arg, ":p"))
    end
    for _, pth in ipairs(search_paths) do
      local bin_rel = (vim.fn.has("win32") == 1) and ("node_modules/.bin/" .. bin .. ".cmd") or ("node_modules/.bin/" .. bin)
      local local_bin = vim.fs.find(bin_rel, { path = pth, upward = true })[1]
      if not local_bin and vim.fn.has("win32") == 1 then
        local_bin = vim.fs.find("node_modules/.bin/" .. bin, { path = pth, upward = true })[1]
      end
      if local_bin and uv.fs_stat(local_bin) then
        result = true
        break
      end
    end
  end
  if #_lsp_avail_cache > 512 then _lsp_avail_cache = {} end
  _lsp_avail_cache[ck] = result
  return result
end

local lsp_setup_done = false
local function setup_lsp()
  if lsp_setup_done then return end
  lsp_setup_done = true
  packadd_safe("nvim-lspconfig")

  -- Suppress noisy "command not supported" LSP errors (e.g. cssls code actions)
  if not vim.g._minimal_lsp_exec_cmd_wrapped then
    vim.g._minimal_lsp_exec_cmd_wrapped = true
    local orig_exec_cmd = vim.lsp.handlers["workspace/executeCommand"]
    vim.lsp.handlers["workspace/executeCommand"] = function(err, result, ctx, config)
      if err then
        local msg = (type(err) == "table" and (err.message or err.data or "")) or tostring(err)
        if type(msg) == "string" and msg:lower():find("not support") and msg:lower():find("command") then
          return
        end
      end
      if orig_exec_cmd then
        return orig_exec_cmd(err, result, ctx, config)
      end
    end
  end

  -- Suppress benign cancelled-request LSP errors (e.g. gopls returning
  -- "context canceled" for stale textDocument/inlayHint requests during typing
  -- or initial workspace load; Neovim's default handler only ignores ContentModified).
  if not vim.g._minimal_lsp_cancel_wrapped then
    vim.g._minimal_lsp_cancel_wrapped = true
    local codes = vim.lsp.protocol.ErrorCodes or {}
    local cancel_codes = {
      [codes.RequestCancelled or -32800] = true,
      [codes.ContentModified or -32801] = true,
      [codes.ServerCancelled or -32802] = true,
    }
    local function is_cancelled_lsp_err(err)
      if not err then return false end
      if type(err) == "table" and err.code and cancel_codes[err.code] then
        return true
      end
      local msg = (type(err) == "table" and (err.message or err.data or "")) or tostring(err)
      if type(msg) == "string" then
        local lower = msg:lower()
        if
          lower:find("context canceled", 1, true)
          or lower:find("request canceled", 1, true)
          or lower:find("request cancelled", 1, true)
        then
          return true
        end
      end
      return false
    end
    for _, method in ipairs({
      "textDocument/inlayHint",
      "workspace/inlayHint/refresh",
      "textDocument/documentHighlight",
      "textDocument/diagnostic",
      "textDocument/completion",
      "textDocument/hover",
      "textDocument/signatureHelp",
    }) do
      local orig_h = vim.lsp.handlers[method]
      if orig_h then
        vim.lsp.handlers[method] = function(err, result, ctx, config)
          if is_cancelled_lsp_err(err) then
            if method == "workspace/inlayHint/refresh" then
              return vim.NIL
            end
            return
          end
          return orig_h(err, result, ctx, config)
        end
      end
    end
  end

  local lsp_capabilities = vim.lsp.protocol.make_client_capabilities()
  lsp_capabilities.textDocument = lsp_capabilities.textDocument or {}
  lsp_capabilities.textDocument.completion = vim.tbl_deep_extend("force", lsp_capabilities.textDocument.completion or {}, {
    contextSupport = true,
    insertTextMode = 1,
    completionList = {
      itemDefaults = {
        "commitCharacters",
        "editRange",
        "insertTextFormat",
        "insertTextMode",
        "data",
      },
    },
    completionItem = {
      snippetSupport = true,
      commitCharactersSupport = true,
      deprecatedSupport = true,
      preselectSupport = true,
      tagSupport = { valueSet = { 1 } },
      insertReplaceSupport = true,
      resolveSupport = {
        properties = {
          "documentation",
          "detail",
          "additionalTextEdits",
          "insertTextFormat",
          "insertTextMode",
          "command",
        },
      },
      insertTextModeSupport = { valueSet = { 1, 2 } },
      labelDetailsSupport = true,
    },
  })
  lsp_capabilities.workspace = lsp_capabilities.workspace or {}
  lsp_capabilities.workspace.didChangeWatchedFiles = { dynamicRegistration = true }

  -- nvim-cmp is the completion engine shipped by Minimal. Advertise its
  -- completion capabilities to LSP servers so they return rich completion
  -- items, including snippets and import edits.
  packadd_safe("cmp-nvim-lsp")
  local ok_cmp_lsp, cmp_lsp = pcall(require, "cmp_nvim_lsp")
  if ok_cmp_lsp and cmp_lsp.default_capabilities then
    lsp_capabilities = cmp_lsp.default_capabilities(lsp_capabilities)
  end

  vim.lsp.config["pyright"] = {
    capabilities = lsp_capabilities,
    settings = {
      python = {
        analysis = {
          autoImportCompletions = true,
          autoSearchPaths = true,
          diagnosticMode = "openFilesOnly",
          useLibraryCodeForTypes = true,
        },
      },
    },
  }

  local ts_server_path = nil
  local home_ts = vim.fn.expand("~")
  local ts_cands = {
    "/usr/lib/node_modules/typescript/lib/tsserver.js",
    "/usr/local/lib/node_modules/typescript/lib/tsserver.js",
    home_ts .. "/.npm-global/lib/node_modules/typescript/lib/tsserver.js",
    home_ts .. "/.local/lib/node_modules/typescript/lib/tsserver.js",
    vim.fn.stdpath("data") .. "/lsp/node_modules/typescript/lib/tsserver.js",
    home_ts .. "/.local/share/minimal/lsp/node_modules/typescript/lib/tsserver.js",
  }
  local mr_ts = vim.env.MINIMAL_ROOT
  if mr_ts and mr_ts ~= "" then
    table.insert(ts_cands, 1, mr_ts .. "/lsp/node_modules/typescript/lib/tsserver.js")
  end
  if vim.fn.has("win32") == 1 then
    local appdata = vim.env.APPDATA
    if appdata and appdata ~= "" then
      table.insert(ts_cands, 1, appdata .. "\\npm\\node_modules\\typescript\\lib\\tsserver.js")
    end
    table.insert(ts_cands, vim.fn.stdpath("data") .. "\\lsp\\node_modules\\typescript\\lib\\tsserver.js")
  end
  for _, cand in ipairs(ts_cands) do
    if vim.fn.filereadable(cand) == 1 then
      ts_server_path = cand
      break
    end
  end

  local ts_prefs = {
    includeCompletionsForModuleExports = true,
    includeCompletionsForImportStatements = true,
    includePackageJsonAutoImports = "on",
    includeCompletionsWithSnippetText = true,
    includeCompletionsWithInsertText = true,
    includeAutomaticOptionalChainCompletions = true,
    importModuleSpecifierPreference = "shortest",
    importModuleSpecifierEnding = "auto",
  }

  vim.lsp.config["ts_ls"] = {
    capabilities = lsp_capabilities,
    init_options = {
      hostInfo = "neovim",
      preferences = ts_prefs,
      tsserver = ts_server_path and {
        path = ts_server_path,
      } or nil,
    },
    settings = {
      typescript = {
        suggest = {
          enabled = true,
          autoImports = true,
          completeFunctionCalls = true,
          includeCompletionsForImportStatements = true,
        },
        preferences = ts_prefs,
      },
      javascript = {
        suggest = {
          enabled = true,
          autoImports = true,
          completeFunctionCalls = true,
          includeCompletionsForImportStatements = true,
        },
        preferences = ts_prefs,
      },
    },
  }

  vim.lsp.config["gopls"] = {
    capabilities = lsp_capabilities,
    settings = {
      gopls = {
        completeUnimported = true,
        usePlaceholders = true,
        staticcheck = true,
        gofumpt = true,
        analyses = {
          unusedparams = true,
          shadow = true,
        },
      },
    },
  }

  vim.lsp.config("*", { capabilities = lsp_capabilities })

  vim.lsp.config["jdtls"] = {
    capabilities = lsp_capabilities,
    settings = {
      java = {
        autobuild = { enabled = true },
        signatureHelp = { enabled = true },
        completion = {
          guessMethodArguments = true,
          favoriteStaticMembers = {
            "org.junit.Assert.*",
            "org.junit.jupiter.api.Assertions.*",
            "java.util.Objects.requireNonNull",
            "java.util.Objects.requireNonNullElse",
          },
        },
        sources = {
          organizeImports = {
            starThreshold = 9999,
            staticStarThreshold = 9999,
          },
        },
        format = { enabled = true },
      },
    },
  }

  vim.lsp.config["ruff"] = {
    capabilities = lsp_capabilities,
    on_attach = function(client)
      -- Let pyright handle hover docs so Python developers don't see duplicate popups
      client.server_capabilities.hoverProvider = false
    end,
  }

  vim.lsp.config["lua_ls"] = {
    capabilities = lsp_capabilities,
    settings = {
      Lua = {
        runtime = { version = "LuaJIT" },
        diagnostics = { globals = { "vim" } },
        workspace = { checkThirdParty = false },
        telemetry = { enable = false },
      },
    },
  }

  vim.lsp.config["rust_analyzer"] = {
    capabilities = lsp_capabilities,
    settings = {
      ["rust-analyzer"] = {
        cargo = { allFeatures = true },
        check = { command = "clippy" },
        procMacro = { enable = true },
      },
    },
  }

  vim.lsp.config["yamlls"] = {
    capabilities = lsp_capabilities,
    settings = {
      redhat = { telemetry = { enabled = false } },
      yaml = {
        keyOrdering = false,
        validate = true,
        hover = true,
        completion = true,
        format = { enable = true },
        schemas = {
          ["https://raw.githubusercontent.com/yannh/kubernetes-json-schema/master/v1.31.0-standalone-strict/all.json"] = {
            "/*.k8s.yaml",
            "/*.k8s.yml",
            "/k8s/**/*.yaml",
            "/k8s/**/*.yml",
            "/kubernetes/**/*.yaml",
            "/kubernetes/**/*.yml",
            "/manifests/**/*.yaml",
            "/manifests/**/*.yml",
          },
          ["https://raw.githubusercontent.com/compose-spec/compose-spec/master/schema/compose-spec.json"] = {
            "/docker-compose*.yaml",
            "/docker-compose*.yml",
            "/compose*.yaml",
            "/compose*.yml",
          },
          ["https://json.schemastore.org/github-workflow.json"] = "/.github/workflows/*",
          ["https://json.schemastore.org/chart.json"] = "/Chart.yaml",
          ["https://json.schemastore.org/kustomization.json"] = "/kustomization.y*ml",
        },
      },
    },
  }

  vim.lsp.config["jsonls"] = {
    capabilities = lsp_capabilities,
    settings = {
      json = { validate = { enable = true } },
    },
  }

  vim.lsp.config["clangd"] = {
    capabilities = lsp_capabilities,
    filetypes = { "c", "cpp", "objc", "objcpp", "cuda" },
    root_markers = { ".clangd", ".clang-tidy", ".clang-format", "compile_commands.json", "compile_flags.txt", "configure.ac", ".git" },
    cmd = {
      "clangd",
      "--background-index",
      "--clang-tidy",
      "--header-insertion=iwyu",
      "--completion-style=detailed",
    },
  }
  vim.lsp.config["helm_ls"] = { capabilities = lsp_capabilities }
  vim.lsp.config["postgres_lsp"] = { capabilities = lsp_capabilities }
  vim.lsp.config["bashls"] = { capabilities = lsp_capabilities }
  vim.lsp.config["dockerls"] = { capabilities = lsp_capabilities }
  vim.lsp.config["html"] = { capabilities = lsp_capabilities }
  vim.lsp.config["cssls"] = { capabilities = lsp_capabilities }
  vim.lsp.config["svelte"] = { capabilities = lsp_capabilities }
  -- Tailwind must attach only inside a real project. With the default
  -- root markers it rooted at $HOME and scanned every CSS file under it
  -- (~800 MB, minutes of CPU), which made the app hang.
  vim.lsp.config["tailwindcss"] = {
    capabilities = lsp_capabilities,
    root_dir = function(bufnr, on_dir)
      local fname = vim.api.nvim_buf_get_name(bufnr)
      if fname == "" then return end
      local markers = vim.fs.find(
        { "tailwind.config.js", "tailwind.config.ts", "tailwind.config.mjs", "tailwind.config.cjs", "postcss.config.js", "package.json" },
        { path = vim.fs.dirname(fname), upward = true, stop = vim.fn.expand("~"), limit = 1 }
      )
      if markers[1] then on_dir(vim.fs.dirname(markers[1])) end
    end,
  }

  local lsp_servers = {
    -- JVM Languages
    { name = "jdtls", bin = "jdtls" },
    { name = "java_language_server", bin = "java-language-server" },
    { name = "kotlin_language_server", bin = "kotlin-language-server" },
    { name = "kotlin_lsp", bin = "intellij-server" },
    { name = "metals", bin = "metals" },
    { name = "groovyls", bin = "groovy-language-server" },
    { name = "clojure_lsp", bin = "clojure-lsp" },

    -- Systems & Compiled Languages
    { name = "clangd", bin = "clangd" },
    { name = "rust_analyzer", bin = "rust-analyzer" },
    { name = "gopls", bin = "gopls" },
    { name = "zls", bin = "zls" },
    { name = "csharp_ls", bin = "csharp-ls" },
    { name = "omnisharp", bin = "omnisharp" },
    { name = "fsautocomplete", bin = "fsautocomplete" },
    { name = "sourcekit", bin = "sourcekit-lsp" },
    { name = "dartls", bin = "dart" },
    { name = "nim_langserver", bin = "nimlangserver" },
    { name = "ols", bin = "ols" },
    { name = "v_analyzer", bin = "v-analyzer" },
    { name = "serve_d", bin = "serve-d" },
    { name = "fortls", bin = "fortls" },
    { name = "asm_lsp", bin = "asm-lsp" },

    -- Scripting & Dynamic Languages
    { name = "pyright", bin = "pyright-langserver" },
    { name = "basedpyright", bin = "basedpyright-langserver" },
    { name = "ruff", bin = "ruff" },
    { name = "ts_ls", bin = "typescript-language-server", local_bin = true },
    { name = "vtsls", bin = "vtsls", local_bin = true },
    { name = "eslint", bin = "vscode-eslint-language-server", local_bin = true },
    { name = "denols", bin = "deno" },
    { name = "lua_ls", bin = "lua-language-server" },
    { name = "ruby_lsp", bin = "ruby-lsp" },
    { name = "solargraph", bin = "solargraph" },
    { name = "intelephense", bin = "intelephense", local_bin = true },
    { name = "phpactor", bin = "phpactor" },
    { name = "perlnavigator", bin = "perlnavigator" },
    { name = "julials", bin = "julia" },
    { name = "r_language_server", bin = "R" },
    { name = "bashls", bin = "bash-language-server", local_bin = true },
    { name = "fish_lsp", bin = "fish-lsp" },
    { name = "powershell_es", bin = "pwsh" },
    { name = "awk_ls", bin = "awk-language-server" },

    -- Functional Languages
    { name = "hls", bin = "haskell-language-server-wrapper" },
    { name = "elixirls", bin = "elixir-ls" },
    { name = "erlangls", bin = "erlang_ls" },
    { name = "ocamllsp", bin = "ocamllsp" },
    { name = "gleam", bin = "gleam" },
    { name = "elmls", bin = "elm-language-server", local_bin = true },
    { name = "purescriptls", bin = "purescript-language-server", local_bin = true },

    -- Web, Templates & Styling
    { name = "html", bin = "vscode-html-language-server", local_bin = true },
    { name = "cssls", bin = "vscode-css-language-server", local_bin = true },
    { name = "tailwindcss", bin = "tailwindcss-language-server", local_bin = true },
    { name = "svelte", bin = "svelteserver", local_bin = true },
    { name = "vue_ls", bin = "vue-language-server", local_bin = true },
    { name = "astro", bin = "astro-ls", local_bin = true },
    { name = "prismals", bin = "prisma-language-server", local_bin = true },
    { name = "graphql", bin = "graphql-lsp", local_bin = true },
    { name = "emmet_language_server", bin = "emmet-language-server", local_bin = true },

    -- Data, Config, Docs & DevOps
    { name = "jsonls", bin = "vscode-json-language-server", local_bin = true },
    { name = "yamlls", bin = "yaml-language-server", local_bin = true },
    { name = "helm_ls", bin = "helm_ls" },
    { name = "taplo", bin = "taplo" },
    { name = "lemminx", bin = "lemminx" },
    { name = "postgres_lsp", bin = "postgres-language-server" },
    { name = "sqls", bin = "sqls" },
    { name = "sqlls", bin = "sql-language-server", local_bin = true },
    { name = "marksman", bin = "marksman" },
    { name = "texlab", bin = "texlab" },
    { name = "tinymist", bin = "tinymist" },
    { name = "dockerls", bin = "docker-langserver", local_bin = true },
    { name = "docker_compose_language_service", bin = "docker-compose-langserver", local_bin = true },
    { name = "terraformls", bin = "terraform-ls" },
    { name = "nil_ls", bin = "nil" },
    { name = "nixd", bin = "nixd" },
    { name = "neocmake", bin = "neocmakelsp" },
    { name = "cmake", bin = "cmake-language-server" },
    { name = "buf_ls", bin = "buf" },
    { name = "protols", bin = "protols" },
    { name = "solidity_ls_nomicfoundation", bin = "nomicfoundation-solidity-language-server", local_bin = true },
  }

  local enabled_lsp_servers = {}
  local enabled_lookup = {}
  -- Probe availability in ~8ms slices so opening the first file never stalls
  -- on up to 38 synchronous upward node_modules/.bin walks.
  local _probe_idx = 1
  local function probe_step()
    local deadline = vim.uv.now() + 8
    while _probe_idx <= #lsp_servers do
      local srv = lsp_servers[_probe_idx]
      _probe_idx = _probe_idx + 1
      if is_lsp_available(srv.bin, srv.local_bin) and not enabled_lookup[srv.name] then
        enabled_lookup[srv.name] = true
        table.insert(enabled_lsp_servers, srv.name)
      end
      if _probe_idx % 6 == 0 and vim.uv.now() >= deadline then
        vim.schedule(probe_step)
        return
      end
    end
    if #enabled_lsp_servers > 0 then
      local valid_servers = {}
      for _, srv_name in ipairs(enabled_lsp_servers) do
        local scfg = vim.lsp.config[srv_name]
        if scfg and (type(scfg.cmd) == "table" or type(scfg.cmd) == "function") then
          valid_servers[#valid_servers + 1] = srv_name
        end
      end
      if #valid_servers > 0 then
        pcall(vim.lsp.enable, valid_servers)
      end
      for _, b in ipairs(vim.api.nvim_list_bufs()) do
        if vim.api.nvim_buf_is_valid(b) and vim.api.nvim_buf_is_loaded(b) and vim.bo[b].buftype == "" and vim.bo[b].filetype ~= "" then
          vim.api.nvim_buf_call(b, function()
            pcall(vim.cmd, "doautocmd <nomodeline> FileType")
          end)
        end
      end
    end
  end

  vim.api.nvim_create_user_command("MinimalLangStatus", function()
    local buf = vim.api.nvim_get_current_buf()
    local ft = vim.bo[buf].filetype ~= "" and vim.bo[buf].filetype or "none"
    local clients = vim.lsp.get_clients({ bufnr = buf })
    local attached = {}
    for _, c in ipairs(clients) do
      table.insert(attached, c.name)
    end
    local ts_lang = vim.treesitter.language.get_lang(ft) or ft
    local parser_ext = (vim.fn.has("win32") == 1) and ".dll" or ".so"
    local ts_ok = #vim.api.nvim_get_runtime_file("parser/" .. ts_lang .. parser_ext, false) > 0
    local msg = string.format(
      "Filetype: %s | Tree-sitter (%s): %s | Buffer LSP: %s | Enabled LSPs: %d",
      ft,
      ts_lang,
      ts_ok and "active" or "not installed",
      #attached > 0 and table.concat(attached, ", ") or "none",
      #enabled_lsp_servers
    )
    vim.notify(msg, vim.log.levels.INFO)
  end, { desc = "Show language, Tree-sitter, and LSP status" })

  vim.api.nvim_create_user_command("MinimalDevStack", function()
    local stacks = {
      { label = "Java", bins = { "java", "javac", "jdtls" } },
      { label = "Kotlin", bins = { "kotlin", "kotlin-language-server", "ktlint" } },
      { label = "Go", bins = { "go", "gopls", "goimports", "golangci-lint" } },
      { label = "JS/TS & BullMQ", bins = { "node", "typescript-language-server", "vscode-eslint-language-server", "prettier" } },
      { label = "Python", bins = { "python3", "pyright-langserver", "ruff" } },
      { label = "C / C++", bins = { "gcc", "g++", "clangd", "clang-format", "clang-tidy" } },
      { label = "Rust", bins = { "rustc", "cargo", "rust-analyzer", "rustfmt", "clippy" } },
      { label = "Ruby", bins = { "ruby", "ruby-lsp", "solargraph", "rubocop" } },
      { label = "Docker", bins = { "docker", "docker-langserver", "docker-compose-langserver", "hadolint" } },
      { label = "K8s & Helm", bins = { "yaml-language-server", "helm_ls", "kubectl" } },
      { label = "Postgres & SQL", bins = { "psql", "sqls", "sql-formatter", "postgres-language-server", "sqlfluff" } },
      { label = "Redis / Mongo / Cassandra", bins = { "redis-cli", "mongosh", "cqlsh" } },
    }
    local lines = { "Minimal Developer Stack Status:" }
    for _, st in ipairs(stacks) do
      local status_parts = {}
      for _, b in ipairs(st.bins) do
        local ok = is_lsp_available(b, true)
        table.insert(status_parts, (ok and "✔ " or "✖ ") .. b)
      end
      table.insert(lines, string.format("  %-15s %s", st.label .. ":", table.concat(status_parts, "  ")))
    end
    vim.notify(table.concat(lines, "\n"), vim.log.levels.INFO)
  end, { desc = "Check installed tools for Java, Go, JS/TS, Python, C++, Rust, K8s, and DBs" })

  probe_step()
end

-- Lazy LSP discovery: probe/enable servers only once a real file is open,
-- instead of on every startup. Defer so the first file paints before LSP work.
safe_autocmd({ "FileType", "BufEnter" }, {
  callback = function(ev)
    if lsp_setup_done then return end
    local b = ev.buf
    if not b or not vim.api.nvim_buf_is_valid(b) then return end
    if vim.bo[b].buftype ~= "" or vim.bo[b].filetype == "" then return end
    if vim.v.vim_did_enter == 0 then return end
    vim.defer_fn(setup_lsp, 40)
  end,
})

-- 11. Auto-Completions, Snippets, Auto-Pairs & Cross-File Classes (lazy-loaded on InsertEnter or 25ms after paint)
local completion_ready = false
local emmet_cmp_source_registered = false
local emmet_label_cache = {}
local emmet_cache_n = 0
local function ensure_completion_and_snippets()
  if completion_ready then return end
  completion_ready = true
  for _, p in ipairs({
    "nvim-autopairs", "LuaSnip", "friendly-snippets", "nvim-cmp",
    "cmp-nvim-lsp", "cmp-buffer", "cmp-path", "cmp_luasnip", "cmp-nvim-lua",
    "emmet-vim",
  }) do
    packadd_safe(p)
  end
  ok_autopairs, autopairs = pcall(require, "nvim-autopairs")
  ok_luasnip, luasnip = pcall(require, "luasnip")
  if ok_luasnip then
    pcall(function()
      luasnip.config.set_config({
        history = true,
        update_events = "InsertLeave",
        enable_autosnippets = true,
      })
    end)
    -- Defer friendly-snippets catalog indexing slightly so first InsertEnter never stalls.
    vim.defer_fn(function()
      pcall(function()
        local opt_fs = vim.fn.stdpath("data") .. "/site/pack/plugins/opt/friendly-snippets"
        local start_fs = vim.fn.stdpath("data") .. "/site/pack/plugins/start/friendly-snippets"
        local fs_path = (vim.fn.isdirectory(opt_fs) == 1) and opt_fs or start_fs
        if vim.fn.isdirectory(fs_path) == 1 then
          require("luasnip.loaders.from_vscode").lazy_load({ paths = { fs_path } })
        else
          pcall(function() require("luasnip.loaders.from_vscode").lazy_load() end)
        end
      end)
    end, 60)
    pcall(function()
      local s = luasnip.snippet
      local t = luasnip.text_node
      local i = luasnip.insert_node
      luasnip.add_snippets("markdown", {
        s("code", { t("```"), i(1, "python"), t({ "", "" }), i(2), t({ "", "```" }) }),
        s("todo", { t("- [ ] "), i(1, "Task description") }),
        s("table", {
          t("| "), i(1, "Column 1"), t(" | "), i(2, "Column 2"), t({ " |", "| :--- | :--- |", "| " }),
          i(3, "Value 1"), t(" | "), i(4, "Value 2"), t(" |"),
        }),
        s("link", { t("["), i(1, "title"), t("]("), i(2, "https://"), t(")") }),
        s("img", { t("!["), i(1, "alt text"), t("]("), i(2, "path/to/image.png"), t(")") }),
        s("note", { t({ "> [!NOTE]", "> " }), i(1, "Note content") }),
        s("tip", { t({ "> [!TIP]", "> " }), i(1, "Helpful tip") }),
        s("warn", { t({ "> [!WARNING]", "> " }), i(1, "Warning details") }),
        s("frontmatter", { t({ "---", "title: " }), i(1, "Document Title"), t({ "", "date: " }), i(2, "2026-01-01"), t({ "", "---", "" }) }),
      })
    end)
  end
  if ok_autopairs then
    autopairs.setup({
      check_ts = false,
      enable_check_bracket_line = false,
      fast_wrap = {},
    })
    if prefs.prefs and prefs.prefs.autoClosingBrackets == false and autopairs.disable then
      pcall(autopairs.disable)
    end
  end

  -- Optional extras (lint, lazydev, autotag, ts-comments) load + set up
  -- shortly after completion is ready with the main engine, not on InsertEnter.
  vim.defer_fn(function()
  packadd_safe("nvim-lint")
  packadd_safe("lazydev.nvim")
  packadd_safe("nvim-ts-autotag")
  packadd_safe("ts-comments.nvim")
  local ok_lazydev, lazydev = pcall(require, "lazydev")
  if ok_lazydev and lazydev.setup then
    pcall(lazydev.setup, {
      library = {
        { path = "${3rd}/luv/library", words = { "vim%.uv" } },
      },
    })
  end

  local ok_autotag, autotag = pcall(require, "nvim-ts-autotag")
  if ok_autotag and autotag.setup then
    pcall(autotag.setup, {
      opts = {
        enable_close = true,
        enable_rename = true,
        enable_close_on_slash = true,
      },
    })
    -- Attach autotag to web/markup buffers that finished FileType before lazy setup ran
    local ok_at_int, at_int = pcall(require, "nvim-ts-autotag.internal")
    if ok_at_int and at_int.attach then
      for _, b in ipairs(vim.api.nvim_list_bufs()) do
        if vim.api.nvim_buf_is_loaded(b) and vim.bo[b].buftype == "" and at_int.is_supported(vim.bo[b].filetype) then
          pcall(at_int.attach, b)
        end
      end
    end
  end

  local ok_comments, ts_comments = pcall(require, "ts-comments")
  if ok_comments and ts_comments.setup then
    pcall(ts_comments.setup, {})
  end

  -- Async Linting (nvim-lint): activates only for linters installed on this system
  local ok_lint, lint = pcall(require, "lint")
  if ok_lint then
    local candidate_linters = {
      python = { "ruff" },
      javascript = { "eslint_d", "eslint", "biomejs" },
      typescript = { "eslint_d", "eslint", "biomejs" },
      javascriptreact = { "eslint_d", "eslint", "biomejs" },
      typescriptreact = { "eslint_d", "eslint", "biomejs" },
      lua = { "selene", "luacheck" },
      sh = { "shellcheck" },
      bash = { "shellcheck" },
      zsh = { "shellcheck" },
      css = { "stylelint" },
      scss = { "stylelint" },
      less = { "stylelint" },
      markdown = { "markdownlint" },
      dockerfile = { "hadolint" },
      sql = { "sqlfluff" },
      yaml = { "yamllint" },
      go = { "golangcilint", "revive" },
      rust = { "clippy" },
      ruby = { "rubocop" },
      kotlin = { "ktlint" },
      java = { "checkstyle" },
      c = { "clangtidy", "cppcheck" },
      cpp = { "clangtidy", "cppcheck" },
      terraform = { "tflint" },
      toml = { }, -- taplo runs as an LSP server (configured above), not an nvim-lint linter
    }
    local active_by_ft = {}
    -- Defer scanning 25 linter binaries off initial InsertEnter / startup burst.
    vim.defer_fn(function()
      local fts = {}
      for ft in pairs(candidate_linters) do table.insert(fts, ft) end
      local fi = 1
      local function probe_ft_step()
        local deadline = vim.uv.now() + 8
        while fi <= #fts do
          local ft = fts[fi]
          fi = fi + 1
          for _, lname in ipairs(candidate_linters[ft]) do
            -- nvim-lint's linter table lazy-requires each linter module and
            -- throws for names it does not ship — guard so one bad name can
            -- never abort the whole probe loop.
            local ok_def, def = pcall(function() return lint.linters[lname] end)
            if not ok_def then def = nil end
            local cmd = type(def) == "table" and (type(def.cmd) == "function" and def.cmd() or def.cmd) or lname
            if type(cmd) == "string" and is_lsp_available(cmd, true) then
              active_by_ft[ft] = { lname }
              break
            end
          end
          if fi % 6 == 0 and vim.uv.now() >= deadline then
            vim.schedule(probe_ft_step)
            return
          end
        end
        lint.linters_by_ft = active_by_ft
      end
      probe_ft_step()
    end, 120)

    local lint_timer = nil
    safe_autocmd({ "BufWritePost", "BufReadPost", "InsertLeave" }, {
      callback = function(ev)
        if not ev.buf or not vim.api.nvim_buf_is_valid(ev.buf) then return end
        if vim.bo[ev.buf].buftype ~= "" or vim.b[ev.buf].minimal_large_file then return end
        local ft = vim.bo[ev.buf].filetype
        if not active_by_ft[ft] then return end
        if lint_timer then
          pcall(function() lint_timer:stop(); if not lint_timer:is_closing() then lint_timer:close() end end)
          lint_timer = nil
        end
        lint_timer = vim.defer_fn(function()
          if vim.api.nvim_buf_is_valid(ev.buf) then
            pcall(vim.api.nvim_buf_call, ev.buf, function()
              pcall(lint.try_lint)
            end)
          end
        end, 120)
      end,
    })
  end
  end, 40)

  local ok_cmp, cmp = pcall(require, "cmp")
  if ok_cmp and cmp.setup then
    -- Memoize cmp.utils.keymap.normalize & keymap.t: nvim-cmp scans all Insert-mode
    -- keymaps on InsertEnter and commit-char updates, calling nvim_eval() per map.
    pcall(function()
      local cmp_km = require("cmp.utils.keymap")
      if cmp_km and not cmp_km._minimal_memoized then
        cmp_km._minimal_memoized = true
        local norm_cache, norm_count = {}, 0
        local orig_norm = cmp_km.normalize
        cmp_km.normalize = function(keys)
          local hit = norm_cache[keys]
          if hit ~= nil then return hit end
          local res = orig_norm(keys)
          if norm_count >= 2048 then norm_cache = {}; norm_count = 0 end
          norm_cache[keys] = res
          norm_count = norm_count + 1
          return res
        end
        local t_cache, t_count = {}, 0
        local orig_t = cmp_km.t
        cmp_km.t = function(keys)
          local hit = t_cache[keys]
          if hit ~= nil then return hit end
          local res = orig_t(keys)
          if t_count >= 2048 then t_cache = {}; t_count = 0 end
          t_cache[keys] = res
          t_count = t_count + 1
          return res
        end
        local listened_global = {}
        local orig_listen = cmp_km.listen
        cmp_km.listen = function(mode, lhs, callback)
          local norm = cmp_km.normalize(cmp_km.to_keymap(lhs))
          local gkey = mode .. "\0" .. norm
          if listened_global[gkey] then
            local has_unwrapped_buf = false
            for _, bm in ipairs(vim.api.nvim_buf_get_keymap(0, mode)) do
              if cmp_km.normalize(bm.lhs) == norm and bm.desc ~= "cmp.utils.keymap.set_map" then
                has_unwrapped_buf = true
                break
              end
            end
            if not has_unwrapped_buf then return end
          end
          orig_listen(mode, lhs, callback)
          local is_buf = false
          for _, bm in ipairs(vim.api.nvim_buf_get_keymap(0, mode)) do
            if cmp_km.normalize(bm.lhs) == norm then is_buf = true; break end
          end
          if not is_buf then
            listened_global[gkey] = true
          end
        end
      end
    end)

    -- Cache project root per buffer for cmp-buffer so completion never re-stats 11 markers on every keystroke.
    local cmp_root_gen = 1
    safe_autocmd({ "DirChanged", "BufFilePost" }, {
      group = vim.api.nvim_create_augroup("MinimalCmpRootCache", { clear = true }),
      callback = function(ev)
        if ev.event == "DirChanged" then
          cmp_root_gen = cmp_root_gen + 1
        elseif ev.buf and vim.api.nvim_buf_is_valid(ev.buf) then
          vim.b[ev.buf]._minimal_cmp_root = nil
        end
      end,
    })
    -- nvim-lsp / cmp-luasnip / cmp-buffer / cmp-path / cmp-nvim-lua register
    -- themselves from their after/plugin/ files. :packadd only sources plugin/
    -- at runtime, so those sources would stay unregistered and silently
    -- produce no items (leaving no completion menu at all). Register every
    -- source explicitly here; register_source/setup are idempotent by name.
    pcall(function() require("cmp_nvim_lsp").setup() end)
    pcall(function() cmp.register_source("luasnip", require("cmp_luasnip").new()) end)
    pcall(function() cmp.register_source("buffer", require("cmp_buffer")) end)
    pcall(function() cmp.register_source("path", require("cmp_path").new()) end)
    pcall(function() cmp.register_source("nvim_lua", require("cmp_nvim_lua").new()) end)
    -- emmet-vim provides expansion, but no nvim-cmp source. Bridge its own
    -- snippet catalog into the completion menu so abbreviations are visible.
    if not emmet_cmp_source_registered then
      local registered = pcall(cmp.register_source, "emmet", {
      is_available = function()
        -- Vim's exists('*autoload#Func') is false until the autoload function
        -- has been called once, so filetype is the reliable availability gate.
        return emmet_fts[vim.bo.filetype] == true
      end,
      get_debug_name = function() return "emmet" end,
      complete = function(_, params, callback)
        local line = params.context.cursor_before_line or ""
        local ok_start, start = pcall(vim.fn["emmet#completeTag"], 1, "")
        if not ok_start or type(start) ~= "number" then callback({ items = {}, isIncomplete = false }); return end
        local base = line:sub(start + 1)
        local ok_items, labels = true, emmet_label_cache[base]
        if labels == nil then
          ok_items, labels = pcall(vim.fn["emmet#completeTag"], 0, base)
          if ok_items and type(labels) == "table" then
            emmet_cache_n = emmet_cache_n + 1
            if emmet_cache_n > 256 then emmet_label_cache = {}; emmet_cache_n = 0 end
            emmet_label_cache[base] = labels
          end
        end
        local items = {}
        if ok_items and type(labels) == "table" then
          for _, label in ipairs(labels) do
            table.insert(items, { label = label, insertText = label, kind = cmp.lsp.CompletionItemKind.Snippet })
          end
        end
        callback({ items = items, isIncomplete = false })
      end,
      })
      emmet_cmp_source_registered = registered
    end
    local ok_setup, err_setup = pcall(function()
      local kind_icons = {
        Text = "󰉿", Method = "󰆄", Function = "󰊕", Constructor = "󰆩",
        Field = "󰏖", Variable = "󰀫", Class = "󰠱", Interface = "",
        Module = "", Property = "󰖷", Unit = "󰑭", Value = "󰎠",
        Enum = "", Keyword = "󰌋", Snippet = "󰃍", Color = "󰏘",
        File = "󰈙", Reference = "󰈇", Folder = "󰉋", EnumMember = "",
        Struct = "", Event = "", Operator = "󰆔", TypeParameter = "󰅲",
      }

      cmp.setup({
        performance = {
          debounce = 90,
          throttle = 50,
          fetching_timeout = 200,
          confirm_resolve_timeout = 80,
          async_budget = 1,
          -- A tall completion popup repaints a large bordered float on every
          -- keystroke; 15 rows is plenty visible and much cheaper to redraw.
          max_view_entries = 15,
        },
        enabled = function()
          if vim.g.minimal_mc_active then return false end
          if prefs.prefs and prefs.prefs.autoComplete == false then return false end
          return true
        end,
        snippet = {
          expand = function(args)
            if ok_luasnip then luasnip.lsp_expand(args.body) end
          end,
        },
        formatting = {
          format = function(entry, vim_item)
            vim_item.kind = string.format("%s %s", kind_icons[vim_item.kind] or "", vim_item.kind)
            vim_item.menu = ({
              nvim_lsp = "[LSP]",
              emmet = "[Emmet]",
              luasnip = "[Snip]",
              buffer = "[Buf]",
              path = "[Path]",
              nvim_lua = "[Lua]",
            })[entry.source.name] or ""
            return vim_item
          end,
        },
        window = {
          completion = cmp.config.window.bordered({
            border = "rounded",
            winhighlight = "Normal:NormalFloat,FloatBorder:FloatBorder,CursorLine:PmenuSel,Search:None",
          }),
          documentation = cmp.config.window.bordered({
            border = "rounded",
            winhighlight = "Normal:NormalFloat,FloatBorder:FloatBorder,CursorLine:PmenuSel,Search:None",
          }),
        },
        completion = {
          autocomplete = {
            "TextChanged",
            "InsertEnter",
          },
          completeopt = "menu,menuone,noselect",
          -- keyword_length=1 popped the menu (and repainted its bordered
          -- float) on the very first character of every word, which made
          -- typing in a terminal feel laggy. 2 keeps autocompletion without
          -- firing on every single keystroke.
          keyword_length = 2,
        },
        mapping = cmp.mapping.preset.insert({
          ["<C-Space>"] = cmp.mapping.complete(),
          ["<Up>"] = cmp.mapping.select_prev_item(),
          ["<Down>"] = cmp.mapping.select_next_item(),
          ["<C-p>"] = cmp.mapping.select_prev_item(),
          ["<C-n>"] = cmp.mapping.select_next_item(),
          ["<CR>"] = cmp.mapping(function(fallback)
            local mode = ((prefs.prefs or {}).completionAcceptKey) or "tab"
            if cmp.visible() and (mode == "enter" or mode == "both") then
              cmp.confirm({ select = true })
            else
              fallback()
            end
          end, { "i", "s" }),
          ["<Tab>"] = cmp.mapping(function(fallback)
            local mode = ((prefs.prefs or {}).completionAcceptKey) or "tab"
            if cmp.visible() and (mode == "tab" or mode == "both") then
              cmp.confirm({ select = true })
            elseif cmp.visible() then
              cmp.select_next_item()
            elseif ok_luasnip and luasnip.expand_or_jumpable() then
              luasnip.expand_or_jump()
            else
              fallback()
            end
          end, { "i", "s" }),
          ["<S-Tab>"] = cmp.mapping(function(fallback)
            if cmp.visible() then
              cmp.select_prev_item()
            elseif ok_luasnip and luasnip.jumpable(-1) then
              luasnip.jump(-1)
            else
              fallback()
            end
          end, { "i", "s" }),
          ["<Esc>"] = cmp.mapping.abort(),
        }),
        -- Filetype-scoped sources: only show suggestions that match the file type.
        -- Buffer-word source is removed (bloat). Emmet/nvim_lua are added per filetype below.
        sources = cmp.config.sources({
          { name = "nvim_lsp" },
          { name = "luasnip" },
        }),
        experimental = {
          -- Ghost text paints virtual text inline on every keystroke; it adds
          -- a redraw per character on top of the completion menu.
          ghost_text = false,
        },
      })

      -- Filetype-scoped completion sources: only show suggestions that match
      -- the current file type, so .md shows markdown snippets, .html shows
      -- HTML/Emmet, .lua shows Lua API, etc.
      cmp.setup.filetype({ "html", "css", "scss", "less", "javascript", "javascriptreact", "typescript", "typescriptreact", "vue", "svelte" }, {
        sources = cmp.config.sources({
          { name = "nvim_lsp" },
          { name = "emmet" },
          { name = "luasnip" },
          { name = "path", keyword_length = 2 },
        }),
      })
      cmp.setup.filetype("lua", {
        sources = cmp.config.sources({
          { name = "nvim_lsp" },
          { name = "luasnip" },
          { name = "nvim_lua", keyword_length = 2 },
          { name = "path", keyword_length = 2 },
        }),
      })
      cmp.setup.filetype({ "markdown", "text", "txt" }, {
        sources = cmp.config.sources({
          { name = "luasnip" },
          { name = "path", keyword_length = 2 },
        }),
      })

      -- Use buffer source for `/` and `?` (disabled by default)
      cmp.setup.cmdline({ "/", "?" }, {
        mapping = cmp.mapping.preset.cmdline(),
        sources = {
          { name = "buffer" },
        },
      })
    end)
    if not ok_setup then
      vim.notify("Cmp setup failed: " .. tostring(err_setup), vim.log.levels.ERROR)
    end

    -- Neovim 0.12 installs a default Insert-mode <Tab> mapping after init.
    -- Install Minimal's handler after startup so it can route snippets, Emmet,
    -- and completion in the intended order.
    vim.keymap.set({ "i", "s" }, "<Tab>", function()
      local mode = ((prefs.prefs or {}).completionAcceptKey) or "tab"
      if cmp.visible() and (mode == "tab" or mode == "both") then
        cmp.confirm({ select = true })
      elseif cmp.visible() then
        cmp.select_next_item()
      elseif ok_luasnip and luasnip.expand_or_jumpable() then
        luasnip.expand_or_jump()
      elseif (function() local okf, f = pcall(require, "minimal_features"); return okf and f and f.try_expand_snippet and f.try_expand_snippet() end)() then
        return
      elseif try_emmet_expand() then
        return
      else
        local line = vim.api.nvim_get_current_line()
        local col = vim.api.nvim_win_get_cursor(0)[2]
        local nxt = line:sub(col + 1, col + 1)
        if nxt == ")" or nxt == "]" or nxt == "}" or nxt == "\"" or nxt == "'" then
          vim.api.nvim_feedkeys(vim.api.nvim_replace_termcodes("<Right>", true, false, true), "n", false)
        else
          vim.api.nvim_feedkeys(vim.api.nvim_replace_termcodes("<Tab>", true, false, true), "n", false)
        end
      end
    end, { desc = "Accept completion, jump snippet, or insert Tab" })
    vim.keymap.set("i", "<C-Space>", function()
      cmp.complete()
    end, { desc = "Trigger completion" })

    -- Abort active completion menu when entering Visual/Select mode (e.g. mouse drag selection)
    safe_autocmd("ModeChanged", {
      pattern = "*:[vVsS\19\22]*",
      callback = function()
        if cmp.visible() then
          pcall(cmp.abort)
        end
      end,
    })

    -- Support Java jdt:// classfile URIs from jdtls Go-to-Definition
    safe_autocmd("BufReadCmd", {
      pattern = "jdt://*",
      callback = function(ev)
        local uri = vim.api.nvim_buf_get_name(ev.buf)
        local client = nil
        for _, c in ipairs(vim.lsp.get_clients({ name = "jdtls" })) do
          client = c
          break
        end
        if not client then return end
        client:request("java/classFileContents", { uri = uri }, function(err, content)
          vim.schedule(function()
            if not vim.api.nvim_buf_is_valid(ev.buf) then return end
            if err or type(content) ~= "string" then return end
            local lines = vim.split(content, "\n", { plain = true })
            vim.bo[ev.buf].modifiable = true
            vim.api.nvim_buf_set_lines(ev.buf, 0, -1, false, lines)
            vim.bo[ev.buf].filetype = "java"
            vim.bo[ev.buf].buftype = "nofile"
            vim.bo[ev.buf].bufhidden = "hide"
            vim.bo[ev.buf].modifiable = false
            vim.bo[ev.buf].readonly = true
            pcall(vim.treesitter.start, ev.buf, "java")
          end)
        end, ev.buf)
      end,
    })
  end
end

safe_autocmd("InsertEnter", {
  once = true,
  callback = function(ev)
    vim.schedule(ensure_completion_and_snippets)
  end,
})
safe_autocmd({ "BufEnter", "LspAttach" }, {
  callback = function(ev)
    if completion_ready then return end
    if ev.event == "BufEnter" and vim.v.vim_did_enter == 0 then return end
    vim.schedule(ensure_completion_and_snippets)
  end,
})
safe_autocmd("LspAttach", {
  callback = function(args)
    if args.buf and vim.api.nvim_buf_is_valid(args.buf) and vim.b[args.buf].minimal_large_file then
      if args.data and args.data.client_id then
        vim.schedule(function()
          if vim.api.nvim_buf_is_valid(args.buf) then
            pcall(vim.lsp.buf_detach_client, args.buf, args.data.client_id)
          end
        end)
      end
      return
    end
    ensure_completion_and_snippets()
  end,
})
-- On-type formatting (LSP) when Format On Type is enabled.
safe_autocmd("LspAttach", {
  callback = function(args)
    local client = args.data and args.data.client_id and vim.lsp.get_client_by_id(args.data.client_id)
    local bufnr = args.buf
    if not client or not bufnr or not vim.api.nvim_buf_is_valid(bufnr) then return end
    local p = prefs.prefs or prefs.defaults or {}
    if p.inlayHints == true and vim.lsp.inlay_hint and client.supports_method and client:supports_method("textDocument/inlayHint") then
      pcall(vim.lsp.inlay_hint.enable, true, { bufnr = bufnr })
    end
    if p.codeLens ~= false and vim.lsp and vim.lsp.codelens and client.supports_method and client:supports_method("textDocument/codeLens") then
      if vim.lsp.codelens.enable then
        pcall(vim.lsp.codelens.enable, true, { bufnr = bufnr })
      else
        pcall(vim.lsp.codelens.refresh, { bufnr = bufnr })
        local group = vim.api.nvim_create_augroup("minimal_codelens_" .. bufnr, { clear = true })
        safe_autocmd({ "BufEnter", "InsertLeave", "BufWritePost" }, {
          group = group,
          buffer = bufnr,
          callback = function()
            local cur = prefs.prefs or prefs.defaults or {}
            if cur.codeLens == false then return end
            pcall(vim.lsp.codelens.refresh, { bufnr = bufnr })
          end,
        })
      end
    end
    if p.semanticTokens == false and client.server_capabilities then
      client.server_capabilities.semanticTokensProvider = nil
    end
  end,
})
vim.schedule(ensure_completion_and_snippets)
safe_autocmd("VimEnter", {
  once = true,
  callback = function()
    vim.schedule(ensure_completion_and_snippets)
  end,
})

-- 12. Prettier, Auto-Imports & Multi-Language Formatter (conform.nvim - lazy/deferred)
local conform_configured = false
local function ensure_conform()
  if conform_configured then return end
  conform_configured = true
  packadd_safe("conform.nvim")
  local ok_conform, conform = pcall(require, "conform")
  if ok_conform then
    conform.setup({
      notify_on_error = false,
      notify_no_formatters = false,
      formatters_by_ft = {
        lua = { "stylua" },
        javascript = { "prettier" },
        typescript = { "prettier" },
        javascriptreact = { "prettier" },
        typescriptreact = { "prettier" },
        json = { "prettier" },
        jsonc = { "prettier" },
        html = { "prettier" },
        css = { "prettier" },
        scss = { "prettier" },
        less = { "prettier" },
        svelte = { "prettier" },
        vue = { "prettier" },
        astro = { "prettier" },
        markdown = { "prettier" },
        yaml = { "prettier" },
        graphql = { "prettier" },
        python = { "ruff_organize_imports", "ruff_format" },
        java = { "google-java-format", "palantir-java-format", stop_after_first = true },
        kotlin = { "ktfmt", "ktlint", stop_after_first = true },
        scala = { "scalafmt" },
        clojure = { "cljfmt" },
        go = { "goimports", "gofmt" },
        c = { "clang-format" },
        cpp = { "clang-format" },
        objc = { "clang-format" },
        objcpp = { "clang-format" },
        cs = { "csharpier" },
        rust = { "rustfmt" },
        zig = { "zigfmt" },
        swift = { "swift_format", "swiftformat", stop_after_first = true },
        dart = { "dart_format" },
        ruby = { "rubocop", "rubyfmt", stop_after_first = true },
        php = { "pint", "php_cs_fixer", "phpcbf", stop_after_first = true },
        elixir = { "mix" },
        haskell = { "fourmolu", "ormolu", stop_after_first = true },
        ocaml = { "ocamlformat" },
        gleam = { "gleam" },
        perl = { "perltidy" },
        sql = { "sql_formatter" },
        toml = { }, -- taplo runs as an LSP server (configured above), not an nvim-lint linter
        xml = { "xmllint", "xmlformat", stop_after_first = true },
        nix = { "nixfmt", "alejandra", "nixpkgs_fmt", stop_after_first = true },
        terraform = { "terraform_fmt" },
        hcl = { "hcl" },
        cmake = { "cmake_format" },
        tex = { "latexindent", "tex-fmt", stop_after_first = true },
        sh = { "shfmt" },
        bash = { "shfmt" },
        zsh = { "shfmt" },
      },
      default_format_opts = {
        lsp_format = "fallback",
        timeout_ms = 3000,
      },
      formatters = {
        prettier = {
          args = function(self, ctx)
            local args = { "--stdin-filepath", "$FILENAME" }
            local p = prefs.prefs or {}
            if p.formatUseEditorIndent == true then
              local ts = tonumber(p.tabSize) or 2
              table.insert(args, "--tab-width")
              table.insert(args, tostring(ts))
              if p.insertSpaces == false then
                table.insert(args, "--use-tabs")
              else
                table.insert(args, "--no-use-tabs")
              end
            end
            return args
          end,
        },
        stylua = {
          args = function(self, ctx)
            local args = { "--search-parent-directories", "--respect-ignores", "--stdin-filepath", "$FILENAME", "-" }
            local p = prefs.prefs or {}
            if p.formatUseEditorIndent == true then
              local ts = tonumber(p.tabSize) or 2
              table.insert(args, 1, "--indent-width")
              table.insert(args, 2, tostring(ts))
              if p.insertSpaces == false then
                table.insert(args, 1, "--indent-type")
                table.insert(args, 2, "Tabs")
              else
                table.insert(args, 1, "--indent-type")
                table.insert(args, 2, "Spaces")
              end
            end
            return args
          end,
        },
        shfmt = {
          args = function(self, ctx)
            local args = { "-filename", "$FILENAME" }
            local p = prefs.prefs or {}
            if p.formatUseEditorIndent == true then
              local ts = tonumber(p.tabSize) or 2
              table.insert(args, "-i")
              table.insert(args, tostring(ts))
              if p.insertSpaces == false then
                table.insert(args, "-tabs")
              end
            end
            return args
          end,
        },
      },
    })
  end
end
safe_autocmd({ "BufReadPost", "BufNewFile", "BufWritePre" }, {
  once = true,
  callback = function()
    vim.schedule(ensure_conform)
  end,
})

-- Cursor anchoring: when an LSP edit (import organize / code action /
-- format) inserts or removes lines above the cursor, Neovim leaves the
-- cursor at the same row/col, so the text visibly jumps. An extmark anchor
-- tracks the cursor's actual text through the edit; we restore to it (and
-- shift the viewport topline by the same delta) only if the user has not
-- moved the cursor meanwhile.
local _cursor_anchor_ns = vim.api.nvim_create_namespace("MinimalCursorAnchor")
local function anchor_cursor(bufnr)
  local win = nil
  local cur_win = vim.api.nvim_get_current_win()
  if vim.api.nvim_win_is_valid(cur_win) and vim.api.nvim_win_get_buf(cur_win) == bufnr then
    win = cur_win
  else
    win = vim.fn.win_findbuf(bufnr)[1]
  end
  if not win or not vim.api.nvim_win_is_valid(win) then return nil end
  local cur = vim.api.nvim_win_get_cursor(win)
  local line_text = vim.api.nvim_buf_get_lines(bufnr, cur[1] - 1, cur[1], false)[1] or ""
  local view = vim.api.nvim_win_call(win, function() return vim.fn.winsaveview() end)
  local id = vim.api.nvim_buf_set_extmark(bufnr, _cursor_anchor_ns, cur[1] - 1, cur[2], { right_gravity = false })
  return {
    buf = bufnr,
    win = win,
    id = id,
    row = cur[1],
    col = cur[2],
    line_text = line_text,
    topline = view and view.topline or cur[1],
  }
end

local function restore_cursor(anchor)
  if not anchor then return end
  local bufnr = anchor.buf
  if not vim.api.nvim_buf_is_valid(bufnr) then return end
  local pos = vim.api.nvim_buf_get_extmark_by_id(bufnr, _cursor_anchor_ns, anchor.id, {})
  pcall(vim.api.nvim_buf_del_extmark, bufnr, _cursor_anchor_ns, anchor.id)
  if not pos or #pos == 0 then return end
  local win = anchor.win
  if not win or not vim.api.nvim_win_is_valid(win) then
    win = vim.fn.win_findbuf(bufnr)[1]
  end
  if not win or not vim.api.nvim_win_is_valid(win) then return end
  local cur = vim.api.nvim_win_get_cursor(win)
  if cur[1] ~= anchor.row or cur[2] ~= anchor.col then return end
  local line_count = vim.api.nvim_buf_line_count(bufnr)
  local new_row = math.max(1, math.min(pos[1] + 1, line_count))
  local new_col = pos[2]
  -- If a full-buffer replace (0..-1) collapsed the anchor extmark to (0,0) while
  -- the cursor was elsewhere, preserve the saved row/col and viewport topline
  -- instead of jumping to the top of the file.
  if new_row == 1 and new_col == 0 and (anchor.row > 1 or anchor.col > 0) then
    local first_line = vim.api.nvim_buf_get_lines(bufnr, 0, 1, false)[1] or ""
    if anchor.line_text == "" or first_line ~= anchor.line_text then
      new_row = math.max(1, math.min(anchor.row, line_count))
      new_col = anchor.col
    end
  end
  local new_line = vim.api.nvim_buf_get_lines(bufnr, new_row - 1, new_row, false)[1] or ""
  new_col = math.min(new_col, #new_line)
  vim.api.nvim_win_set_cursor(win, { new_row, new_col })
  local delta = new_row - anchor.row
  if delta ~= 0 and anchor.topline then
    vim.api.nvim_win_call(win, function()
      local v = vim.fn.winsaveview()
      v.topline = math.max(1, math.min(anchor.topline + delta, line_count))
      vim.fn.winrestview(v)
    end)
  end
end

-- Blank-line normalization applied after every format: collapse 2+ blank
-- lines to one, drop blanks right after an opening-brace line or right
-- before a closing-brace line, and trim leading/trailing blank lines.
-- Deletes only the changed lines in reverse order (never replaces 0..-1)
-- so cursor anchors, marks, folds, and extmarks stay intact.
local function normalize_blank_lines(bufnr)
  if not vim.api.nvim_buf_is_valid(bufnr) or vim.bo[bufnr].buftype ~= "" then return end
  local ft = vim.bo[bufnr].filetype
  if ft == "markdown" or ft == "text" then return end
  local lines = vim.api.nvim_buf_get_lines(bufnr, 0, -1, false)
  local kept = {}
  local drop_indices = {}
  local blank_normalize_indices = {}
  local blank_run = 0
  for i, line in ipairs(lines) do
    if line:match("^%s*$") then
      blank_run = blank_run + 1
      local prev = kept[#kept] and kept[#kept].text or nil
      local prev_brace = prev ~= nil and prev:match("%{%s*$") ~= nil
      local next_nonblank = nil
      for j = i + 1, #lines do
        if not lines[j]:match("^%s*$") then next_nonblank = lines[j] break end
      end
      local next_closes = next_nonblank ~= nil and next_nonblank:match("^%s*}") ~= nil
      if #kept == 0 or blank_run > 1 or prev_brace or next_closes then
        table.insert(drop_indices, i)
      else
        if line ~= "" then
          table.insert(blank_normalize_indices, i)
        end
        table.insert(kept, { idx = i, text = "" })
      end
    else
      blank_run = 0
      table.insert(kept, { idx = i, text = line })
    end
  end
  while #kept > 0 and kept[#kept].text == "" do
    table.insert(drop_indices, kept[#kept].idx)
    kept[#kept] = nil
  end
  if #kept == 0 or (#drop_indices == 0 and #blank_normalize_indices == 0) then
    return
  end
  for _, i in ipairs(blank_normalize_indices) do
    vim.api.nvim_buf_set_lines(bufnr, i - 1, i, false, { "" })
  end
  table.sort(drop_indices)
  for k = #drop_indices, 1, -1 do
    local i = drop_indices[k]
    vim.api.nvim_buf_set_lines(bufnr, i - 1, i, false, {})
  end
end

-- Anchor all visible buffers touched by a workspace edit (multi-file
-- edits/renames), so no visible view jumps when lines are inserted above
-- the cursor in any of them.
local function anchor_edit_buffers(edit)
  local anchors = {}
  if type(edit) ~= "table" then return anchors end
  local function buf_for_uri(uri)
    local fname = vim.uri_to_fname(uri)
    if fname and fname ~= "" then
      local b = vim.fn.bufnr(fname)
      if b ~= -1 then return b end
    end
    return nil
  end
  local function collect(changes_by_uri)
    if type(changes_by_uri) ~= "table" then return end
    for uri in pairs(changes_by_uri) do
      local b = buf_for_uri(uri)
      if b and #vim.fn.win_findbuf(b) > 0 then
        local a = anchor_cursor(b)
        if a then table.insert(anchors, a) end
      end
    end
  end
  collect(edit.changes)
  if type(edit.documentChanges) == "table" then
    for _, dc in ipairs(edit.documentChanges) do
      local uri = dc.textDocument and dc.textDocument.uri
      if uri then
        local b = buf_for_uri(uri)
        if b and #vim.fn.win_findbuf(b) > 0 then
          local a = anchor_cursor(b)
          if a then table.insert(anchors, a) end
        end
      end
    end
  end
  return anchors
end

local function restore_edit_anchors(anchors)
  for _, a in ipairs(anchors or {}) do
    restore_cursor(a)
  end
end

M.apply_lsp_code_action = function(client, action, bufnr)
  if not client or not action then return false end
  bufnr = (bufnr and bufnr ~= 0) and bufnr or vim.api.nvim_get_current_buf()
  if not action.edit and not action.command and client:supports_method("codeAction/resolve") then
    local ok_res, res = pcall(function()
      return client:request_sync("codeAction/resolve", action, 1000, bufnr)
    end)
    if ok_res and res and res.result then
      action = res.result
    end
  end
  local _ca_anchor = anchor_cursor(bufnr)
  local _ca_multi = action.edit and anchor_edit_buffers(action.edit) or {}
  if action.edit then
    pcall(vim.lsp.util.apply_workspace_edit, action.edit, client.offset_encoding or "utf-16")
  elseif action.command then
    local cmd = type(action.command) == "table" and action.command
      or { command = action.command, arguments = action.arguments }
    local cmd_name = cmd.command
    local provider = client.server_capabilities and client.server_capabilities.executeCommandProvider
    local supported = nil
    if type(provider) == "table" and type(provider.commands) == "table" and cmd_name then
      supported = false
      for _, c in ipairs(provider.commands) do
        if c == cmd_name then supported = true break end
      end
    end
    if supported == false then
      restore_cursor(_ca_anchor)
      restore_edit_anchors(_ca_multi)
      return false
    end
    if client:supports_method("workspace/executeCommand") then
      pcall(function()
        client:request_sync("workspace/executeCommand", cmd, 1000, bufnr)
      end)
    end
  end
  restore_cursor(_ca_anchor)
  restore_edit_anchors(_ca_multi)
  return true
end

local function organize_lsp_imports_sync(bufnr)
  local bufnr = bufnr
  bufnr = (bufnr and bufnr ~= 0) and bufnr or vim.api.nvim_get_current_buf()
  if not vim.api.nvim_buf_is_valid(bufnr) then return end
  local bname = vim.api.nvim_buf_get_name(bufnr)
  if not bname or bname == "" then return end

  local clients = vim.lsp.get_clients({ bufnr = bufnr })
  for _, client in ipairs(clients) do
    if client.name == "ts_ls" or client.name == "vtsls" or client.name == "typescript-tools" then
      -- Synchronously add unambiguous missing imports cleanly on save (avoid racing async workspace/executeCommand edits)
      local added_missing = false
      if client:supports_method("textDocument/codeAction") then
        local last_line = math.max(0, vim.api.nvim_buf_line_count(bufnr) - 1)
        local last_col = #(vim.api.nvim_buf_get_lines(bufnr, last_line, last_line + 1, false)[1] or "")
        local diags = (vim.lsp.diagnostic and vim.lsp.diagnostic.from)
          and vim.lsp.diagnostic.from(vim.diagnostic.get(bufnr))
          or {}
        local ca_params = {
          textDocument = vim.lsp.util.make_text_document_params(bufnr),
          range = {
            start = { line = 0, character = 0 },
            ["end"] = { line = last_line, character = last_col },
          },
          context = {
            diagnostics = diags,
            only = { "source.addMissingImports.ts", "source.addMissingImports" },
          },
        }
        local ok_ca, ca_res = pcall(function()
          return client:request_sync("textDocument/codeAction", ca_params, 1500, bufnr)
        end)
        if ok_ca and ca_res and type(ca_res.result) == "table" then
          for _, action in ipairs(ca_res.result) do
            if action.kind == "source.addMissingImports.ts" or action.kind == "source.addMissingImports" then
              if M.apply_lsp_code_action(client, action, bufnr) then
                added_missing = true
              end
              break
            end
          end
        end

        -- Fallback: apply unambiguous per-diagnostic "Add import from ..." quickfixes if source.addMissingImports was absent
        if not added_missing then
          local _all_diags = vim.diagnostic.get(bufnr)
          local _imp_diags = {}
          for _, d in ipairs(_all_diags) do
            local msg = tostring(d.message or ""):lower()
            local code = tostring(d.code or ""):lower()
            if msg:find("import", 1, true) or code:find("import", 1, true) then
              table.insert(_imp_diags, d)
            end
          end
          if #_imp_diags == 0 then
            for i = 1, math.min(5, #_all_diags) do _imp_diags[i] = _all_diags[i] end
          end
          for _, d in ipairs(_imp_diags) do
            local qf_params = {
              textDocument = vim.lsp.util.make_text_document_params(bufnr),
              range = {
                start = { line = d.lnum, character = d.col },
                ["end"] = { line = d.end_lnum or d.lnum, character = d.end_col or d.col },
              },
              context = {
                diagnostics = (vim.lsp.diagnostic and vim.lsp.diagnostic.from) and vim.lsp.diagnostic.from({ d }) or {},
                only = { "quickfix" },
              },
            }
            local ok_qf, qf_res = pcall(function()
              return client:request_sync("textDocument/codeAction", qf_params, 1000, bufnr)
            end)
            if ok_qf and qf_res and type(qf_res.result) == "table" then
              local import_fixes = {}
              for _, act in ipairs(qf_res.result) do
                if type(act.title) == "string" and act.title:match("^Add import from ") then
                  table.insert(import_fixes, act)
                end
              end
              if #import_fixes == 1 then
                M.apply_lsp_code_action(client, import_fixes[1], bufnr)
              end
            end
          end
        end

        -- Organize imports removes unused imports and sorts/deduplicates the
        -- remaining imports. TypeScript exposes this separately from adding
        -- missing imports. ts_ls only returns these actions when the current
        -- diagnostics are supplied in the request context, and it may return
        -- them with a `quickfix` kind (e.g. "Remove import from ..."), so the
        -- real diagnostics must be passed and the kind check kept broad.
        local organize_params = vim.deepcopy(ca_params)
        organize_params.context = {
          diagnostics = diags,
          only = {
            "source.organizeImports.ts", "source.organizeImports",
            "source.removeUnusedImports.ts", "source.sortImports.ts",
          },
        }
        local ok_org, org_res = pcall(function()
          return client:request_sync("textDocument/codeAction", organize_params, 2000, bufnr)
        end)
        if ok_org and org_res and type(org_res.result) == "table" then
          for _, action in ipairs(org_res.result) do
            local k = action.kind or ""
            local title = action.title or ""
            if k == "source.organizeImports.ts" or k == "source.organizeImports"
              or k == "source.removeUnusedImports.ts" or k == "source.sortImports.ts"
              or title == "Organize Imports" or title:match("^Remove import from ") then
              M.apply_lsp_code_action(client, action, bufnr)
              break
            end
          end
        end
      end
    elseif client:supports_method("textDocument/codeAction") then
      -- Generic organize-imports (removes unused imports and sorts/dedups)
      -- for every other LSP server that advertises the standard
      -- `source.organizeImports` code action (gopls, jdtls, rust-analyzer,
      -- clangd, etc.). Previously this only ran for TypeScript, so unused
      -- imports were never removed in other languages.
      local last_line = math.max(0, vim.api.nvim_buf_line_count(bufnr) - 1)
      local last_col = #(vim.api.nvim_buf_get_lines(bufnr, last_line, last_line + 1, false)[1] or "")
      local diags = (vim.lsp.diagnostic and vim.lsp.diagnostic.from)
        and vim.lsp.diagnostic.from(vim.diagnostic.get(bufnr))
        or {}
      local org_params = {
        textDocument = vim.lsp.util.make_text_document_params(bufnr),
        range = {
          start = { line = 0, character = 0 },
          ["end"] = { line = last_line, character = last_col },
        },
        context = {
          diagnostics = diags,
          only = { "source.organizeImports", "source.removeUnusedImports" },
        },
      }
      local ok_org, org_res = pcall(function()
        return client:request_sync("textDocument/codeAction", org_params, 2000, bufnr)
      end)
      if ok_org and org_res and type(org_res.result) == "table" then
        for _, action in ipairs(org_res.result) do
          local k = action.kind or ""
          if k == "source.organizeImports" or k == "source.removeUnusedImports" then
            M.apply_lsp_code_action(client, action, bufnr)
            break
          end
        end
      end
    end
  end
end

local organize_lsp_imports_async
local function organize_lsp_imports(bufnr, opts)
  if opts and opts.async then
    organize_lsp_imports_async(bufnr, opts.on_done)
  else
    organize_lsp_imports_sync(bufnr)
  end
end

-- Async code-action application (non-blocking twin of apply_lsp_code_action).
local function apply_code_action_async(client, action, bufnr, done, _retried)
  local _anchor = anchor_cursor(bufnr)
  local _multi = (action and action.edit) and anchor_edit_buffers(action.edit) or {}
  local function finish(ok)
    restore_cursor(_anchor)
    restore_edit_anchors(_multi)
    if done then done(ok == true) end
  end
  if not action or type(action) ~= "table" then finish(false) return end
  if not action.edit and not action.command and not _retried and client:supports_method("codeAction/resolve") then
    client:request("codeAction/resolve", action, function(err, res)
      if err or not res then finish(false) return end
      apply_code_action_async(client, res, bufnr, done, true)
    end, bufnr)
    return
  end
  if action.edit then
    pcall(vim.lsp.util.apply_workspace_edit, action.edit, client.offset_encoding or "utf-16")
    finish(true)
  elseif action.command then
    local cmd = type(action.command) == "table" and action.command
      or { command = action.command, arguments = action.arguments }
    local provider = client.server_capabilities and client.server_capabilities.executeCommandProvider
    if type(provider) == "table" and type(provider.commands) == "table" and cmd.command then
      local supported = false
      for _, c in ipairs(provider.commands) do
        if c == cmd.command then supported = true break end
      end
      if not supported then finish(false) return end
    end
    if client:supports_method("workspace/executeCommand") then
      client:request("workspace/executeCommand", cmd, function(err) finish(not err) end, bufnr)
    else
      finish(false)
    end
  else
    finish(false)
  end
end

organize_lsp_imports_async = function(bufnr, on_done)
  local function done_all() if on_done then on_done() end end
  if not bufnr or not vim.api.nvim_buf_is_valid(bufnr) then done_all() return end
  local bname = vim.api.nvim_buf_get_name(bufnr)
  if not bname or bname == "" then done_all() return end
  local clients = vim.lsp.get_clients({ bufnr = bufnr })
  local idx = 1
  local next_client
  local function doc_params()
    local last_line = math.max(0, vim.api.nvim_buf_line_count(bufnr) - 1)
    local last_col = #(vim.api.nvim_buf_get_lines(bufnr, last_line, last_line + 1, false)[1] or "")
    local diags = (vim.lsp.diagnostic and vim.lsp.diagnostic.from)
      and vim.lsp.diagnostic.from(vim.diagnostic.get(bufnr)) or {}
    return {
      textDocument = vim.lsp.util.make_text_document_params(bufnr),
      range = {
        start = { line = 0, character = 0 },
        ["end"] = { line = last_line, character = last_col },
      },
      context = { diagnostics = diags, only = {} },
    }, diags
  end
  local function pick_action(actions, kinds, title_exact, title_pat)
    if type(actions) ~= "table" then return nil end
    for _, a in ipairs(actions) do
      local k = a.kind or ""
      local title = a.title or ""
      for _, want in ipairs(kinds) do
        if k == want then return a end
      end
      if title_exact and title == title_exact then return a end
      if title_pat and title:match(title_pat) then return a end
    end
    return nil
  end
  local function ts_flow(client, proceed)
    local params, diags = doc_params()
    params.context.only = { "source.addMissingImports.ts", "source.addMissingImports" }
    local function organize_step()
      if not vim.api.nvim_buf_is_valid(bufnr) then proceed() return end
      local op = doc_params()
      op.context.only = {
        "source.organizeImports.ts", "source.organizeImports",
        "source.removeUnusedImports.ts", "source.sortImports.ts",
      }
      client:request("textDocument/codeAction", op, function(err, res)
        local act = (not err and res) and pick_action(res.result,
          { "source.organizeImports.ts", "source.organizeImports", "source.removeUnusedImports.ts", "source.sortImports.ts" },
          "Organize Imports", "^Remove import from ") or nil
        if act then
          apply_code_action_async(client, act, bufnr, function() proceed() end)
        else
          proceed()
        end
      end, bufnr)
    end
    client:request("textDocument/codeAction", params, function(err, res)
      local act = (not err and res) and pick_action(res.result,
        { "source.addMissingImports.ts", "source.addMissingImports" }) or nil
      if act then
        apply_code_action_async(client, act, bufnr, function() organize_step() end)
        return
      end
      -- Fallback: per-diagnostic unique "Add import from ..." (capped).
      local all_diags = vim.diagnostic.get(bufnr)
      local imp = {}
      for _, d in ipairs(all_diags) do
        local msg = tostring(d.message or ""):lower()
        local code = tostring(d.code or ""):lower()
        if msg:find("import", 1, true) or code:find("import", 1, true) then table.insert(imp, d) end
      end
      if #imp == 0 then
        for i = 1, math.min(5, #all_diags) do imp[i] = all_diags[i] end
      end
      local di = 1
      local function fallback_step()
        if di > #imp or not vim.api.nvim_buf_is_valid(bufnr) then organize_step() return end
        local d = imp[di]
        di = di + 1
        local qf = {
          textDocument = vim.lsp.util.make_text_document_params(bufnr),
          range = {
            start = { line = d.lnum, character = d.col },
            ["end"] = { line = d.end_lnum or d.lnum, character = d.end_col or d.col },
          },
          context = {
            diagnostics = (vim.lsp.diagnostic and vim.lsp.diagnostic.from) and vim.lsp.diagnostic.from({ d }) or {},
            only = { "quickfix" },
          },
        }
        client:request("textDocument/codeAction", qf, function(qerr, qres)
          if not qerr and qres and type(qres.result) == "table" then
            local fixes = {}
            for _, a in ipairs(qres.result) do
              if a.title and a.title:match("^Add import from ") then table.insert(fixes, a) end
            end
            if #fixes == 1 then
              apply_code_action_async(client, fixes[1], bufnr, function() fallback_step() end)
              return
            end
          end
          fallback_step()
        end, bufnr)
      end
      fallback_step()
    end, bufnr)
  end
  local function generic_flow(client, proceed)
    local params = doc_params()
    params.context.only = { "source.organizeImports", "source.removeUnusedImports" }
    client:request("textDocument/codeAction", params, function(err, res)
      local act = (not err and res) and pick_action(res.result,
        { "source.organizeImports", "source.removeUnusedImports" }) or nil
      if act then
        apply_code_action_async(client, act, bufnr, function() proceed() end)
      else
        proceed()
      end
    end, bufnr)
  end
  next_client = function()
    while idx <= #clients do
      local client = clients[idx]
      idx = idx + 1
      if client.name == "ts_ls" or client.name == "vtsls" or client.name == "typescript-tools" then
        if client:supports_method("textDocument/codeAction") then ts_flow(client, next_client) return end
      elseif client:supports_method("textDocument/codeAction") then
        generic_flow(client, next_client)
        return
      end
    end
    done_all()
  end
  next_client()
end

M.format_buffer = function(opts)
  opts = opts or {}
  local bufnr = opts.bufnr or vim.api.nvim_get_current_buf()
  if not bufnr or not vim.api.nvim_buf_is_valid(bufnr) then return end
  if vim.bo[bufnr].buftype ~= "" or vim.bo[bufnr].readonly or not vim.bo[bufnr].modifiable then
    return
  end
  -- Async by default (manual format / paste / save pipeline). BufWritePre
  -- passes sync = true because :w must finish formatting before the write.
  local use_async = opts.async ~= false and not opts.sync
  local timeout_ms = tonumber(opts.timeout_ms) or 3000

  -- Optional selection range ({ start = {row0,col0}, ["end"] = {row0,col0} })
  -- threads through conform and the LSP so "Format Selection" works.
  local range = opts.range

  M.ensure_conform()
  local pre_folds = {}
  if M.capture_closed_folds then
    for _, w in ipairs(vim.fn.win_findbuf(bufnr)) do
      pre_folds[w] = M.capture_closed_folds(w)
    end
  end

  local _fmt_anchor = anchor_cursor(bufnr)
  local finished = false
  local function finish(formatted)
    if finished then return end
    finished = true
    if formatted then
      pcall(normalize_blank_lines, bufnr)
    end
    restore_cursor(_fmt_anchor)
    if M.refresh_folds_preserving_closed then
      for w, closed in pairs(pre_folds) do
        M.refresh_folds_preserving_closed(w, closed)
      end
    end
    if formatted and not opts.silent then
      vim.notify("Document formatted", vim.log.levels.INFO)
    end
    if opts.on_done then
      opts.on_done(formatted == true)
    else
      pcall(vim.cmd, "startinsert")
    end
  end

  local lsp_fallback_and_finish
  lsp_fallback_and_finish = function()
    if use_async then
      local target = nil
      for _, client in ipairs(vim.lsp.get_clients({ bufnr = bufnr })) do
        if client:supports_method("textDocument/formatting") then target = client break end
      end
      if target then
        vim.lsp.buf.format({
          bufnr = bufnr, async = true, timeout_ms = timeout_ms,
          lsp_format = "fallback", quiet = true,
          range = range,
        }, function() finish(true) end)
      else
        finish(false)
      end
      return
    end
    local formatted = false
    for _, client in ipairs(vim.lsp.get_clients({ bufnr = bufnr })) do
      if client:supports_method("textDocument/formatting") then
        local lsp_ok = pcall(vim.lsp.buf.format, {
          bufnr = bufnr, timeout_ms = timeout_ms, range = range,
        })
        if lsp_ok then
          formatted = true
          break
        end
      end
    end
    if not formatted and not opts.silent then
      local view = vim.fn.winsaveview()
      if range then
        pcall(vim.cmd, "silent! keepjumps normal! gv=")
      else
        pcall(vim.cmd, "silent! keepjumps normal! gg=G")
      end
      vim.fn.winrestview(view)
      formatted = true
    end
    finish(formatted)
  end

  local function format_step()
    local ok, conf = pcall(require, "conform")
    if ok and conf then
      if use_async then
        conf.format({
          bufnr = bufnr, async = true, timeout_ms = timeout_ms,
          lsp_format = "fallback", quiet = true,
          range = range,
        }, function(err)
          if err then lsp_fallback_and_finish() else finish(true) end
        end)
        return
      end
      local res = conf.format({
        bufnr = bufnr, async = false, timeout_ms = timeout_ms,
        lsp_format = "fallback", quiet = true,
        range = range,
      })
      if res then
        finish(true)
        return
      end
    end
    lsp_fallback_and_finish()
  end

  if not opts.skip_auto_imports then
    if use_async then
      organize_lsp_imports(bufnr, { async = true, on_done = format_step })
    else
      pcall(organize_lsp_imports, bufnr)
      format_step()
    end
  else
    format_step()
  end
end


-- =============================================================================
-- 22. PILLAR 2: EVERYDAY SUPERPOWERS (Smart Indent, Transparent Auto-Save, MRU, Project Search)
-- =============================================================================

-- A. Smart Indentation Auto-Detection (VS Code guess-indent style)
M.detect_and_apply_indent = function(bufnr)
  bufnr = (bufnr and bufnr ~= 0) and bufnr or vim.api.nvim_get_current_buf()
  if not vim.api.nvim_buf_is_valid(bufnr) then return end
  local bt = vim.bo[bufnr].buftype
  local ft = vim.bo[bufnr].filetype
  if bt ~= "" or ft == "NvimTree" or ft == "minimal_home" or vim.b[bufnr].is_picker then return end

  local max_lines = math.min(150, vim.api.nvim_buf_line_count(bufnr))
  if max_lines < 3 then return end
  local lines = vim.api.nvim_buf_get_lines(bufnr, 0, max_lines, false)

  local tab_lines = 0
  local space_lines = 0
  local delta_counts = { [2] = 0, [4] = 0, [8] = 0 }
  local last_indent = 0

  for _, line in ipairs(lines) do
    if not line:match("^%s*$") and not line:match("^%s*[%-%*#/%*%[%]{}]") then
      local tabs = line:match("^\t+")
      if tabs then
        tab_lines = tab_lines + 1
      else
        local spaces = line:match("^ +")
        if spaces then
          space_lines = space_lines + 1
          local n = #spaces
          local delta = math.abs(n - last_indent)
          if delta == 2 or delta == 4 or delta == 8 then
            delta_counts[delta] = delta_counts[delta] + 1
          end
          if n % 2 == 0 and (n == 2 or n == 4 or n == 8) then
            delta_counts[n] = delta_counts[n] + 1
          end
          last_indent = n
        else
          last_indent = 0
        end
      end
    end
  end

  if tab_lines > space_lines and tab_lines >= 2 then
    vim.bo[bufnr].expandtab = false
  elseif space_lines > 0 then
    local best_w = 2
    if delta_counts[4] > delta_counts[2] and delta_counts[4] >= delta_counts[8] then
      best_w = 4
    elseif delta_counts[8] > delta_counts[2] and delta_counts[8] > delta_counts[4] then
      best_w = 8
    end
    vim.bo[bufnr].expandtab = true
    vim.bo[bufnr].shiftwidth = best_w
    vim.bo[bufnr].tabstop = best_w
    vim.bo[bufnr].softtabstop = best_w
  end
end

safe_autocmd("BufReadPost", {
  pattern = "*",
  callback = function(args)
    if prefs.prefs and prefs.prefs.detectIndentation == false then
      local b = args.buf
      if b and vim.api.nvim_buf_is_valid(b) and vim.bo[b].buftype == "" then
        local ts = tonumber(prefs.prefs.tabSize) or 2
        vim.bo[b].tabstop = ts
        vim.bo[b].shiftwidth = ts
        vim.bo[b].softtabstop = ts
        vim.bo[b].expandtab = (prefs.prefs.insertSpaces ~= false)
      end
      return
    end
    pcall(M.detect_and_apply_indent, args.buf)
  end,
})
vim.api.nvim_create_user_command("DetectIndent", function()
  M.detect_and_apply_indent(0)
  local mode = vim.bo.expandtab and (vim.bo.shiftwidth .. " spaces") or "tabs"
  vim.notify("Indentation: " .. mode, vim.log.levels.INFO)
end, {})


-- =============================================================================
-- 23. PILLAR 3: CODE INTELLIGENCE & PRECISION (Hover Doc, Code Actions, Rename)
-- =============================================================================

-- A. Hover Documentation Card (Alt+H / Ctrl+K Ctrl+I)
M.show_hover_doc = function()
  local bufnr = vim.api.nvim_get_current_buf()
  local cur_win = vim.api.nvim_get_current_win()
  if vim.bo[bufnr].buftype ~= "" or vim.bo[bufnr].filetype == "NvimTree" then return end

  local clients = vim.lsp.get_clients({ bufnr = bufnr })
  local has_hover = false
  for _, client in ipairs(clients) do
    if client.server_capabilities and client.server_capabilities.hoverProvider then
      has_hover = true
      break
    end
  end

  if has_hover then
    vim.lsp.buf.hover({
      border = "rounded",
      focusable = true,
      max_width = 80,
    })
    return
  end

  local cword = vim.fn.expand("<cword>")
  if not cword or cword == "" then return end

  local pos = vim.api.nvim_win_get_cursor(cur_win)
  local syn_name = vim.fn.synIDattr(vim.fn.synID(pos[1], pos[2] + 1, 1), "name")
  if syn_name == "" then syn_name = vim.bo[bufnr].filetype or "text" end

  local lines = {
    " 󰋽 Symbol: " .. cword,
    " " .. string.rep("─", math.max(24, #cword + 14)),
    " • Type: " .. syn_name,
    " • File: " .. vim.fn.fnamemodify(vim.api.nvim_buf_get_name(bufnr), ":t"),
    " • Line: " .. pos[1] .. ", Col: " .. (pos[2] + 1),
  }

  local buf = vim.api.nvim_create_buf(false, true)
  vim.bo[buf].buftype = "nofile"
  vim.bo[buf].bufhidden = "wipe"
  vim.b[buf].is_hover_popup = true
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
  vim.bo[buf].modifiable = false

  local w = math.max(30, #lines[1] + 4)
  local h = #lines
  local win = vim.api.nvim_open_win(buf, false, {
    relative = "cursor",
    row = 1,
    col = 0,
    width = w,
    height = h,
    style = "minimal",
    border = "rounded",
    title = " Info ",
    title_pos = "center",
  })

  local aug = vim.api.nvim_create_augroup("HoverDocClose_" .. win, { clear = true })
  safe_autocmd({ "CursorMoved", "CursorMovedI", "BufLeave", "InsertEnter" }, {
    group = aug,
    once = true,
    callback = function()
      if win and vim.api.nvim_win_is_valid(win) then
        pcall(vim.api.nvim_win_close, win, true)
      end
    end,
  })
end
vim.api.nvim_create_user_command("HoverDoc", function() M.show_hover_doc() end, {})

-- B. Quick-Fix & Code Actions Lightbulb (Alt+Enter / Ctrl+.)
M.show_code_actions = function()
  local bufnr = vim.api.nvim_get_current_buf()
  if vim.bo[bufnr].buftype ~= "" or vim.bo[bufnr].filetype == "NvimTree" then return end

  local clients = vim.lsp.get_clients({ bufnr = bufnr })
  local has_ca = false
  for _, c in ipairs(clients) do
    if c.server_capabilities and c.server_capabilities.codeActionProvider then
      has_ca = true
      break
    end
  end

  if has_ca then
    local cur_row = vim.api.nvim_win_get_cursor(0)[1] - 1
    local line_diags = vim.diagnostic.get(bufnr, { lnum = cur_row })
    local ca_opts = { apply = true }
    if #line_diags > 0 then
      local d = line_diags[1]
      ca_opts.range = {
        start = { d.lnum + 1, d.col },
        ["end"] = { (d.end_lnum or d.lnum) + 1, d.end_col or d.col },
      }
    end
    vim.lsp.buf.code_action(ca_opts)
    return
  end

  local lnum = vim.api.nvim_win_get_cursor(0)[1] - 1
  local diags = vim.diagnostic.get(bufnr, { lnum = lnum })
  if #diags > 0 then
    local d = diags[1]
    vim.notify("󰀪 " .. (d.message or "Diagnostic item"), vim.log.levels.INFO)
  else
    vim.notify("No code actions available at cursor", vim.log.levels.INFO)
  end
end
vim.api.nvim_create_user_command("CodeAction", function() M.show_code_actions() end, {})

-- C. Instant Symbol Rename (F2 / Ctrl+Shift+R)
M.rename_symbol = function()
  local bufnr = vim.api.nvim_get_current_buf()
  if vim.bo[bufnr].buftype ~= "" or vim.bo[bufnr].filetype == "NvimTree" then return end
  local cword = vim.fn.expand("<cword>")
  if not cword or cword == "" then return end

  local buf = vim.api.nvim_create_buf(false, true)
  vim.b[buf].is_renaming = true
  vim.b[buf].is_picker = true
  vim.bo[buf].buftype = "nofile"
  vim.bo[buf].bufhidden = "wipe"
  vim.bo[buf].swapfile = false
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, { cword })

  local curwin = vim.api.nvim_get_current_win()
  local win_w = math.max(1, vim.api.nvim_win_get_width(curwin))
  local width = math.min(math.max(30, #cword + 14), math.max(20, win_w - 2))
  -- Anchor the rename box next to the visible cursor position inside curwin
  -- using screen-relative coordinates rather than raw buffer line/byte offsets.
  local row = (_G.win_inline_float_row and _G.win_inline_float_row(curwin))
    or vim.api.nvim_win_call(curwin, function() return math.max(0, vim.fn.winline() - 2) end)
  local win_col0 = vim.api.nvim_win_call(curwin, function() return math.max(0, vim.fn.wincol() - 1) end)
  local col = math.min(win_col0, math.max(0, win_w - width - 2))

  local win = vim.api.nvim_open_win(buf, true, {
    relative = "win",
    win = curwin,
    row = row,
    col = col,
    width = width,
    height = 1,
    style = "minimal",
    border = "rounded",
    title = " Change name ",
    title_pos = "center",
    zindex = 55,
  })
  if get_chrome().style_minimal_float_win then get_chrome().style_minimal_float_win(win) else pcall(function() vim.wo[win].winblend = 6 end) end
  pcall(vim.api.nvim_win_set_cursor, win, { 1, #cword })
  pcall(vim.cmd, "startinsert!")

  local closed = false
  local function close_rename()
    if closed then return end
    closed = true
    if win and vim.api.nvim_win_is_valid(win) then
      pcall(vim.api.nvim_win_close, win, true)
    end
    if curwin and vim.api.nvim_win_is_valid(curwin) then
      pcall(vim.api.nvim_set_current_win, curwin)
    end
  end

  local function apply_rename()
    local lines = vim.api.nvim_buf_get_lines(buf, 0, -1, false)
    local new_name = vim.trim(lines[1] or "")
    close_rename()

    if new_name == "" or new_name == cword then return end

    local clients = vim.lsp.get_clients({ bufnr = bufnr })
    local has_rename = false
    for _, c in ipairs(clients) do
      if c.server_capabilities and c.server_capabilities.renameProvider then
        has_rename = true
        break
      end
    end

    if has_rename then
      vim.lsp.buf.rename(new_name)
    else
      local view = vim.fn.winsaveview()
      local pat = vim.fn.escape(cword, "\\/")
      local rep = vim.fn.escape(new_name, "\\/&~")
      pcall(vim.cmd, string.format("silent! %%s/\\V\\<%s\\>/%s/g", pat, rep))
      pcall(vim.fn.winrestview, view)
      vim.notify(string.format("Renamed '%s' -> '%s' in file", cword, new_name), vim.log.levels.INFO)
    end
  end

  safe_autocmd("WinLeave", { buffer = buf, once = true, callback = close_rename })
  vim.keymap.set({ "n", "i", "s", "v" }, "<CR>", apply_rename, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "<Esc>", close_rename, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "<C-c>", close_rename, { buffer = buf, nowait = true })
end
vim.api.nvim_create_user_command("Rename", function() M.rename_symbol() end, {})


M.ensure_completion_and_snippets = ensure_completion_and_snippets
M.ensure_conform = ensure_conform
M.setup_lsp = setup_lsp
M.organize_lsp_imports = organize_lsp_imports

function M.ensure()
  for _, b in ipairs(vim.api.nvim_list_bufs()) do
    start_treesitter_sync(b)
  end
  vim.defer_fn(function()
    pcall(setup_lsp)
  end, 40)
end

-- Pre-configure nvim-treesitter during boot so highlighting starts immediately
-- when the first buffer opens, instead of waiting for a deferred configure step.
pcall(ensure_treesitter_configured)
-- Start highlighting for buffers already open when this module loads
-- (e.g. first file from sidebar, opened before UIEnter triggered this load).
for _, b in ipairs(vim.api.nvim_list_bufs()) do
  pcall(start_treesitter_sync, b)
end

return M
