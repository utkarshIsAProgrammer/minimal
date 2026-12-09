-- =============================================================================
-- MINIMAL CODE EDITOR - UI CHROME (SIDEBAR TREE, TABS, RAINBOW, GIT, SESSION)
-- =============================================================================
local M = {}
if _G._minimal_chrome_loaded then return M end
_G._minimal_chrome_loaded = true

local packadd_safe = _G.packadd_safe
local find_editor_win = _G.find_editor_win
local get_listed_editor_bufs = _G.get_listed_editor_bufs

-- 5. Colorful Rainbow Indentations & Rainbow Delimiters (7-color indent blocks)
local function apply_rainbow_hls()
  local is_light = (vim.o.background == "light")
  local use_blocks = (_G.minimal_prefs == nil or _G.minimal_prefs.rainbowIndentBlocks ~= false)
  if use_blocks then
    if is_light then
      vim.api.nvim_set_hl(0, "RainbowRed", { fg = "#d1152c", bg = "#fcedee" })
      vim.api.nvim_set_hl(0, "RainbowYellow", { fg = "#944a00", bg = "#fcf4e6" })
      vim.api.nvim_set_hl(0, "RainbowBlue", { fg = "#0052cc", bg = "#ebf2fc" })
      vim.api.nvim_set_hl(0, "RainbowOrange", { fg = "#c83700", bg = "#fdf0e8" })
      vim.api.nvim_set_hl(0, "RainbowGreen", { fg = "#0e6b27", bg = "#eaf6ed" })
      vim.api.nvim_set_hl(0, "RainbowViolet", { fg = "#6d28d9", bg = "#f3edfc" })
      vim.api.nvim_set_hl(0, "RainbowCyan", { fg = "#00695c", bg = "#e7f6f4" })
    else
      vim.api.nvim_set_hl(0, "RainbowRed", { fg = "#E06C75", bg = "#2e1f21" })
      vim.api.nvim_set_hl(0, "RainbowYellow", { fg = "#E5C07B", bg = "#2e2c1f" })
      vim.api.nvim_set_hl(0, "RainbowBlue", { fg = "#61AFEF", bg = "#1f272e" })
      vim.api.nvim_set_hl(0, "RainbowOrange", { fg = "#D19A66", bg = "#2e241f" })
      vim.api.nvim_set_hl(0, "RainbowGreen", { fg = "#98C379", bg = "#202e1f" })
      vim.api.nvim_set_hl(0, "RainbowViolet", { fg = "#C678DD", bg = "#2b1f2e" })
      vim.api.nvim_set_hl(0, "RainbowCyan", { fg = "#56B6C2", bg = "#1f2d2e" })
    end
  else
    local mono = is_light and "#c9ced6" or "#353b45"
    for _, name in ipairs({ "RainbowRed", "RainbowYellow", "RainbowBlue", "RainbowOrange", "RainbowGreen", "RainbowViolet", "RainbowCyan" }) do
      vim.api.nvim_set_hl(0, name, { fg = mono })
    end
  end

  if is_light then
    vim.api.nvim_set_hl(0, "RainbowDelimiterRed", { fg = "#d1152c" })
    vim.api.nvim_set_hl(0, "RainbowDelimiterYellow", { fg = "#944a00" })
    vim.api.nvim_set_hl(0, "RainbowDelimiterBlue", { fg = "#0052cc" })
    vim.api.nvim_set_hl(0, "RainbowDelimiterOrange", { fg = "#c83700" })
    vim.api.nvim_set_hl(0, "RainbowDelimiterGreen", { fg = "#0e6b27" })
    vim.api.nvim_set_hl(0, "RainbowDelimiterViolet", { fg = "#6d28d9" })
    vim.api.nvim_set_hl(0, "RainbowDelimiterCyan", { fg = "#00695c" })
  else
    vim.api.nvim_set_hl(0, "RainbowDelimiterRed", { fg = "#E06C75" })
    vim.api.nvim_set_hl(0, "RainbowDelimiterYellow", { fg = "#E5C07B" })
    vim.api.nvim_set_hl(0, "RainbowDelimiterBlue", { fg = "#61AFEF" })
    vim.api.nvim_set_hl(0, "RainbowDelimiterOrange", { fg = "#D19A66" })
    vim.api.nvim_set_hl(0, "RainbowDelimiterGreen", { fg = "#98C379" })
    vim.api.nvim_set_hl(0, "RainbowDelimiterViolet", { fg = "#C678DD" })
    vim.api.nvim_set_hl(0, "RainbowDelimiterCyan", { fg = "#56B6C2" })
  end
end

_G.apply_rainbow_hls = apply_rainbow_hls
apply_rainbow_hls()

vim.defer_fn(function()
  packadd_safe("indent-blankline.nvim")
  local ok_ibl, ibl = pcall(require, "ibl")
  if ok_ibl then
    local rainbow_hl = {
      "RainbowRed",
      "RainbowYellow",
      "RainbowBlue",
      "RainbowOrange",
      "RainbowGreen",
      "RainbowViolet",
      "RainbowCyan",
    }

    local hooks = require("ibl.hooks")
    hooks.register(hooks.type.HIGHLIGHT_SETUP, apply_rainbow_hls)

    vim.opt.list = false
    vim.opt.listchars = {
      tab = "  ",
      trail = " ",
      nbsp = " ",
      space = " ",
    }

    ibl.setup({
      enabled = _G.minimal_prefs.indent_guides ~= false,
      debounce = 150,
      viewport_buffer = {
        min = 20,
        max = 120,
      },
      indent = {
        highlight = rainbow_hl,
        char = "│",
        tab_char = "│",
      },
      whitespace = {
        highlight = rainbow_hl,
        remove_blankline_trail = false,
      },
      scope = {
        enabled = true,
        show_start = false,
        show_end = false,
        injected_languages = false,
      },
      exclude = {
        filetypes = { "minimal_home", "help" },
        buftypes = { "terminal", "nofile" },
      },
    })
  end

  -- Rainbow Delimiters for nested brackets/parentheses () [] {}
  packadd_safe("rainbow-delimiters.nvim")
  local ok_rd, rd = pcall(require, "rainbow-delimiters.setup")
  if ok_rd then
    rd.setup({
      condition = function(bufnr)
        if _G.minimal_prefs and _G.minimal_prefs.rainbowBrackets == false then
          return false
        end
        if bufnr and vim.api.nvim_buf_is_valid(bufnr) and vim.b[bufnr].minimal_large_file then
          return false
        end
        return true
      end,
      highlight = {
        "RainbowDelimiterRed",
        "RainbowDelimiterYellow",
        "RainbowDelimiterBlue",
        "RainbowDelimiterOrange",
        "RainbowDelimiterGreen",
        "RainbowDelimiterViolet",
        "RainbowDelimiterCyan",
      },
    })
  end
end, 10)

-- Modern Git Gutter Signs (loaded on-demand when opening a file in a git repo)
_G.ensure_gitsigns = function()
  if _G._gitsigns_loaded then return end
  _G._gitsigns_loaded = true
  packadd_safe("gitsigns.nvim")
  local ok_gs, gs = pcall(require, "gitsigns")
  if ok_gs then
    gs.setup({
      signs = {
        add = { text = "▎" },
        change = { text = "▎" },
        delete = { text = "▎" },
        topdelete = { text = "▔" },
        changedelete = { text = "▎" },
        untracked = { text = "▎" },
      },
      signs_staged = {
        add = { text = "▎" },
        change = { text = "▎" },
        delete = { text = "▎" },
        topdelete = { text = "▔" },
        changedelete = { text = "▎" },
        untracked = { text = "▎" },
      },
      signcolumn = true,
      numhl = false,
      linehl = false,
      word_diff = false,
      watch_gitdir = { interval = 1000, follow_files = true },
      attach_to_untracked = true,
      current_line_blame = ((_G.minimal_prefs or {}).gitBlameInline == true),
      current_line_blame_opts = {
        delay = 100,
        virt_text = true,
        virt_text_pos = "eol",
        ignore_whitespace = false,
      },
      preview_config = {
        border = "rounded",
        style = "minimal",
        relative = "cursor",
        row = 0,
        col = 1,
      },
    })
    -- Lazy setup usually happens during BufReadPost, so gitsigns' own attach
    -- autocmd misses the buffer that triggered loading. Attach existing
    -- editor buffers explicitly so inline blame works on the first file too.
    for _, b in ipairs(vim.api.nvim_list_bufs()) do
      if vim.api.nvim_buf_is_valid(b) and vim.bo[b].buftype == "" and vim.api.nvim_buf_get_name(b) ~= "" then
        pcall(gs.attach, { bufnr = b, force = true })
      end
    end
    pcall(gs.refresh)
  end
end
_G.safe_autocmd({"BufReadPost", "BufNewFile"}, {
  group = vim.api.nvim_create_augroup('MinimalLazyGitsigns', { clear = true }),
  callback = function(args)
    if _G._gitsigns_loaded then return end
    local function attach_gs()
      if _G._gitsigns_loaded then return end
      if not args.buf or not vim.api.nvim_buf_is_valid(args.buf) then return end
      local name = vim.api.nvim_buf_get_name(args.buf)
      if name == '' then return end
      local dir = vim.fn.fnamemodify(name, ':h')
      local cached = _G._minimal_git_dir_cache and _G._minimal_git_dir_cache[dir]
      if cached == nil then
        cached = (vim.fn.finddir('.git', dir .. ';') ~= '' or vim.fn.findfile('.git', dir .. ';') ~= '')
        _G._minimal_git_dir_cache = _G._minimal_git_dir_cache or {}
        if #_G._minimal_git_dir_cache > 128 then _G._minimal_git_dir_cache = {} end
        _G._minimal_git_dir_cache[dir] = cached
      end
      if cached then
        pcall(_G.ensure_gitsigns)
      end
    end
    if vim.v.vim_did_enter == 0 then
      vim.schedule(attach_gs)
    else
      attach_gs()
    end
  end,
})


-- DAP + DAP UI (loaded on-demand, gated by pref)
_G.ensure_dap = function()
  if _G.dap_available then return _G.dap end
  if _G._dap_loading then return _G.dap end
  if _G.minimal_prefs and _G.minimal_prefs.debugAdapter == false then return nil end
  _G._dap_loading = true
  packadd_safe("nvim-dap")
  packadd_safe("nvim-nio")
  packadd_safe("nvim-dap-ui")
  local ok_dap, dap = pcall(require, "dap")
  local ok_ui, dapui = pcall(require, "dapui")
  if not ok_dap then _G._dap_loading = false; return nil end
  _G.dap = dap
  _G.dap_available = true
  if ok_ui then
    _G.dapui = dapui
    dapui.setup({})
    dap.listeners.after.event_initialized["dapui_config"] = function() dapui.open() end
    dap.listeners.before.event_terminated["dapui_config"] = function() dapui.close() end
    dap.listeners.before.event_exited["dapui_config"] = function() dapui.close() end
  end

  -- Python (debugpy)
  dap.adapters.python = { type = "executable", command = "python3", args = { "-m", "debugpy.adapter" } }
  dap.configurations.python = { { type = "python", request = "launch", name = "Launch file", program = "${file}", pythonPath = function() return "python3" end } }

  -- Go (delve)
  dap.adapters.delve = { type = "server", port = "${port}", executable = { command = "dlv", args = { "dap", "-l", "127.0.0.1:${port}" } } }
  dap.configurations.go = {
    { type = "delve", name = "Debug", request = "launch", program = "${file}" },
    { type = "delve", name = "Debug (test)", request = "launch", mode = "test", program = "${file}" },
  }

  -- C / C++ (gdb)
  dap.adapters.gdb = { type = "executable", command = "gdb", args = { "--interpreter=dap" } }
  dap.configurations.c = { { name = "Launch", type = "gdb", request = "launch", program = function() return vim.fn.input("Path to executable: ", vim.fn.getcwd() .. "/", "file") end, cwd = "${workspaceFolder}" } }
  dap.configurations.cpp = dap.configurations.c
  dap.configurations.rust = dap.configurations.c

  -- Node.js
  dap.adapters.node2 = { type = "executable", command = "node", args = { vim.fn.stdpath("data") .. "/dap/vscode-node-debug2/out/src/nodeDebug.js" } }
  dap.configurations.javascript = { { type = "node2", request = "launch", name = "Launch file", program = "${file}", cwd = vim.fn.getcwd() } }
  dap.configurations.typescript = dap.configurations.javascript

  -- PHP (Xdebug)
  dap.adapters.php = { type = "executable", command = "php-debug-adapter" }
  dap.configurations.php = { { type = "php", request = "launch", name = "Listen for Xdebug", port = 9003 } }

  -- Java (jdtls-dap setup on attach)
  _G.safe_autocmd("FileType", {
    pattern = "java",
    callback = function()
      packadd_safe("nvim-jdtls")
      local ok_jdt, jdtls = pcall(require, "jdtls")
      if not ok_jdt then return end
      local root_dir = vim.fn.getcwd()
      local ok_setup, jdtls_setup = pcall(require, "jdtls.setup")
      if ok_setup and jdtls_setup.find_root then
        root_dir = jdtls_setup.find_root({ ".git", "mvnw", "gradlew", "pom.xml", "build.gradle" }) or root_dir
      end
      local workspace = vim.fn.stdpath("data") .. "/jdtls-workspace/" .. vim.fn.fnamemodify(root_dir, ":p:h:t")
      jdtls.start_or_attach({ cmd = { "jdtls", "-data", workspace }, root_dir = root_dir })
      vim.defer_fn(function()
        local ok_dapmod, jdtls_dap = pcall(require, "jdtls.dap")
        if ok_dapmod then
          jdtls_dap.setup_dap()
          if jdtls_dap.setup_dap_main_class_configs then jdtls_dap.setup_dap_main_class_configs() end
        end
      end, 2000)
    end,
  })

  local function load_launch_json()
    local path = vim.fn.getcwd() .. "/.vscode/launch.json"
    if vim.fn.filereadable(path) ~= 1 then return end
    local ok, data = pcall(vim.fn.json_decode, table.concat(vim.fn.readfile(path), "\n"))
    if not ok or type(data) ~= "table" or type(data.configurations) ~= "table" then return end
    for _, cfg in ipairs(data.configurations) do
      if type(cfg) == "table" and cfg.type and cfg.name then
        local ft_list = {}
        if cfg.type == "python" then ft_list = { "python" }
        elseif cfg.type == "go" or cfg.type == "delve" then ft_list = { "go" }
        elseif cfg.type == "gdb" or cfg.type == "cppdbg" then ft_list = { "c", "cpp", "rust" }
        elseif cfg.type == "node" or cfg.type == "node2" or cfg.type == "pwa-node" then ft_list = { "javascript", "typescript", "javascriptreact", "typescriptreact" } end
        for _, ft in ipairs(ft_list) do
          dap.configurations[ft] = dap.configurations[ft] or {}
          table.insert(dap.configurations[ft], cfg)
        end
      end
    end
  end
  load_launch_json()
  _G.dap_load_launch_json = load_launch_json

  _G.dap_conditional_breakpoint = function()
    local cond = vim.fn.input("Breakpoint condition: ")
    if cond ~= "" then dap.set_breakpoint(cond) end
  end
  _G.dap_logpoint = function()
    local msg = vim.fn.input("Log message: ")
    if msg ~= "" then dap.set_breakpoint(nil, nil, msg) end
  end
  _G._dap_loading = false
  return dap
end

-- 14. INLINE FILE/FOLDER RENAME (Seamless VS Code-style Rename on 'r')
_G.inline_rename = function()
  local ok_t, api = pcall(require, "nvim-tree.api")
  if not ok_t then return end

  local node = api.tree.get_node_under_cursor()
  if not node or node.name == ".." then return end

  local tree_win = vim.api.nvim_get_current_win()
  local win_row = (_G.win_inline_float_row and _G.win_inline_float_row(tree_win))
    or math.max(0, vim.api.nvim_win_get_cursor(tree_win)[1] - 2)

  local buf = vim.api.nvim_create_buf(false, true)
  vim.b[buf].is_renaming = true
  vim.bo[buf].buftype = "nofile"
  vim.bo[buf].bufhidden = "wipe"
  vim.bo[buf].swapfile = false
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, { node.name })

  local width = math.max(24, #node.name + 6)
  local float_win = vim.api.nvim_open_win(buf, true, {
    relative = "win",
    win = tree_win,
    row = win_row,
    col = 2,
    width = width,
    height = 1,
    style = "minimal",
    border = "rounded",
    title = " Rename ",
    title_pos = "center",
    zindex = 100,
    focusable = true,
  })

  vim.wo[float_win].winhighlight = "Normal:NormalFloat,FloatBorder:FloatBorder"
  vim.wo[float_win].sidescrolloff = 0
  vim.wo[float_win].wrap = false
  if _G.restore_sidebar_cursor then _G.restore_sidebar_cursor() end
  pcall(vim.api.nvim_win_set_cursor, float_win, { 1, #node.name })

  local function commit_rename()
    local text = vim.trim(vim.api.nvim_buf_get_lines(buf, 0, 1, false)[1] or "")
    pcall(vim.api.nvim_win_close, float_win, true)
    if tree_win and vim.api.nvim_win_is_valid(tree_win) then
      vim.api.nvim_set_current_win(tree_win)
      if _G.hide_sidebar_cursor then _G.hide_sidebar_cursor() end
    end
    if text == "" or text == node.name then
      return
    end
    if text == "." or text == ".." or text:find("[/%z]") then
      vim.notify("Invalid name: " .. text, vim.log.levels.WARN)
      return
    end

    local parent = vim.fn.fnamemodify(node.absolute_path, ":h")
    local new_path = parent .. "/" .. text
    local uv = vim.uv or vim.loop
    if uv.fs_stat(new_path) then
      vim.notify("Already exists: " .. text, vim.log.levels.WARN)
      return
    end
    local old_norm = vim.fs.normalize(node.absolute_path):gsub("/+$", "")
    local ok, err = uv.fs_rename(node.absolute_path, new_path)
    if ok then
      for _, b in ipairs(vim.api.nvim_list_bufs()) do
        if vim.api.nvim_buf_is_valid(b) then
          local bn = vim.api.nvim_buf_get_name(b)
          if bn ~= "" then
            local norm_b = vim.fs.normalize(bn):gsub("/+$", "")
            if norm_b == old_norm then
              pcall(vim.api.nvim_buf_set_name, b, new_path)
            elseif norm_b:sub(1, #old_norm + 1) == old_norm .. "/" then
              pcall(vim.api.nvim_buf_set_name, b, new_path .. norm_b:sub(#old_norm + 1))
            end
          end
        end
      end
      if _G.notify_lsp_watched_file then
        _G.notify_lsp_watched_file(node.absolute_path, 3)
        _G.notify_lsp_watched_file(new_path, 1)
      end
      pcall(api.tree.reload)
      pcall(api.tree.find_file, new_path)
    else
      vim.notify("Rename failed: " .. tostring(err), vim.log.levels.ERROR)
    end
  end

  local function cancel_rename()
    pcall(vim.api.nvim_win_close, float_win, true)
    if tree_win and vim.api.nvim_win_is_valid(tree_win) then
      vim.api.nvim_set_current_win(tree_win)
      if _G.hide_sidebar_cursor then _G.hide_sidebar_cursor() end
    end
  end

  vim.keymap.set({ "i", "n", "s" }, "<CR>", commit_rename, { buffer = buf, nowait = true })
  vim.keymap.set({ "i", "n", "s" }, "<Esc>", cancel_rename, { buffer = buf, nowait = true })

  -- Allow Left/Right/Home/End navigation out of Select mode into Insert mode
  vim.keymap.set("s", "<Left>", function()
    vim.cmd("stopinsert")
    vim.api.nvim_win_set_cursor(float_win, { 1, 0 })
    vim.cmd("startinsert")
  end, { buffer = buf, nowait = true })
  vim.keymap.set("s", "<Home>", function()
    vim.cmd("stopinsert")
    vim.api.nvim_win_set_cursor(float_win, { 1, 0 })
    vim.cmd("startinsert")
  end, { buffer = buf, nowait = true })
  vim.keymap.set("s", "<Right>", function()
    vim.cmd("stopinsert")
    local line = vim.api.nvim_buf_get_lines(buf, 0, 1, false)[1] or ""
    vim.api.nvim_win_set_cursor(float_win, { 1, #line })
    vim.cmd("startinsert!")
  end, { buffer = buf, nowait = true })
  vim.keymap.set("s", "<End>", function()
    vim.cmd("stopinsert")
    local line = vim.api.nvim_buf_get_lines(buf, 0, 1, false)[1] or ""
    vim.api.nvim_win_set_cursor(float_win, { 1, #line })
    vim.cmd("startinsert!")
  end, { buffer = buf, nowait = true })

  -- Close on window/buffer leave
  _G.safe_autocmd({ "BufLeave", "WinLeave" }, {
    buffer = buf,
    once = true,
    callback = function()
      pcall(vim.api.nvim_win_close, float_win, true)
    end,
  })

  -- Auto-select filename in Select mode so typing immediately replaces it
  vim.cmd("normal! 0v$" .. vim.api.nvim_replace_termcodes("<C-g>", true, false, true))
end


-- 15. Code Editor Sidebar & Tabline (deferred 1ms after first frame so startup completes in ~27ms)
-- Uses Minimal's bespoke Signature Icon Theme (config/lua/minimal_icons.lua)
_G.reapply_all_icon_colors = function()
  local _now = (vim.uv or vim.loop).now()
  if _G._minimal_icon_reapply_at and (_now - _G._minimal_icon_reapply_at) < 50 then return end
  _G._minimal_icon_reapply_at = _now
  local ok_icons, minimal_icons = pcall(require, "minimal_icons")
  local ok_dev, dev = pcall(require, "nvim-web-devicons")
  if ok_dev then
    pcall(dev.set_up_highlights, true)
    if ok_icons then
      pcall(dev.set_default_icon, "", minimal_icons.palette.starlight, 75)
    end
  end
  -- (Previously dumped every highlight group via nvim_get_hl(0, {}) just to
  -- clear BufferLine icon groups; reset_icon_hl_cache below does this properly.)
  local ok_bl, bl_h = pcall(require, "bufferline.highlights")
  if ok_bl then
    pcall(bl_h.reset_icon_hl_cache)
  end
  if ok_icons then
    minimal_icons.apply_highlights()
  end

  local ok_tree, t_api = pcall(require, "nvim-tree.api")
  if ok_tree and t_api.tree.is_visible() then
    pcall(t_api.tree.reload)
  end
  pcall(vim.cmd, "redrawtabline")
end

_G.minimal_icons_set_theme = function(name)
  local ok_icons, minimal_icons = pcall(require, "minimal_icons")
  if ok_icons and minimal_icons.set_theme then
    minimal_icons.set_theme(name or "signature")
  end
end

_G.notify_lsp_watched_file = function(filepath, change_type)
  if not filepath or filepath == "" then return end
  local uri = vim.uri_from_fname(filepath)
  local params = {
    changes = {
      {
        uri = uri,
        type = change_type or 2, -- 1=Created, 2=Changed, 3=Deleted
      },
    },
  }
  for _, client in ipairs(vim.lsp.get_clients()) do
    pcall(function()
      client:notify("workspace/didChangeWatchedFiles", params)
    end)
  end
end

_G.notify_lsp_file_deleted = function(filepath)
  if not filepath or filepath == "" then return end
  _G.notify_lsp_watched_file(filepath, 3)

  -- Clear stale diagnostics and trigger re-check for open buffers in the same directory
  local dir = vim.fs.normalize(vim.fn.fnamemodify(filepath, ":h"))
  vim.schedule(function()
    for _, b in ipairs(vim.api.nvim_list_bufs()) do
      if vim.api.nvim_buf_is_valid(b) and vim.bo[b].buflisted then
        local bname = vim.api.nvim_buf_get_name(b)
        if bname ~= "" and vim.fs.normalize(vim.fn.fnamemodify(bname, ":h")) == dir then
          pcall(vim.diagnostic.reset, nil, b)
          local b_uri = vim.uri_from_fname(bname)
          for _, client in ipairs(vim.lsp.get_clients({ bufnr = b })) do
            pcall(client.notify, "textDocument/didSave", {
              textDocument = { uri = b_uri },
            })
          end
        end
      end
    end
  end)
end

_G.wipe_buffer_for_path = function(path, is_dir)
  if not path or path == "" then return end
  local norm_path = vim.fs.normalize(path):gsub("/+$", "")
  local uv = vim.uv or vim.loop

  local bufs = vim.api.nvim_list_bufs()
  for _, b in ipairs(bufs) do
    if vim.api.nvim_buf_is_valid(b) then
      local bname = vim.api.nvim_buf_get_name(b)
      if bname ~= "" then
        local norm_bname = vim.fs.normalize(bname):gsub("/+$", "")
        local match = false
        if not is_dir and norm_bname == norm_path then
          match = true
        elseif is_dir and (norm_bname == norm_path or norm_bname:sub(1, #norm_path + 1) == norm_path .. "/") then
          match = true
        end

        if match then
          pcall(function()
            vim.b[b].was_on_disk = false
            vim.bo[b].modified = false
            vim.bo[b].buflisted = false
          end)

          for _, w in ipairs(vim.api.nvim_list_wins()) do
            if vim.api.nvim_win_is_valid(w) and vim.api.nvim_win_get_buf(w) == b then
              local other_buf = nil
              for _, ob in ipairs(vim.fn.getbufinfo({ buflisted = 1 })) do
                if ob.bufnr ~= b and vim.api.nvim_buf_is_valid(ob.bufnr) then
                  local ob_ft = vim.bo[ob.bufnr].filetype
                  local ob_bt = vim.bo[ob.bufnr].buftype
                  local is_home = vim.b[ob.bufnr].is_homescreen or (ob_ft == "minimal_home")
                  if ob_ft ~= "NvimTree" and ob_bt ~= "terminal" and not is_home then
                    local ob_name = vim.api.nvim_buf_get_name(ob.bufnr)
                    local ob_norm = vim.fs.normalize(ob_name):gsub("/+$", "")
                    local is_deleted = false
                    if not is_dir and ob_norm == norm_path then
                      is_deleted = true
                    elseif is_dir and (ob_norm == norm_path or ob_norm:sub(1, #norm_path + 1) == norm_path .. "/") then
                      is_deleted = true
                    elseif ob_name ~= "" and uv.fs_stat(ob_name) == nil and vim.b[ob.bufnr].was_on_disk then
                      is_deleted = true
                    end

                    if not is_deleted then
                      other_buf = ob.bufnr
                      break
                    end
                  end
                end
              end
              if other_buf then
                vim.api.nvim_win_set_buf(w, other_buf)
              else
                if _G.open_homescreen then
                  _G.open_homescreen()
                end
                if vim.api.nvim_win_is_valid(w) and vim.api.nvim_win_get_buf(w) == b then
                  local hs = _G.Homescreen
                  local fallback_buf = (hs and hs.buf and vim.api.nvim_buf_is_valid(hs.buf))
                    and hs.buf
                    or vim.api.nvim_create_buf(true, false)
                  pcall(vim.api.nvim_win_set_buf, w, fallback_buf)
                end
              end
            end
          end

          if vim.api.nvim_buf_is_valid(b) then
            pcall(vim.cmd, "silent! bwipeout! " .. b)
          end
        end
      end
    end
  end

  pcall(vim.cmd, "redrawtabline")
end

-- Recover gracefully if the opened workspace directory is deleted from terminal or externally
_G.recover_from_deleted_workspace = function(deleted_dir)
  if vim.g.minimal_is_quitting then return false end
  local target = (type(deleted_dir) == "string" and deleted_dir ~= "")
    and deleted_dir
    or (_G.minimal_last_valid_cwd or "")
  if target == "" or vim.fn.isdirectory(target) == 1 then
    return false
  end
  if _G._handled_deleted_workspace == target then
    if _G.ensure_valid_cwd then _G.ensure_valid_cwd() end
    return true
  end
  _G._handled_deleted_workspace = target

  local fallback = (_G.find_nearest_existing_dir and _G.find_nearest_existing_dir(target)) or vim.fn.expand("~")
  pcall(vim.cmd.cd, fallback)
  _G.minimal_last_valid_cwd = fallback
  if fallback == (_G.normalize_dir_path and _G.normalize_dir_path(vim.fn.expand("~")) or vim.fn.expand("~")) then
    vim.g.explicit_workspace_opened = false
  end

  pcall(_G.wipe_buffer_for_path, target, true)
  if _G.notify_lsp_file_deleted then
    pcall(_G.notify_lsp_file_deleted, target)
  end

  if package.loaded["nvim-tree"] then
    local ok_t, t_api = pcall(require, "nvim-tree.api")
    if ok_t and t_api.tree then
      pcall(t_api.tree.change_root, fallback)
      if pcall(t_api.tree.is_visible) and t_api.tree.is_visible() then
        pcall(t_api.tree.reload)
      end
    end
  end

  if _G.invalidate_git_header_cache then pcall(_G.invalidate_git_header_cache) end
  if _G.refresh_sidebar_header then pcall(_G.refresh_sidebar_header) end
  pcall(vim.cmd, "redrawtabline")
  pcall(vim.cmd, "redrawstatus!")

  local folder_name = vim.fn.fnamemodify(target, ":t")
  if folder_name == "" then folder_name = target end
  local short_fallback = vim.fn.fnamemodify(fallback, ":~")
  if short_fallback == "" then short_fallback = fallback end

  local uis = vim.api.nvim_list_uis()
  if not uis or #uis == 0 then
    return true
  end

  local mode = vim.fn.mode()
  if mode == "t" or _G.active_menu_close_fn ~= nil or not _G.minimal_confirm then
    vim.notify(
      string.format("Folder '%s' removed — workspace moved to %s (Ctrl+K Ctrl+O to open folder)", folder_name, short_fallback),
      vim.log.levels.INFO,
      { timeout = 4500 }
    )
    return true
  end

  vim.schedule(function()
    if vim.g.minimal_is_quitting or _G.active_menu_close_fn ~= nil then return end
    _G.minimal_confirm({
      title = "Workspace Folder Removed",
      message = string.format(
        "'%s' was deleted from the terminal or outside Minimal.\nWorking directory moved to '%s' so you can keep working.",
        folder_name,
        short_fallback
      ),
      choices = {
        { label = "Open Folder...", key = "o", hl = "Function" },
        { label = "Recreate Folder", key = "r", hl = "DiagnosticOk" },
        { label = "Homescreen", key = "h", hl = "Title" },
        { label = "Keep Working", key = "k", hl = "Comment" },
      },
      default_idx = 1,
    }, function(idx)
      if idx == 1 and _G.open_folder_picker then
        _G.open_folder_picker()
      elseif idx == 2 then
        local ok_mk = pcall(vim.fn.mkdir, target, "p")
        if ok_mk and vim.fn.isdirectory(target) == 1 then
          _G._handled_deleted_workspace = nil
          if _G.open_workspace_folder then
            _G.open_workspace_folder(target)
          end
        else
          vim.notify("Could not recreate folder: " .. target, vim.log.levels.WARN)
        end
      elseif idx == 3 and _G.open_homescreen then
        _G.open_homescreen()
      end
    end)
  end)
  return true
end

-- Automatically sync open buffers with disk when files or folders are deleted outside
local is_syncing_buffers_with_disk = false
_G.sync_buffers_with_disk = function()
  if vim.g.minimal_is_quitting or is_syncing_buffers_with_disk then return end
  is_syncing_buffers_with_disk = true
  local ok_sync, err_sync = pcall(function()
    if _G.get_valid_cwd and not _G.get_valid_cwd() then
      _G.recover_from_deleted_workspace(_G.minimal_last_valid_cwd)
    elseif _G.minimal_last_valid_cwd and _G.minimal_last_valid_cwd ~= "" and vim.fn.isdirectory(_G.minimal_last_valid_cwd) ~= 1 then
      _G.recover_from_deleted_workspace(_G.minimal_last_valid_cwd)
    end
    local uv = vim.uv or vim.loop
    local bufs = vim.api.nvim_list_bufs()
    local any_wiped = false

    for _, b in ipairs(bufs) do
      if vim.api.nvim_buf_is_valid(b) and vim.bo[b].buflisted then
        local bt = vim.bo[b].buftype
        local ft = vim.bo[b].filetype
        local is_home = vim.b[b].is_homescreen or (ft == "minimal_home")
        if bt == "" and ft ~= "NvimTree" and ft ~= "alpha" and not is_home then
          local bname = vim.api.nvim_buf_get_name(b)
          if bname ~= "" and (bname:match("^/") or bname:match("^[A-Za-z]:[/\\]") or bname:match("^[/\\][/\\]")) then
            local stat = uv.fs_stat(bname)
            if stat then
              vim.b[b].was_on_disk = true
              -- Reloads are handled by minimal_core's checktime autocmds
              -- (FocusGained/BufEnter/CursorHold); this sync only detects
              -- deletions, so no per-buffer checktime here.
            else
              -- File was deleted from disk
              if vim.b[b].was_on_disk then
                any_wiped = true
                _G.wipe_buffer_for_path(bname, false)
                if _G.notify_lsp_file_deleted then
                  _G.notify_lsp_file_deleted(bname)
                end
              end
            end
          end
        end
      end
    end

    if any_wiped then
      if package.loaded["nvim-tree"] then
        local ok_t, t_api = pcall(require, "nvim-tree.api")
        if ok_t and t_api.tree and pcall(t_api.tree.is_visible) and t_api.tree.is_visible() then
          pcall(t_api.tree.reload)
        end
      end
      pcall(vim.cmd, "redrawtabline")
    end
  end)
  is_syncing_buffers_with_disk = false
  if not ok_sync and err_sync then
    -- Prevent silent crashes while keeping timer loop healthy
    return
  end
end

local ui_chrome_ready = false
_G.ensure_ui_chrome = function()
  if ui_chrome_ready then return end
  ui_chrome_ready = true

  packadd_safe("nvim-web-devicons")
  packadd_safe("nvim-tree.lua")

  local ok_icons, minimal_icons = pcall(require, "minimal_icons")
  if ok_icons then
    minimal_icons.setup_devicons()
    local saved_theme = (_G.minimal_prefs or {}).iconTheme or "signature"
    minimal_icons.set_theme(saved_theme)
  end
  local ok_tree, tree = pcall(require, "nvim-tree")
  if ok_tree then
    local api = require("nvim-tree.api")
    local ok_view, ntree_view = pcall(require, "nvim-tree.view")
    if ok_view and ntree_view.open then
      local orig_open = ntree_view.open
      ntree_view.open = function(opts)
        if ntree_view.is_buf_flat and ntree_view.is_buf_flat() then
          return orig_open(opts)
        end
        local cur_win = ntree_view.winid()
        if cur_win and vim.api.nvim_win_is_valid(cur_win) then
          return orig_open(opts)
        end
        local w = _G.sidebar_width or 24
        vim.cmd("silent! topleft " .. w .. "vnew")
        local tw = vim.api.nvim_get_current_win()
        vim.wo[tw].winfixwidth = true
        vim.wo[tw].winbar = ""
        vim.wo[tw].cursorline = true
        return ntree_view.open_in_win({ winid = tw, hijack_current_buf = true, resize = false })
      end
    end
    local minimal_icon_decorator = ok_icons and minimal_icons.create_decorator(api) or nil
    _G.minimal_icon_decorator = minimal_icon_decorator

  _G.sidebar_delete_node = function()
    local node = api.tree.get_node_under_cursor()
    if not node or node.name == ".." then return end

    local path = node.absolute_path
    local is_dir = (node.type == "directory" or vim.fn.isdirectory(path) == 1)
    local item_desc = is_dir and ("folder '" .. node.name .. "/' and all its contents") or ("file '" .. node.name .. "'")

    local function perform_delete()
      _G.wipe_buffer_for_path(path, is_dir)
      local ok_del, err
      if is_dir then
        ok_del, err = pcall(vim.fn.delete, path, "rf")
      else
        ok_del, err = pcall(vim.fn.delete, path)
      end
      if _G.notify_lsp_file_deleted then _G.notify_lsp_file_deleted(path) end
      pcall(api.tree.reload)
      if ok_del and (err == 0 or err == nil) then
        vim.notify("Deleted " .. node.name, vim.log.levels.INFO)
      else
        vim.notify("Failed to delete " .. node.name, vim.log.levels.WARN)
      end
    end

    if _G.minimal_confirm then
      _G.minimal_confirm({
        title = "Delete " .. (is_dir and "Folder" or "File"),
        message = "Delete " .. item_desc .. "?",
        choices = {
          { label = "Delete", key = "y", hl = "DiagnosticError" },
          { label = "Cancel", key = "n", hl = "Comment" },
        },
        default_idx = 2,
      }, function(idx)
        if idx == 1 then perform_delete() end
      end)
    else
      local choice = vim.fn.confirm("Are you sure you want to delete " .. item_desc .. "?", "&Yes\n&No", 2)
      if choice == 1 then perform_delete() end
    end
  end

  local function sidebar_open_item()
    local node = api.tree.get_node_under_cursor()
    if not node or node.name == ".." then
      return
    end
    api.node.open.edit()
    if node.type ~= "directory" then
      vim.schedule(function()
        local ed = find_editor_win()
        if ed and vim.api.nvim_win_is_valid(ed) then
          vim.api.nvim_set_current_win(ed)
        end
        pcall(vim.cmd, "startinsert")
      end)
    end
  end

  local function sidebar_single_click()
    local node = api.tree.get_node_under_cursor()
    if not node or node.name == ".." then
      return
    end
    if node.type == "directory" then
      api.node.open.edit()
    elseif _G.minimal_prefs and _G.minimal_prefs.explorerOpenOnSingleClick then
      sidebar_open_item()
    end
  end

  local function sidebar_on_attach(bufnr)
    local cur_win = vim.api.nvim_get_current_win()
    if cur_win and vim.api.nvim_win_is_valid(cur_win) then
      pcall(function()
        vim.wo[cur_win].winbar = ""
        vim.wo[cur_win].cursorline = true
        vim.wo[cur_win].number = false
        vim.wo[cur_win].relativenumber = false
      end)
    end

    -- Never allow unmapped keys or built-in Vim edit operators (i, a, o, c, s, x, p, u, etc.)
    -- to trigger E21 "Cannot make changes, 'modifiable' is off" inside NvimTree.
    for c = 32, 126 do
      local ch = string.char(c)
      if ch ~= "j" and ch ~= "k" and ch ~= "g" and ch ~= "G" then
        vim.keymap.set({ "n", "i", "v", "s" }, ch, "<nop>", { buffer = bufnr, nowait = true, silent = true })
      end
    end
    for _, blk in ipairs({ "<BS>", "<S-BS>", "<S-BackSpace>", "<S-Del>", "<S-Delete>", "<Insert>", "<C-a>", "<C-r>", "<C-u>", "<C-v>", "<C-x>", "<C-y>", "<C-z>", "<CR>" }) do
      vim.keymap.set({ "n", "i", "v", "s" }, blk, "<nop>", { buffer = bufnr, nowait = true, silent = true })
    end

    -- Navigation & Expand/Collapse
    vim.keymap.set("n", "<Up>", "k", { buffer = bufnr, noremap = true, silent = true })
    vim.keymap.set("n", "<Down>", "j", { buffer = bufnr, noremap = true, silent = true })
    vim.keymap.set("n", "h", api.node.navigate.parent_close, { desc = "Collapse Directory", buffer = bufnr, noremap = true, silent = true })
    vim.keymap.set("n", "<Left>", api.node.navigate.parent_close, { desc = "Collapse Directory", buffer = bufnr, noremap = true, silent = true })
    vim.keymap.set("n", "l", sidebar_open_item, { desc = "Open File or Expand Folder", buffer = bufnr, noremap = true, silent = true })
    vim.keymap.set("n", "<Right>", sidebar_open_item, { desc = "Open File or Expand Folder", buffer = bufnr, noremap = true, silent = true })
    vim.keymap.set("n", "o", sidebar_open_item, { desc = "Open File or Toggle Folder", buffer = bufnr, noremap = true, silent = true })
    vim.keymap.set("n", "<Space>", sidebar_open_item, { desc = "Open File or Toggle Folder", buffer = bufnr, noremap = true, silent = true })

    -- Click & Enter to open files / toggle folders
    vim.keymap.set("n", "<CR>", sidebar_open_item, { desc = "Open File or Toggle Folder", buffer = bufnr, noremap = true, silent = true })
    vim.keymap.set("n", "<2-LeftMouse>", sidebar_open_item, { desc = "Open File or Toggle Folder", buffer = bufnr, noremap = true, silent = true })
    vim.keymap.set("n", "<LeftRelease>", sidebar_single_click, { desc = "Select in Sidebar", buffer = bufnr, noremap = true, silent = true })

    -- File operations (create, rename, delete, copy, cut, paste, refresh)
    vim.keymap.set("n", "a", api.fs.create, { desc = "Create File or Directory", buffer = bufnr, noremap = true, silent = true })
    vim.keymap.set("n", "n", api.fs.create, { desc = "Create File or Directory", buffer = bufnr, noremap = true, silent = true })
    vim.keymap.set("n", "r", _G.inline_rename, { desc = "Inline Rename File or Folder", buffer = bufnr, noremap = true, silent = true })
    vim.keymap.set("n", "d", _G.sidebar_delete_node, { desc = "Delete File or Folder with Confirmation", buffer = bufnr, noremap = true, silent = true })
    vim.keymap.set("n", "D", _G.sidebar_delete_node, { desc = "Delete File or Folder with Confirmation", buffer = bufnr, noremap = true, silent = true })
    vim.keymap.set("n", "<Del>", _G.sidebar_delete_node, { desc = "Delete File or Folder with Confirmation", buffer = bufnr, noremap = true, silent = true })
    vim.keymap.set("n", "c", api.fs.copy.node, { desc = "Copy File or Folder", buffer = bufnr, noremap = true, silent = true })
    vim.keymap.set("n", "x", api.fs.cut, { desc = "Cut File or Folder", buffer = bufnr, noremap = true, silent = true })
    vim.keymap.set("n", "p", api.fs.paste, { desc = "Paste File or Folder", buffer = bufnr, noremap = true, silent = true })
    vim.keymap.set("n", "y", api.fs.copy.filename, { desc = "Copy Filename", buffer = bufnr, noremap = true, silent = true })
    vim.keymap.set("n", "Y", api.fs.copy.relative_path, { desc = "Copy Relative Path", buffer = bufnr, noremap = true, silent = true })
    vim.keymap.set("n", "R", api.tree.reload, { desc = "Refresh Explorer", buffer = bufnr, noremap = true, silent = true })
    vim.keymap.set("n", "H", api.tree.toggle_hidden_filter, { desc = "Toggle Hidden Files", buffer = bufnr, noremap = true, silent = true })
    vim.keymap.set("n", "W", api.tree.collapse_all, { desc = "Collapse All Folders", buffer = bufnr, noremap = true, silent = true })
    vim.keymap.set("n", "E", api.tree.expand_all, { desc = "Expand All Folders", buffer = bufnr, noremap = true, silent = true })

    -- Searchbar / Live Filter for Sidebar Files (/ or f or Ctrl+F to filter, F to clear)
    vim.keymap.set("n", "/", function() api.live_filter.start() end, { desc = "Filter Files in Sidebar", buffer = bufnr, noremap = true, silent = true })
    vim.keymap.set("n", "f", function() api.live_filter.start() end, { desc = "Filter Files in Sidebar", buffer = bufnr, noremap = true, silent = true })
    vim.keymap.set("n", "<C-f>", function() api.live_filter.start() end, { desc = "Filter Files in Sidebar", buffer = bufnr, noremap = true, silent = true })
    vim.keymap.set("n", "F", function() api.live_filter.clear() end, { desc = "Clear Filter in Sidebar", buffer = bufnr, noremap = true, silent = true })
    vim.keymap.set("n", "<Esc>", function()
      pcall(api.live_filter.clear)
      local ed = find_editor_win()
      if ed and vim.api.nvim_win_is_valid(ed) then
        vim.api.nvim_set_current_win(ed)
        pcall(vim.cmd, "startinsert")
      end
    end, { desc = "Clear Filter & Return to Editor", buffer = bufnr, noremap = true, silent = true })

    -- Resize Sidebar with Alt+Left / Alt+Right
    local function shrink_sb() _G.resize_sidebar(-2) end
    local function grow_sb() _G.resize_sidebar(2) end
    for _, k in ipairs({ "<M-Left>", "<A-Left>" }) do
      vim.keymap.set({ "n", "i", "v", "s" }, k, shrink_sb, { desc = "Shrink Sidebar Width", buffer = bufnr, noremap = true, silent = true })
    end
    for _, k in ipairs({ "<M-Right>", "<A-Right>" }) do
      vim.keymap.set({ "n", "i", "v", "s" }, k, grow_sb, { desc = "Grow Sidebar Width", buffer = bufnr, noremap = true, silent = true })
    end
  end

  local initial_cfg = _G.FontEngine and _G.FontEngine.get_config() or {}
  local sb_cfg = initial_cfg.sidebar or { width = 24, icon_padding = " ", indent_width = 2, chevron_style = 1, git_badge = 1 }
  local chev = (_G.FontEngine and _G.FontEngine.chevron_styles and _G.FontEngine.chevron_styles[sb_cfg.chevron_style]) or { id = "sleek", closed = "›", open = "⌄" }
  local git_opt = (_G.FontEngine and _G.FontEngine.git_badge_styles and _G.FontEngine.git_badge_styles[sb_cfg.git_badge]) or { placement = "after", show = true, style = "dot" }
  local git_glyphs = {
    unstaged = (git_opt.style == "dot") and "●" or "M",
    staged = (git_opt.style == "dot") and "●" or "A",
    unmerged = "!",
    renamed = "R",
    untracked = (git_opt.style == "dot") and "●" or "U",
    deleted = "D",
    ignored = "·",
  }
  _G.sidebar_width = tonumber(sb_cfg.width) or _G.sidebar_width or 24

  tree.setup({
    on_attach = sidebar_on_attach,
    disable_netrw = true,
    hijack_netrw = true,
    hijack_cursor = false,         -- Standard block cursor in sidebar
    sync_root_with_cwd = true,     -- Only show files and folders of directory opened in editor
    respect_buf_cwd = true,
    sort = _G.minimal_tree_sort,
    update_focused_file = {
      enable = true,
      update_root = false,
    },
    filesystem_watchers = {
      enable = true,
      debounce_delay = 250,
      ignore_dirs = {
        "node_modules",
        "%.git$",
        "%.venv$",
        "venv",
        "target",
        "build",
        "dist",
        "%.cache",
        "__pycache__",
        "%.idea",
        "%.vscode",
      },
    },
    git = {
      enable = true,
      ignore = true,
      show_on_dirs = true,
      show_on_open_dirs = false,
      timeout = 200,
    },
    diagnostics = {
      enable = true,
      show_on_dirs = true,
      show_on_open_dirs = true,
      debounce_delay = 50,
      severity = {
        min = vim.diagnostic.severity.HINT,
        max = vim.diagnostic.severity.ERROR,
      },
      icons = {
        hint = "󰌶",
        info = "󰋽",
        warning = "󰀪",
        error = "󰅚",
      },
    },
    view = {
      width = function() return _G.sidebar_width or 24 end,
      side = "left",
      signcolumn = "no",
      cursorline = true,           -- Highlights row under block cursor
      preserve_window_proportions = true,
    },
    renderer = {
      highlight_git = "name",         -- Highlights filename for git changes while preserving icon colors
      highlight_diagnostics = "name", -- Highlights filename with Red/Yellow/Blue while preserving authentic logo icon colors!
      highlight_opened_files = "name",
      root_folder_label = false,     -- Hides '..' root line so Enter never executes cd ..
      indent_width = tonumber(sb_cfg.indent_width) or 2,
      decorators = minimal_icon_decorator and {
        "Git",
        "Open",
        "Hidden",
        "Modified",
        "Bookmark",
        "Diagnostics",
        "Copied",
        minimal_icon_decorator,
        "Cut",
      } or nil,
      indent_markers = {
        enable = true,
        inline_arrows = false,
        icons = {
          corner = "└",
          edge = "│",
          item = "│",
          bottom = "─",
          none = " ",
        },
      },
      icons = {
        web_devicons = {
          file = {
            enable = true,
            color = true,
          },
          folder = {
            enable = false,
            color = true,
          },
        },
        git_placement = git_opt.placement or "after",
        modified_placement = "after",
        padding = sb_cfg.icon_padding or " ",
        symlink_arrow = " 󰁔 ",
        show = {
          file = ((_G.minimal_prefs or {}).showFileIcons ~= false),
          folder = ((_G.minimal_prefs or {}).showFolderIcons ~= false),
          folder_arrow = (chev.id ~= "hidden"),
          git = git_opt.show,
          modified = true,
          diagnostics = true,
        },
        glyphs = {
          default = "",
          symlink = "",
          bookmark = "󰆤",
          modified = "●",
          folder = {
            arrow_closed = chev.closed or "›",
            arrow_open = chev.open or "⌄",
            default = "",
            open = "",
            empty = "",
            empty_open = "",
            symlink = "",
            symlink_open = "",
          },
          git = git_glyphs,
        },
      },
    },
    filters = {
      dotfiles = not (_G.minimal_prefs.explorerShowHidden ~= false),
      custom = { "^\\.git$", "^node_modules$", "^\\.venv$", "^__pycache__$", "^\\.cache$" },
    },
    actions = {
      change_dir = {
        enable = false,            -- Prevent accidental cd ..
      },
      open_file = {
        quit_on_open = false,
        resize_window = false,     -- Keep window size stable
        window_picker = { enable = false },
      },
    },
  })

  -- Automatically wipe buffers and notify LSP when files or folders are removed
  api.events.subscribe(api.events.Event.FileRemoved, function(data)
    if data and data.fname then
      _G.wipe_buffer_for_path(data.fname, false)
      if _G.notify_lsp_file_deleted then _G.notify_lsp_file_deleted(data.fname) end
    end
  end)

  api.events.subscribe(api.events.Event.FolderRemoved, function(data)
    if data and data.folder_name then
      _G.wipe_buffer_for_path(data.folder_name, true)
      if _G.notify_lsp_file_deleted then _G.notify_lsp_file_deleted(data.folder_name) end
    end
  end)

  -- Refresh sidebar tree and notify LSP when a new file is created
  local _filecreated_reload_pending = false
  api.events.subscribe(api.events.Event.FileCreated, function(data)
    if data and data.fname then
      if not _filecreated_reload_pending then
        _filecreated_reload_pending = true
        vim.schedule(function()
          _filecreated_reload_pending = false
          pcall(api.tree.reload)
        end)
      end
      if _G.notify_lsp_watched_file then
        _G.notify_lsp_watched_file(data.fname, 1)
      end
    end
  end)

  -- Sidebar Git & Diagnostics colors (respect active light/dark theme)
  _G.apply_nvimtree_theme_highlights = function()
    local is_light = (vim.o.background == "light")
    local function diag_fg(group, fallback)
      local h = vim.api.nvim_get_hl(0, { name = group, link = false })
      return (h and h.fg) and string.format("#%06x", h.fg) or fallback
    end
    local err_c = diag_fg("DiagnosticError", is_light and "#c93048" or "#f38ba8")
    local warn_c = diag_fg("DiagnosticWarn", is_light and "#b06d09" or "#fab387")
    local info_c = diag_fg("DiagnosticInfo", is_light and "#2468c8" or "#61afef")
    local hint_c = diag_fg("DiagnosticHint", is_light and "#177d78" or "#89dceb")
    local add_c = diag_fg("GitSignsAdd", is_light and "#2d7d46" or "#a6e3a1")
    local ren_c = diag_fg("Keyword", is_light and "#7c47c2" or "#cba6f7")

    vim.api.nvim_set_hl(0, "NvimTreeDiagnosticErrorFileHLGroup", { fg = err_c, bold = true })
    vim.api.nvim_set_hl(0, "NvimTreeDiagnosticWarnFileHLGroup", { fg = warn_c, bold = true })
    vim.api.nvim_set_hl(0, "NvimTreeDiagnosticInfoFileHLGroup", { fg = info_c, bold = true })
    vim.api.nvim_set_hl(0, "NvimTreeDiagnosticHintFileHLGroup", { fg = hint_c, bold = true })
    vim.api.nvim_set_hl(0, "NvimTreeDiagnosticErrorIconHLGroup", { fg = err_c })
    vim.api.nvim_set_hl(0, "NvimTreeDiagnosticWarnIconHLGroup", { fg = warn_c })
    vim.api.nvim_set_hl(0, "NvimTreeDiagnosticInfoIconHLGroup", { fg = info_c })
    vim.api.nvim_set_hl(0, "NvimTreeDiagnosticHintIconHLGroup", { fg = hint_c })
    vim.api.nvim_set_hl(0, "NvimTreeDiagnosticError", { fg = err_c })
    vim.api.nvim_set_hl(0, "NvimTreeDiagnosticWarn", { fg = warn_c })
    vim.api.nvim_set_hl(0, "NvimTreeDiagnosticInfo", { fg = info_c })
    vim.api.nvim_set_hl(0, "NvimTreeDiagnosticHint", { fg = hint_c })
    vim.api.nvim_set_hl(0, "NvimTreeGitDirty", { fg = warn_c, bold = true })
    vim.api.nvim_set_hl(0, "NvimTreeGitStaged", { fg = add_c, bold = true })
    vim.api.nvim_set_hl(0, "NvimTreeGitNew", { fg = add_c, bold = true })
    vim.api.nvim_set_hl(0, "NvimTreeGitDeleted", { fg = err_c })
    vim.api.nvim_set_hl(0, "NvimTreeGitRenamed", { fg = ren_c })

    -- Sidebar selection/cursor line: derived from the active theme (mix of
    -- Normal background and an accent) so it changes per theme, but shifted
    -- so it is never identical to the editor's Visual selection color.
    local function hex_to_rgb(h)
      h = (h or ""):gsub("#", "")
      if #h ~= 6 then return nil end
      return tonumber(h:sub(1,2),16), tonumber(h:sub(3,4),16), tonumber(h:sub(5,6),16)
    end
    local function rgb_to_hex(r,g,b)
      r = math.max(0, math.min(255, math.floor(r+0.5)))
      g = math.max(0, math.min(255, math.floor(g+0.5)))
      b = math.max(0, math.min(255, math.floor(b+0.5)))
      return string.format("#%02x%02x%02x", r, g, b)
    end
    local function mix(h1, h2, t)
      local r1,g1,b1 = hex_to_rgb(h1)
      local r2,g2,b2 = hex_to_rgb(h2)
      if not r1 or not r2 then return h1 end
      return rgb_to_hex(r1*(1-t)+r2*t, g1*(1-t)+g2*t, b1*(1-t)+b2*t)
    end

    local vis_hl = vim.api.nvim_get_hl(0, { name = "Visual", link = false })
    local norm_hl = vim.api.nvim_get_hl(0, { name = "Normal", link = false })
    local fn_hl = vim.api.nvim_get_hl(0, { name = "Function", link = false })
    local kw_hl = vim.api.nvim_get_hl(0, { name = "Keyword", link = false })
    local vis_bg = (vis_hl and vis_hl.bg) and string.format("#%06x", vis_hl.bg) or (is_light and "#dce4f0" or "#3e4451")
    local norm_bg = (norm_hl and norm_hl.bg) and string.format("#%06x", norm_hl.bg) or (is_light and "#f6f4ef" or "#1e222a")
    local norm_fg = (norm_hl and norm_hl.fg) and string.format("#%06x", norm_hl.fg) or (is_light and "#1e2430" or "#e2ebf5")
    local accent = (fn_hl and fn_hl.fg) and string.format("#%06x", fn_hl.fg)
      or (kw_hl and kw_hl.fg) and string.format("#%06x", kw_hl.fg)
      or (is_light and "#2468c8" or "#61afef")

    -- Theme-aware tint: subtle when unfocused, distinct accent tint when focused
    -- so the user always knows whether focus is in the sidebar vs editor.
    local sidebar_sel_bg_unfocused = mix(norm_bg, accent, is_light and 0.05 or 0.07)
    if sidebar_sel_bg_unfocused:lower() == vis_bg:lower() then
      sidebar_sel_bg_unfocused = mix(norm_bg, accent, is_light and 0.10 or 0.12)
    end
    if sidebar_sel_bg_unfocused:lower() == vis_bg:lower() then
      sidebar_sel_bg_unfocused = is_light and "#eef2f7" or "#252a33"
    end
    local sidebar_sel_bg_focused = mix(norm_bg, accent, is_light and 0.17 or 0.22)
    if sidebar_sel_bg_focused:lower() == vis_bg:lower() then
      sidebar_sel_bg_focused = mix(norm_bg, accent, is_light and 0.24 or 0.28)
    end
    _G._sidebar_sel_bg_unfocused = sidebar_sel_bg_unfocused
    _G._sidebar_sel_bg_focused = sidebar_sel_bg_focused
    _G._sidebar_accent_fg = accent
    local is_sb_focused = (vim.bo.filetype == "NvimTree")
    local sidebar_sel_bg = is_sb_focused and sidebar_sel_bg_focused or sidebar_sel_bg_unfocused

    vim.api.nvim_set_hl(0, "NvimTreeCursorLine", { bg = sidebar_sel_bg })
    vim.api.nvim_set_hl(0, "NvimTreeCursorLineNr", { bg = sidebar_sel_bg })
    pcall(vim.api.nvim_set_hl, 0, "NvimTreeCursor", { bg = sidebar_sel_bg })
    pcall(vim.api.nvim_set_hl, 0, "NvimTreeSelectedFile", { bg = sidebar_sel_bg, fg = norm_fg, bold = true })
    pcall(vim.api.nvim_set_hl, 0, "NvimTreeSelectedFileHL", { bg = sidebar_sel_bg, fg = norm_fg, bold = true })

    -- Terminal tab winbar highlights (theme-aware, distinct from editor selection).
    local term_sel_bg = mix(norm_bg, accent, is_light and 0.22 or 0.30)
    local term_bg = mix(norm_bg, norm_fg, is_light and 0.06 or 0.10)
    local term_fg = is_light and "#354052" or "#a0aab8"
    local term_sel_fg = is_light and "#111827" or "#f0f4f8"
    -- keep selected terminal tab clearly different from editor Visual
    if term_sel_bg:lower() == vis_bg:lower() then
      term_sel_bg = mix(norm_bg, accent, is_light and 0.34 or 0.42)
    end
    vim.api.nvim_set_hl(0, "MinimalTermTabSelected", { bg = term_sel_bg, fg = term_sel_fg, bold = true })
    vim.api.nvim_set_hl(0, "MinimalTermTab", { bg = term_bg, fg = term_fg })
    vim.api.nvim_set_hl(0, "MinimalTermTabCloseSel", { bg = term_sel_bg, fg = is_light and "#b42334" or "#f38ba8" })
    vim.api.nvim_set_hl(0, "MinimalTermTabClose", { bg = term_bg, fg = term_fg })
  end
  _G.apply_nvimtree_theme_highlights()
  if _G.reapply_all_icon_colors then
    _G.reapply_all_icon_colors()
  end

  -- Normalize external startup targets (file:// URIs, ~, quotes, C:\, relative)
  local function clean_startup_target(raw)
    if _G.resolve_input_path then
      return _G.resolve_input_path(raw)
    end
    return raw or ""
  end

  local function find_root_for_file(abs_file)
    local fdir = vim.fn.fnamemodify(abs_file, ":h")
    -- Climb to nearest existing ancestor directory when creating a new nested path
    local probe = fdir
    while probe and probe ~= "" and vim.fn.isdirectory(probe) ~= 1 do
      local parent = vim.fn.fnamemodify(probe, ":h")
      if not parent or parent == "" or parent == probe then break end
      probe = parent
    end
    if vim.fn.isdirectory(probe) ~= 1 then
      return _G.normalize_dir_path and _G.normalize_dir_path(vim.fn.getcwd()) or vim.fn.getcwd()
    end
    local git_hit = vim.fs.find(".git", { path = probe, upward = true })[1]
    if git_hit then
      return vim.fn.fnamemodify(git_hit, ":h")
    end
    return _G.normalize_dir_path and _G.normalize_dir_path(probe) or probe
  end

  local function norm_buf_abs(buf)
    if not buf or not vim.api.nvim_buf_is_valid(buf) then return "" end
    local n = vim.api.nvim_buf_get_name(buf)
    if n == "" then return "" end
    return clean_startup_target(n)
  end

  -- Automatically open sidebar on startup
  local function open_sidebar_on_startup(data)
    local target = clean_startup_target((data and data.file) or "")
    if (target == "" or target:match("NvimTree")) and vim.fn.argc() > 0 then
      target = clean_startup_target(vim.fn.argv(0) or "")
    end

    local is_dir = false
    local dir_path = nil

    if target ~= "" and vim.fn.isdirectory(target) == 1 then
      is_dir = true
      dir_path = _G.normalize_dir_path and _G.normalize_dir_path(target) or vim.fn.fnamemodify(target, ":p"):gsub("/+$", "")
    elseif target == "." then
      is_dir = true
      dir_path = vim.fn.getcwd()
    elseif target:match("NvimTree") or (vim.bo and vim.bo.filetype == "NvimTree") then
      if vim.fn.argc() > 0 then
        local arg0 = clean_startup_target(vim.fn.argv(0) or "")
        if arg0 ~= "" and vim.fn.isdirectory(arg0) == 1 then
          is_dir = true
          dir_path = _G.normalize_dir_path and _G.normalize_dir_path(arg0) or vim.fn.fnamemodify(arg0, ":p"):gsub("/+$", "")
        elseif arg0 == "" then
          is_dir = true
          dir_path = vim.fn.getcwd()
        else
          target = arg0
        end
      else
        is_dir = true
        dir_path = vim.fn.getcwd()
      end
    end

    if is_dir and dir_path then
      vim.g.explicit_workspace_opened = true
      pcall(vim.cmd.cd, dir_path)

      -- Find project entry file
      local entry = nil
      for _, cand in ipairs({
        "index.html", "main.py", "app.py", "index.js", "index.ts",
        "App.tsx", "App.jsx", "src/index.html", "src/main.py", "src/app.py",
        "src/App.tsx", "src/App.jsx", "src/index.js", "src/index.ts",
        "package.json", "README.md", "Cargo.toml", "go.mod", "Makefile"
      }) do
        local full = dir_path .. "/" .. cand
        if vim.fn.filereadable(full) == 1 then
          entry = full
          break
        end
      end

      -- If no standard entry file, check for top-level non-hidden files
      if not entry then
        local ok_scan, handle = pcall(vim.uv.fs_scandir, dir_path)
        if ok_scan and handle then
          local cand_files = {}
          while true do
            local name, t = vim.uv.fs_scandir_next(handle)
            if not name then break end
            if t == "file" and not name:match("^%.") then
              table.insert(cand_files, name)
            end
          end
          table.sort(cand_files, _G.minimal_natural_name_less)
          if #cand_files > 0 then
            entry = dir_path .. "/" .. cand_files[1]
          end
        end
      end

      -- Open nvim-tree rooted at the directory
      pcall(api.tree.change_root, dir_path)
      pcall(api.tree.open, { focus = false })

      -- Ensure an editor window exists alongside NvimTree
      local ed = find_editor_win()
      if not ed or not vim.api.nvim_win_is_valid(ed) then
        vim.cmd("silent! rightbelow vsplit")
        ed = vim.api.nvim_get_current_win()
      end
      vim.api.nvim_set_current_win(ed)

      if entry then
        vim.cmd("silent! edit " .. vim.fn.fnameescape(entry))
        if vim.bo.filetype == "" then pcall(vim.cmd, "filetype detect") end
        pcall(vim.cmd, "startinsert")
      else
        if _G.open_homescreen then
          _G.open_homescreen()
        end
      end

      -- Synchronous: deferring this past first paint makes the sidebar
      -- pop in and shift the editor (visible startup blink).
      local tree_win = api.tree.winid()
      if tree_win and vim.api.nvim_win_is_valid(tree_win) then
        if vim.api.nvim_win_is_valid(tree_win) and vim.api.nvim_win_get_width(tree_win) ~= (_G.sidebar_width or 24) then pcall(vim.api.nvim_win_set_width, tree_win, _G.sidebar_width or 24) end
      end
      local editor = find_editor_win()
      if editor and vim.api.nvim_win_is_valid(editor) then
        vim.api.nvim_set_current_win(editor)
        if entry then pcall(vim.cmd, "startinsert") end
      end
      return
    elseif vim.fn.argc() > 0 then
      vim.g.explicit_workspace_opened = true
      local arg_file = clean_startup_target(vim.fn.argv(0) or "")
      local abs_file = (arg_file ~= "") and clean_startup_target(arg_file) or ""
      local target_root = (abs_file ~= "") and find_root_for_file(abs_file) or vim.fn.getcwd()
      if target_root ~= "" and vim.fn.isdirectory(target_root) == 1 then
        pcall(vim.cmd.cd, target_root)
      end

      -- Ensure editor shows the requested file immediately before deferring tree population
      local ed = find_editor_win()
      if not ed or not vim.api.nvim_win_is_valid(ed) then
        vim.cmd("silent! rightbelow vsplit")
        ed = vim.api.nvim_get_current_win()
      end
      vim.api.nvim_set_current_win(ed)
      local ed_buf = vim.api.nvim_win_get_buf(ed)
      if abs_file ~= "" then
        local raw_name = vim.api.nvim_buf_get_name(ed_buf)
        if raw_name == "" or raw_name:match("^file://") or norm_buf_abs(ed_buf) ~= abs_file then
          pcall(vim.cmd, "silent! edit " .. vim.fn.fnameescape(abs_file))
          if raw_name:match("^file://") and vim.api.nvim_buf_is_valid(ed_buf) then
            pcall(vim.api.nvim_buf_delete, ed_buf, { force = true })
          end
        end
        if vim.bo.filetype == "" then pcall(vim.cmd, "filetype detect") end
      end
      pcall(vim.cmd, "startinsert")

      -- Synchronous: deferring the tree open past first paint makes the
      -- sidebar pop in and shift the editor (visible startup blink).
      do
        vim.g.minimal_ignore_tree_stopinsert = true
        if target_root ~= "" and vim.fn.isdirectory(target_root) == 1 then
          pcall(api.tree.change_root, target_root)
        end
        pcall(api.tree.open, { focus = false, find_file = false })
        if abs_file ~= "" and vim.fn.filereadable(abs_file) == 1 then
          pcall(api.tree.find_file, { buf = abs_file, focus = false })
        end
        vim.g.minimal_ignore_tree_stopinsert = false

        local tree_win = api.tree.winid()
        if tree_win and vim.api.nvim_win_is_valid(tree_win) then
          if vim.api.nvim_win_is_valid(tree_win) and vim.api.nvim_win_get_width(tree_win) ~= (_G.sidebar_width or 24) then pcall(vim.api.nvim_win_set_width, tree_win, _G.sidebar_width or 24) end
        end
        local cur_ed = find_editor_win()
        if cur_ed and vim.api.nvim_win_is_valid(cur_ed) then
          vim.api.nvim_set_current_win(cur_ed)
          local cur_buf = vim.api.nvim_win_get_buf(cur_ed)
          if vim.bo[cur_buf].buftype == "" and vim.bo[cur_buf].filetype ~= "NvimTree"
             and not vim.b[cur_buf].is_renaming and not vim.b[cur_buf].is_picker
             and vim.fn.mode() ~= "i" and vim.fn.mode() ~= "s" then
            pcall(vim.cmd, "startinsert")
          end
        end
      end
      return
    else
      -- Deferred to restore_session() so restored workspace root is loaded first
      return
    end
  end

  _G.safe_autocmd({ "VimEnter" }, { callback = open_sidebar_on_startup })
  if vim.v.vim_did_enter == 1 then
    open_sidebar_on_startup({ file = vim.fn.argv(0) or "" })
  end

  -- Enforce compact width & track sidebar visibility whenever opened/closed
  api.events.subscribe(api.events.Event.TreeOpen, function()
    vim.g.minimal_sidebar_open = true
  end)

  api.events.subscribe(api.events.Event.TreeClose, function()
    if not vim.g.minimal_is_quitting then
      vim.g.minimal_sidebar_open = false
    end
  end)

  -- Strictly lock compact sidebar width across all window and display resize events
  local locking_sidebar_width = false
  _G.safe_autocmd({ "VimResized", "WinResized" }, {
    callback = function()
      if locking_sidebar_width then return end
      if api.tree.is_visible() then
        local tw = api.tree.winid()
        local target_w = _G.sidebar_width or 24
        if tw and vim.api.nvim_win_is_valid(tw) and vim.api.nvim_win_get_width(tw) ~= target_w then
          locking_sidebar_width = true
          pcall(vim.api.nvim_win_set_width, tw, target_w)
          locking_sidebar_width = false
        end
      end
    end,
  })

  -- Close editor cleanly when only the sidebar remains
  _G.safe_autocmd("QuitPre", {
    callback = function()
      local tree_wins = {}
      local floating_wins = {}
      local wins = vim.api.nvim_list_wins()
      for _, w in ipairs(wins) do
        local bufname = vim.api.nvim_buf_get_name(vim.api.nvim_win_get_buf(w))
        if bufname:match("NvimTree_") ~= nil then
          table.insert(tree_wins, w)
        end
        if vim.api.nvim_win_get_config(w).relative ~= "" then
          table.insert(floating_wins, w)
        end
      end
      local cur = vim.api.nvim_get_current_win()
      if 1 == #wins - #floating_wins - #tree_wins then
        for _, w in ipairs(tree_wins) do
          if w ~= cur and vim.api.nvim_win_is_valid(w) then
            pcall(vim.api.nvim_win_close, w, true)
          end
        end
      end
    end,
  })
end

-- 16. Top Tabs / Opened Files Bar (bufferline.nvim)
packadd_safe("nvim-web-devicons")
packadd_safe("bufferline.nvim")
local ok_bufferline, bufferline = pcall(require, "bufferline")
if ok_bufferline then
  local function get_bufferline_theme_highlights()
    local is_light = (vim.o.background == "light")
    local norm = vim.api.nvim_get_hl(0, { name = "Normal", link = false })
    local sl = vim.api.nvim_get_hl(0, { name = "StatusLine", link = false })
    local comm = vim.api.nvim_get_hl(0, { name = "Comment", link = false })
    local fn_h = vim.api.nvim_get_hl(0, { name = "Function", link = false })
    local warn_h = vim.api.nvim_get_hl(0, { name = "WarningMsg", link = false })
    local border_h = vim.api.nvim_get_hl(0, { name = "FloatBorder", link = false })

    local hex = function(h, key, fallback)
      return (h and h[key]) and string.format("#%06x", h[key]) or fallback
    end

    local norm_fg = hex(norm, "fg", is_light and "#16191f" or "#ffffff")
    local sel_bg = hex(norm, "bg", is_light and "#fafbfd" or "#282c34")
    local bar_bg = is_light and "#eff2f7" or "#14161b"
    local tab_bg = is_light and "#e6ebf4" or "#1c1f24"
    local muted_fg = hex(comm, "fg", is_light and "#525b68" or "#6c7086")
    local close_sel_fg = is_light and "#2f3540" or "#abb2bf"
    local accent_fg = hex(fn_h, "fg", is_light and "#0052cc" or "#61afef")
    local mod_fg = hex(warn_h, "fg", is_light and "#944a00" or "#fab387")
    local sep_fg = hex(border_h, "fg", is_light and "#dce2ec" or "#1c1f26")

    -- Sidebar header text color (theme-aware)
    local sidebar_header_fg = is_light and "#2c313c" or "#ffffff"

    return {
      fill = { bg = bar_bg },
      background = { fg = muted_fg, bg = "NONE" },
      buffer_visible = { fg = muted_fg, bg = "NONE" },
      buffer_selected = { fg = is_light and norm_fg or "#ffffff", bg = "NONE", bold = true, italic = false, underline = false },
      close_button = { fg = muted_fg, bg = "NONE" },
      close_button_visible = { fg = muted_fg, bg = "NONE" },
      close_button_selected = { fg = close_sel_fg, bg = "NONE" },
      modified = { fg = mod_fg, bg = "NONE" },
      modified_visible = { fg = mod_fg, bg = "NONE" },
      modified_selected = { fg = mod_fg, bg = "NONE" },
      tab_selected = { fg = norm_fg, bg = "NONE", bold = true },
      separator = { fg = bar_bg, bg = "NONE" },
      separator_selected = { fg = bar_bg, bg = "NONE" },
      offset_separator = { fg = sep_fg, bg = bar_bg },
      indicator_selected = { fg = accent_fg, bg = "NONE" },
    }
  end

  -- Git header probe without blocking the UI thread: async vim.system + TTL cache.
  local git_header_cache = {}
  local git_probe_inflight = {}
  local git_cache_ttl = (vim.fn.has("win32") == 1) and 10 or 5
  local last_sidebar_header_text = nil
  local last_sidebar_is_git = nil

  local function apply_sidebar_header_ui(header_text, is_git)
    if header_text ~= last_sidebar_header_text then
      last_sidebar_header_text = header_text
      _G.setup_bufferline_with_header(header_text)
    end
    if is_git ~= last_sidebar_is_git then
      last_sidebar_is_git = is_git
      local fg = is_git and ((vim.o.background == "light") and "#2f7d4f" or "#7ee787") or ((vim.o.background == "light") and "#2c313c" or "#ffffff")
      pcall(vim.api.nvim_set_hl, 0, "sidebar_header", { fg = fg, bold = true })
    end
  end

  local function format_sidebar_header(cwd, git_info)
    local name = vim.fn.fnamemodify(cwd, ":t")
    if name == "" or name == "/" then name = cwd end
    local branch = ""
    if git_info and git_info.is_git and git_info.branch and git_info.branch ~= "" then
      branch = "   " .. vim.trim(git_info.branch)
    end
    local sw = (_G.sidebar_width or 24) - 4
    local total = vim.fn.strdisplaywidth(name) + vim.fn.strdisplaywidth(branch)
    local pad = math.max(1, sw - total)
    return name .. string.rep(" ", pad) .. branch
  end

  local function git_header_info(cwd, on_async_ready)
    if not cwd or cwd == "" or vim.fn.isdirectory(cwd) ~= 1 then
      return { is_git = false, branch = "", t = os.time() }
    end
    local hit = git_header_cache[cwd]
    local now = os.time()
    if hit and (now - (hit.t or 0)) < git_cache_ttl then
      return hit
    end
    if vim.system and on_async_ready then
      if not git_probe_inflight[cwd] then
        git_probe_inflight[cwd] = true
        vim.system({ "git", "-C", cwd, "rev-parse", "--abbrev-ref", "HEAD" }, { text = true }, function(res)
          git_probe_inflight[cwd] = nil
          local info = {
            is_git = (res.code == 0),
            branch = (res.code == 0 and res.stdout) and vim.trim(res.stdout) or "",
            t = os.time(),
          }
          git_header_cache[cwd] = info
          vim.schedule(function()
            on_async_ready(info)
          end)
        end)
      end
      return hit or { is_git = false, branch = "", t = 0 }
    end
    -- No synchronous spawn fallback: serve stale cache (or empty) and let
    -- the async probe populate; refresh_sidebar_header re-renders on ready.
    return hit or { is_git = false, branch = "", t = 0 }
  end
  _G.invalidate_git_header_cache = function() git_header_cache = {} end

  _G.sidebar_header_text = function()
    local cwd = (_G.safe_getcwd and _G.safe_getcwd()) or vim.fn.getcwd()
    return format_sidebar_header(cwd, git_header_info(cwd, function()
      if _G.refresh_sidebar_header then pcall(_G.refresh_sidebar_header) end
    end))
  end

  _G.setup_bufferline_with_header = function(header_text)
    bufferline.setup({
      options = {
        mode = "buffers",
        style_preset = (((_G.minimal_prefs or {}).tabBarStyle == "slim") and bufferline.style_preset.minimal or bufferline.style_preset.default),
        themable = true,
        numbers = "none",
        close_command = function(bufnr) _G.close_buffer(bufnr) end,
        right_mouse_command = nil,
        left_mouse_command = function(bufnr)
          local ed = find_editor_win()
          if ed then vim.api.nvim_set_current_win(ed) end
          if bufnr and vim.api.nvim_buf_is_valid(bufnr) then
            pcall(vim.api.nvim_set_current_buf, bufnr)
            pcall(vim.cmd, "startinsert")
          end
        end,
        middle_mouse_command = function(bufnr) _G.close_buffer(bufnr) end,
        indicator = {
          style = "none",
        },
        buffer_close_icon = "󰅖",
        modified_icon = "●",
        close_icon = "",
        left_trunc_marker = "‹",
        right_trunc_marker = "›",
        max_name_length = 40,
        max_prefix_length = 12,
        tab_size = 34,
        diagnostics = false,
        offsets = {
          {
            filetype = "NvimTree",
            text = header_text,
            highlight = "sidebar_header",
            text_align = "left",
            separator = true,
          },
        },
        color_icons = true,
        get_element_icon = function(element)
          local fname = vim.fn.fnamemodify(element.path, ":t")
          local ext = vim.fn.fnamemodify(element.path, ":e")
          local ok_m, m_icons = pcall(require, "minimal_icons")
          if ok_m then
            return m_icons.resolve_file_icon(fname, ext, element.filetype)
          end
          local ok_d, d = pcall(require, "nvim-web-devicons")
          if not ok_d then return end
          local icon, hl = d.get_icon(fname, ext, { default = true })
          return icon, hl or "DevIconDefault"
        end,
        show_buffer_icons = ((_G.minimal_prefs or {}).showFileIcons ~= false),
        show_buffer_close_icons = ((_G.minimal_prefs or {}).tabBarStyle ~= "slim"),
        show_close_icon = false,
        show_tab_indicators = ((_G.minimal_prefs or {}).tabBarStyle ~= "slim"),
        persist_buffer_sort = true,
        separator_style = (((_G.minimal_prefs or {}).tabBarStyle == "slim") and "thin" or "none"),
        enforce_regular_tabs = false,
        always_show_bufferline = true,
        auto_toggle_bufferline = false,
        custom_filter = function(buf_number)
          local ft = vim.bo[buf_number].filetype
          local bt = vim.bo[buf_number].buftype
          if ft == "NvimTree" or ft == "minimal_home" or bt == "terminal" then return false end
          if vim.b[buf_number].is_picker or vim.b[buf_number].is_homescreen then return false end
          local name = vim.api.nvim_buf_get_name(buf_number)
          if name:match("NvimTree_") then return false end
          return true
        end,
        hover = {
          enabled = true,
          delay = 200,
          reveal = { "close" },
        },
      },
      highlights = get_bufferline_theme_highlights,
    })
  end

  _G.refresh_sidebar_header = function()
    local cwd = (_G.safe_getcwd and _G.safe_getcwd()) or vim.fn.getcwd()
    local git_info = git_header_info(cwd, function(async_info)
      local cur_cwd = (_G.safe_getcwd and _G.safe_getcwd()) or vim.fn.getcwd()
      if cur_cwd == cwd then
        apply_sidebar_header_ui(format_sidebar_header(cwd, async_info), async_info.is_git)
      end
    end)
    apply_sidebar_header_ui(format_sidebar_header(cwd, git_info), git_info.is_git)
  end

  last_sidebar_header_text = _G.sidebar_header_text()
  _G.setup_bufferline_with_header(last_sidebar_header_text)

  -- Refresh sidebar header (cwd basename + git branch) on directory/focus changes
  local header_refresh_timer = (vim.uv or vim.loop).new_timer()
  local header_refresh_cb = vim.schedule_wrap(function() _G.refresh_sidebar_header() end)
  _G.safe_autocmd({ "DirChanged", "VimEnter", "BufEnter", "FocusGained" }, {
    callback = function(args)
      if args and args.event == "DirChanged" and _G.invalidate_git_header_cache then
        _G.invalidate_git_header_cache()
      end
      if header_refresh_timer then
        pcall(header_refresh_timer.stop, header_refresh_timer)
        pcall(header_refresh_timer.start, header_refresh_timer, 300, 0, header_refresh_cb)
      end
    end,
  })

  -- Sync BufferLine & slim separators with the active theme (light or dark)
  _G.apply_bufferline_theme_highlights = function()
    local is_light = (vim.o.background == "light")
    local border_h = vim.api.nvim_get_hl(0, { name = "FloatBorder", link = false })
    local sep_fg = (border_h and border_h.fg) and string.format("#%06x", border_h.fg) or (is_light and "#dce2ec" or "#2c313c")

    local ok_bl_cfg, bl_cfg = pcall(require, "bufferline.config")
    if ok_bl_cfg and bl_cfg.update_highlights then
      pcall(bl_cfg.update_highlights)
    end
    local hls = get_bufferline_theme_highlights()
    local ok_bl_hl, bl_hl = pcall(require, "bufferline.highlights")
    if ok_bl_hl then
      for name, opts in pairs(hls) do
        vim.api.nvim_set_hl(0, bl_hl.generate_name(name), opts)
      end
    end

    vim.api.nvim_set_hl(0, "WinSeparator", { fg = sep_fg, bg = "NONE", bold = false })
    vim.api.nvim_set_hl(0, "VertSplit", { fg = sep_fg, bg = "NONE", bold = false })
    vim.api.nvim_set_hl(0, "NvimTreeWinSeparator", { fg = sep_fg, bg = "NONE", bold = false })
    vim.api.nvim_set_hl(0, "sidebar_header", { fg = is_light and "#2c313c" or "#ffffff", bold = true })
  end

  _G.safe_autocmd({ "ColorScheme", "VimEnter" }, {
    callback = function()
      local _started = _G._minimal_theme_apply_started_at
      if _G._minimal_theme_applying and _started and ((vim.uv or vim.loop).now() - _started) < 2000 then
        return
      end
      vim.schedule(function()
        if _G.apply_bufferline_theme_highlights then
          _G.apply_bufferline_theme_highlights()
        end
        if _G.reapply_all_icon_colors then
          _G.reapply_all_icon_colors()
        end
      end)
    end,
  })
  end
end -- end _G.ensure_ui_chrome

-- ensure_ui_chrome is invoked synchronously at the end of this module
-- (see bottom): chrome must exist before first paint or the sidebar
-- opening shifts the editor horizontally after the first frame.

-- Track file disk presence on read & write
_G.safe_autocmd({ "BufReadPost", "BufWritePost" }, {
  callback = function(args)
    if args.buf and vim.api.nvim_buf_is_valid(args.buf) then
      local n = vim.api.nvim_buf_get_name(args.buf)
      if n ~= "" and (vim.uv or vim.loop).fs_stat(n) then
        local was_on_disk = vim.b[args.buf].was_on_disk
        vim.b[args.buf].was_on_disk = true
        if args.event == "BufWritePost" and vim.bo[args.buf].buftype == "" and _G.notify_lsp_watched_file then
          _G.notify_lsp_watched_file(n, was_on_disk and 2 or 1)
        end
      end
    end
  end,
})

-- Auto-sync open buffers when returning to editor or switching buffers
-- Schedule on BufEnter so wiping deleted buffers never invalidates event.buf for downstream BufEnter hooks (e.g. nvim-tree)
_G.safe_autocmd({ "FocusGained", "TermLeave", "TermClose" }, {
  callback = function()
    if not vim.g.minimal_is_quitting and _G.sync_buffers_with_disk then
      _G.sync_buffers_with_disk()
    end
  end,
})
-- Continuous background sync timer (3s interval, non-blocking check of open buffers only)
local disk_sync_timer = (vim.uv or vim.loop).new_timer()
if disk_sync_timer then
  disk_sync_timer:start(2000, 3000, vim.schedule_wrap(function()
    if not vim.g.minimal_is_quitting and _G.sync_buffers_with_disk then
      _G.sync_buffers_with_disk()
    end
  end))
end

-- Tab Position Reordering (VS Code style) & User Commands
_G.move_tab_left = function()
  local ok, bl = pcall(require, "bufferline")
  if ok and bl.move then
    bl.move(-1)
  end
end

_G.move_tab_right = function()
  local ok, bl = pcall(require, "bufferline")
  if ok and bl.move then
    bl.move(1)
  end
end

_G.move_tab_to = function(pos)
  local num = tonumber(pos)
  if not num then return end
  local ok, bl = pcall(require, "bufferline")
  if ok and bl.move_to then
    bl.move_to(num)
  end
end

vim.api.nvim_create_user_command("TabMoveLeft", function() _G.move_tab_left() end, { desc = "Move active tab left" })
vim.api.nvim_create_user_command("TabMoveRight", function() _G.move_tab_right() end, { desc = "Move active tab right" })
vim.api.nvim_create_user_command("TabMove", function(opts) _G.move_tab_to(opts.args) end, { nargs = 1, desc = "Move active tab to position n" })
vim.api.nvim_create_user_command("BufferMove", function(opts) _G.move_tab_to(opts.args) end, { nargs = 1, desc = "Move active buffer to position n" })
vim.api.nvim_create_user_command("BufferLineMovePrev", function() _G.move_tab_left() end, { desc = "Move active tab left" })
vim.api.nvim_create_user_command("BufferLineMoveNext", function() _G.move_tab_right() end, { desc = "Move active tab right" })

-- Toggle opened files inside editor like VS Code (follows visual bufferline order)
_G.tab_next = function()
  local ok, bl = pcall(require, "bufferline")
  if ok and bl.cycle then
    bl.cycle(1)
    if vim.bo.buftype == "" and vim.bo.filetype ~= "NvimTree" then
      pcall(vim.cmd, "startinsert")
    end
    return
  end
  local bufs = get_listed_editor_bufs()
  if #bufs <= 1 then return end
  local cur = vim.api.nvim_get_current_buf()
  local idx = 1
  for i, b in ipairs(bufs) do
    if b == cur then idx = i break end
  end
  local next_idx = (idx % #bufs) + 1
  local target = bufs[next_idx]
  if target and vim.api.nvim_buf_is_valid(target) then
    pcall(vim.api.nvim_set_current_buf, target)
    pcall(vim.cmd, "startinsert")
  end
end

_G.tab_prev = function()
  local ok, bl = pcall(require, "bufferline")
  if ok and bl.cycle then
    bl.cycle(-1)
    if vim.bo.buftype == "" and vim.bo.filetype ~= "NvimTree" then
      pcall(vim.cmd, "startinsert")
    end
    return
  end
  local bufs = get_listed_editor_bufs()
  if #bufs <= 1 then return end
  local cur = vim.api.nvim_get_current_buf()
  local idx = 1
  for i, b in ipairs(bufs) do
    if b == cur then idx = i break end
  end
  local prev_idx = idx - 1
  if prev_idx < 1 then prev_idx = #bufs end
  local target = bufs[prev_idx]
  if target and vim.api.nvim_buf_is_valid(target) then
    pcall(vim.api.nvim_set_current_buf, target)
    pcall(vim.cmd, "startinsert")
  end
end

_G.is_unnamed_unsaved = function(bufnr)
  if not bufnr or not vim.api.nvim_buf_is_valid(bufnr) then return false end
  if vim.bo[bufnr].buftype ~= "" or not vim.bo[bufnr].modified then return false end
  if vim.api.nvim_buf_get_name(bufnr) ~= "" then return false end
  local lines = vim.api.nvim_buf_get_lines(bufnr, 0, -1, false)
  return (#lines > 1) or (#lines == 1 and lines[1] ~= "")
end

-- Close active file from editor (Ctrl+W) with unsaved untitled buffer guard
_G.close_buffer = function(bufnr, opts)
  opts = opts or {}
  bufnr = bufnr or vim.api.nvim_get_current_buf()
  if vim.bo[bufnr].filetype == "NvimTree" then return end
  if vim.bo[bufnr].filetype == "minimal_home" or vim.b[bufnr].is_homescreen then return end
  if vim.bo[bufnr].buftype == "terminal" then
    _G.toggle_terminal()
    return
  end

  if not opts.force and _G.is_unnamed_unsaved(bufnr) and _G.minimal_confirm then
    _G.minimal_confirm({
      title = "Unsaved File",
      message = "Untitled buffer has unsaved changes.",
      choices = {
        { label = "Save As...", key = "s", hl = "DiagnosticOk" },
        { label = "Discard", key = "d", hl = "DiagnosticError" },
        { label = "Cancel", key = "c", hl = "Comment" },
      },
      default_idx = 1,
    }, function(idx)
      if idx == 1 then
        if _G.save_file_as then _G.save_file_as(bufnr) end
      elseif idx == 2 then
        _G.close_buffer(bufnr, { force = true })
      end
    end)
    return
  end

  if vim.bo[bufnr].modified and vim.bo[bufnr].buftype == "" then
    local name = vim.api.nvim_buf_get_name(bufnr)
    if name ~= "" and (vim.fn.filereadable(name) == 1 or vim.fn.filewritable(vim.fn.fnamemodify(name, ":h")) == 2) then
      vim.api.nvim_buf_call(bufnr, function()
        pcall(vim.cmd, "silent! noautocmd write")
      end)
    end
  end

  local bufs = get_listed_editor_bufs()
  if #bufs > 1 then
    if bufnr == vim.api.nvim_get_current_buf() then
      _G.tab_prev()
    end
    vim.bo[bufnr].buflisted = false
    pcall(vim.cmd, "silent! bdelete! " .. bufnr)
    vim.cmd("startinsert")
  else
    vim.bo[bufnr].buflisted = false
    pcall(vim.cmd, "silent! bdelete! " .. bufnr)
    if _G.open_homescreen then
      _G.open_homescreen()
    else
      vim.cmd("enew")
      vim.cmd("startinsert")
    end
  end
end


-- =============================================================================
-- SESSION PERSISTENCE & COMPREHENSIVE AUTOSAVE (VS Code Continuous Workflow)
-- =============================================================================
local session_file = vim.fn.stdpath("state") .. "/last_session.json"
local crash_flag_file = vim.fn.stdpath("state") .. "/minimal_crash_flag"
_G.minimal_crash_flag_file = crash_flag_file
local function crash_flag_exists()
  return vim.fn.filereadable(crash_flag_file) == 1
end
local function set_crash_flag()
  pcall(vim.fn.mkdir, vim.fn.fnamemodify(crash_flag_file, ":p:h"), "p")
  local f = io.open(crash_flag_file, "w")
  if f then f:write("1"); f:close() end
end
local function clear_crash_flag()
  pcall(os.remove, crash_flag_file)
end
_G.clear_crash_flag = clear_crash_flag
_G.minimal_crash_flag_exists = crash_flag_exists
local session_restored = false
local is_quitting = false
local last_active_file = nil

local function autosave_all_modified()
  _G.autosave_all_modified()
end

local function save_session()
  if is_quitting or not session_restored then return end

  local bufs = get_listed_editor_bufs()
  local file_paths = {}
  local seen = {}
  local current_buf = vim.api.nvim_get_current_buf()
  local active_path = nil
  local active_cursor = { 1, 0 }

  local uv_ss = vim.uv or vim.loop
  for _, b in ipairs(bufs) do
    local name = vim.api.nvim_buf_get_name(b)
    local on_disk = vim.b[b].was_on_disk
    if on_disk == nil then on_disk = uv_ss.fs_stat(name) ~= nil end
    if name ~= "" and on_disk and not seen[name] then
      seen[name] = true
      table.insert(file_paths, name)
      if b == current_buf then
        active_path = name
        local cur_win = vim.api.nvim_get_current_win()
        if cur_win and vim.api.nvim_win_is_valid(cur_win) then
          active_cursor = vim.api.nvim_win_get_cursor(cur_win)
        end
      end
    end
  end

  if not active_path and last_active_file and seen[last_active_file] then
    active_path = last_active_file
  elseif active_path then
    last_active_file = active_path
  end

  local sidebar_open = (vim.g.minimal_sidebar_open ~= false)
  local expanded_dirs = {}
  local ok_t, t_api = pcall(require, "nvim-tree.api")
  if ok_t and t_api.tree then
    if t_api.tree.is_visible() then
      sidebar_open = true
    elseif vim.g.minimal_sidebar_open == nil then
      sidebar_open = false
    end
    local ok_core, nt_core = pcall(require, "nvim-tree.core")
    if ok_core and nt_core.get_explorer then
      local exp = nt_core.get_explorer()
      if exp and exp.nodes then
        local function is_ignored(p)
          if not p then return true end
          return p:match("/%.git") or p:match("/%.venv") or p:match("/node_modules")
                 or p:match("/__pycache__") or p:match("/%.pytest_cache") or p:match("/venv")
                 or p:match("/target") or p:match("/build") or p:match("/dist")
        end
        local function collect_open(nodes, depth)
          if depth > 2 or #expanded_dirs >= 10 then return end
          for _, n in ipairs(nodes) do
            if #expanded_dirs >= 10 then break end
            if n.nodes and n.open and n.absolute_path and not is_ignored(n.absolute_path) then
              table.insert(expanded_dirs, n.absolute_path)
              collect_open(n.nodes, depth + 1)
            end
          end
        end
        collect_open(exp.nodes, 1)
      end
    end
  end

  local has_workspace = (#file_paths > 0) or (vim.g.explicit_workspace_opened == true)

  local session_data = {
    cwd = (_G.safe_getcwd and _G.safe_getcwd()) or vim.fn.getcwd(),
    files = file_paths,
    active_file = active_path,
    cursor = active_cursor,
    sidebar_open = sidebar_open,
    expanded_dirs = expanded_dirs,
    has_workspace = has_workspace,
  }

  local encoded = vim.fn.json_encode(session_data)
  if _G._minimal_last_session_encoded == encoded then return end
  _G._minimal_last_session_encoded = encoded
  pcall(vim.fn.mkdir, vim.fn.fnamemodify(session_file, ":p:h"), "p")
  local f = io.open(session_file, "w")
  if f then
    f:write(encoded)
    f:close()
  end
end
_G.save_session = save_session

_G.sync_tree_hidden_filter = function()
  if not package.loaded["nvim-tree"] then return end
  local ok_f, nf = pcall(require, "nvim-tree.filters")
  local ok_a, t_api = pcall(require, "nvim-tree.api")
  if ok_f and ok_a and nf.config and t_api.tree and t_api.tree.toggle_hidden_filter then
    local want_hide = not (_G.minimal_prefs and _G.minimal_prefs.explorerShowHidden ~= false)
    if nf.config.filter_dotfiles ~= want_hide then
      pcall(t_api.tree.toggle_hidden_filter)
    end
  end
end

local function restore_session()
  if session_restored then return end
  if vim.fn.argc() > 0 then
    session_restored = true
    return
  end
  if crash_flag_exists() then
    vim.notify("Crash recovery: restoring previous session", vim.log.levels.INFO)
  end
  if _G.ensure_ui_chrome then _G.ensure_ui_chrome() end

  if _G.ensure_valid_cwd then _G.ensure_valid_cwd() end
  local home_dir = vim.fn.expand("~")
  local current_cwd = (_G.safe_getcwd and _G.safe_getcwd()) or vim.fn.getcwd()
  local want_explorer = not (_G.minimal_prefs and _G.minimal_prefs.explorerShowOnStartup == false)

  local function open_fallback_home()
    session_restored = true
    if _G.open_homescreen then _G.open_homescreen() end
    if want_explorer then
      local ok_t, t_api = pcall(require, "nvim-tree.api")
      if ok_t then
        pcall(t_api.tree.open, { focus = false })
        local tw = t_api.tree.winid()
        if tw and vim.api.nvim_win_is_valid(tw) then
          if vim.api.nvim_win_is_valid(tw) and vim.api.nvim_win_get_width(tw) ~= (_G.sidebar_width or 24) then pcall(vim.api.nvim_win_set_width, tw, _G.sidebar_width or 24) end
        end
        local ed = find_editor_win()
        if ed and vim.api.nvim_win_is_valid(ed) then
          vim.api.nvim_set_current_win(ed)
        end
      end
    end
  end

  local crashed = crash_flag_exists()
  -- Crash recovery: force restore if previous session crashed
  -- If user launched minimal from within a specific project directory (not home), or restoreSession is disabled, show Homescreen
  if (not crashed) and ((_G.minimal_prefs and _G.minimal_prefs.restoreSession == false) or (current_cwd ~= home_dir and vim.fn.isdirectory(current_cwd) == 1)) then
    open_fallback_home()
    return
  end

  if vim.fn.filereadable(session_file) ~= 1 then
    open_fallback_home()
    return
  end

  local f = io.open(session_file, "r")
  if not f then
    open_fallback_home()
    return
  end
  local content = f:read("*a")
  f:close()

  local ok, data = pcall(vim.fn.json_decode, content)
  if not ok or type(data) ~= "table" then
    open_fallback_home()
    return
  end

  local valid_files = {}
  if type(data.files) == "table" then
    for _, path in ipairs(data.files) do
      if type(path) == "string" and path ~= "" and vim.fn.filereadable(path) == 1 then
        table.insert(valid_files, path)
      end
    end
  end

  local has_cwd = (type(data.cwd) == "string" and data.cwd ~= "" and vim.fn.isdirectory(data.cwd) == 1)
  local should_restore = (#valid_files > 0) or (data.has_workspace == true and has_cwd)

  if not should_restore then
    open_fallback_home()
    return
  end

  if has_cwd then
    pcall(vim.cmd.cd, data.cwd)
    vim.g.explicit_workspace_opened = (data.has_workspace == true)
  end

  local initial_empty_buf = vim.api.nvim_get_current_buf()
  local opened_any = false
  if #valid_files > 0 then
    for _, path in ipairs(valid_files) do
      vim.cmd("silent! badd " .. vim.fn.fnameescape(path))
      opened_any = true
    end
  end

  if data.active_file and vim.fn.filereadable(data.active_file) == 1 then
    vim.cmd("silent! edit " .. vim.fn.fnameescape(data.active_file))
    last_active_file = data.active_file
    if data.cursor and type(data.cursor) == "table" and data.cursor[1] then
      pcall(vim.api.nvim_win_set_cursor, 0, { data.cursor[1], data.cursor[2] or 0 })
    end
  elseif opened_any and valid_files[1] then
    vim.cmd("silent! edit " .. vim.fn.fnameescape(valid_files[1]))
    last_active_file = valid_files[1]
  end

  -- :edit issued from inside VimEnter skips filetype detection in Neovim;
  -- run it explicitly so restored buffers get ft/syntax/LSP correctly.
  if opened_any and vim.bo.filetype == "" and vim.api.nvim_buf_get_name(0) ~= "" then
    pcall(vim.cmd, "filetype detect")
  end

  -- Remove initial unnamed scratch buffer if files were restored
  if opened_any and vim.api.nvim_buf_is_valid(initial_empty_buf) then
    local init_name = vim.api.nvim_buf_get_name(initial_empty_buf)
    if init_name == "" and vim.bo[initial_empty_buf].buftype == "" and not vim.bo[initial_empty_buf].modified then
      vim.bo[initial_empty_buf].buflisted = false
      if initial_empty_buf ~= vim.api.nvim_get_current_buf() then
        pcall(vim.api.nvim_buf_delete, initial_empty_buf, { force = true })
      end
    end
  end

  local ok_t, t_api = pcall(require, "nvim-tree.api")
  if ok_t then
    if has_cwd then
      pcall(t_api.tree.change_root, data.cwd)
    end
    if data.sidebar_open ~= false then
      pcall(t_api.tree.open, { focus = false })
      if type(data.expanded_dirs) == "table" and #data.expanded_dirs > 0 then
        vim.schedule(function()
          local ok_core, nt_core = pcall(require, "nvim-tree.core")
          if ok_core and nt_core.get_explorer then
            local exp = nt_core.get_explorer()
            if exp and exp.nodes then
              local open_set = {}
              local count = 0
              for _, p in ipairs(data.expanded_dirs) do
                if count < 10 and not p:match("/%.git") and not p:match("/%.venv") and not p:match("/node_modules") and not p:match("/__pycache__") then
                  open_set[p] = true
                  count = count + 1
                end
              end
              local expand_count = 0
              local function expand_matching(nodes)
                for _, n in ipairs(nodes) do
                  if expand_count >= 10 then return end
                  if n.nodes and n.absolute_path and open_set[n.absolute_path] then
                    if not n.open then
                      pcall(t_api.node.expand, n)
                      expand_count = expand_count + 1
                    end
                    expand_matching(n.nodes)
                  end
                end
              end
              expand_matching(exp.nodes)
            end
          end
        end)
      end
    end
    local tw = t_api.tree.winid()
    if tw and vim.api.nvim_win_is_valid(tw) then
      if vim.api.nvim_win_is_valid(tw) and vim.api.nvim_win_get_width(tw) ~= (_G.sidebar_width or 24) then pcall(vim.api.nvim_win_set_width, tw, _G.sidebar_width or 24) end
    end
  end

  session_restored = true

  if opened_any then
    local ed = find_editor_win()
    if ed and vim.api.nvim_win_is_valid(ed) then
      vim.api.nvim_set_current_win(ed)
      pcall(vim.cmd, "startinsert")
    end
    if _G.reapply_all_icon_colors then
      vim.schedule(_G.reapply_all_icon_colors)
    end
  else
    -- Workspace folder opened with no open files -> show Homescreen!
    if _G.open_homescreen then
      _G.open_homescreen()
    end
  end
end

-- Track active file and persist session safely (debounced to keep tab switches instant)
local session_save_timer = (vim.uv or vim.loop).new_timer()
local session_save_cb = vim.schedule_wrap(function()
  if not is_quitting and session_restored then
    save_session()
  end
end)
local function schedule_save_session()
  if session_save_timer then
    pcall(session_save_timer.stop, session_save_timer)
    pcall(session_save_timer.start, session_save_timer, 150, 0, session_save_cb)
  end
end

_G.safe_autocmd({ "BufEnter", "BufWritePost", "FocusLost" }, {
  callback = function()
    if is_quitting or not session_restored then return end
    local cb = vim.api.nvim_get_current_buf()
    if vim.bo[cb].buftype == "" and vim.bo[cb].filetype ~= "minimal_home" and vim.bo[cb].filetype ~= "NvimTree" then
      local n = vim.api.nvim_buf_get_name(cb)
      if n ~= "" and vim.fn.filereadable(n) == 1 then
        last_active_file = n
      end
    end
    schedule_save_session()
  end,
})

_G.safe_autocmd({ "BufDelete", "DirChanged" }, {
  callback = function()
    if is_quitting or not session_restored then return end
    schedule_save_session()
  end,
})

_G.safe_autocmd("QuitPre", {
  callback = function()
    if not is_quitting then
      autosave_all_modified()
      save_session()
    end
  end,
})

_G.safe_autocmd("VimLeavePre", {
  callback = function()
    if not is_quitting then
      autosave_all_modified()
      save_session()
      is_quitting = true
      vim.g.minimal_is_quitting = true
    end
  end,
})

-- Single persistent debounced autosave timer (reused across keystrokes to avoid uv handle churn)
local autosave_timer = (vim.uv or vim.loop).new_timer()
local autosave_cb = vim.schedule_wrap(function()
  if _G.minimal_autosave_enabled ~= false and (_G.minimal_prefs and _G.minimal_prefs.autoSave ~= "off") then
    autosave_all_modified()
  end
end)
_G.safe_autocmd({ "TextChanged", "TextChangedI" }, {
  callback = function()
    if vim.g.minimal_mc_active or not autosave_timer then return end
    local p = _G.minimal_prefs or {}
    if _G.minimal_autosave_enabled == false or p.autoSave == "off" or p.autoSave == "onFocusChange" then
      return
    end
    local delay_ms = math.max(300, math.min(30000, tonumber(p.autoSaveDelayMs) or 1500))
    pcall(autosave_timer.stop, autosave_timer)
    pcall(autosave_timer.start, autosave_timer, delay_ms, 0, autosave_cb)
  end,
})

_G.safe_autocmd("VimEnter", {
  nested = true,
  callback = function()
    vim.g.startup_done = true
    set_crash_flag()
    if vim.fn.argc() == 0 then
      restore_session()
      -- First-run onboarding: show tooling detection if no prior session
      vim.schedule(function()
        local session_file = vim.fn.stdpath("state") .. "/last_session.json"
        if vim.fn.filereadable(session_file) ~= 1 then
          if _G.minimal_onboard then pcall(_G.minimal_onboard) end
        end
      end)
    else
      session_restored = true
    end
  end,
})


-- B. Transparent Auto-Save Toggle (uses unified autosave timer above)
_G.minimal_autosave_enabled = (_G.minimal_prefs.autoSave ~= "off")
_G.transparent_auto_save = function()
  _G.autosave_all_modified()
end

local as_augroup = vim.api.nvim_create_augroup("MinimalTransparentAutoSave", { clear = true })
_G.safe_autocmd({ "FocusLost", "BufLeave" }, {
  group = as_augroup,
  callback = function()
    _G.transparent_auto_save()
  end,
})
vim.api.nvim_create_user_command("AutoSaveToggle", function()
  local cur_on = (_G.minimal_prefs.autoSave ~= "off")
  _G.minimal_prefs.autoSave = cur_on and "off" or "afterDelay"
  _G.minimal_autosave_enabled = not cur_on
  _G.save_minimal_prefs()
  vim.notify("Auto-Save: " .. (_G.minimal_autosave_enabled and "afterDelay" or "off"), vim.log.levels.INFO)
end, {})

-- C. Recent Files Quick Switcher (MRU tracking)
_G.recent_files_mru = _G.recent_files_mru or {}
local function record_recent_file(bufnr)
  if not bufnr or not vim.api.nvim_buf_is_valid(bufnr) then return end
  local bt = vim.bo[bufnr].buftype
  local ft = vim.bo[bufnr].filetype
  if bt ~= "" or ft == "NvimTree" or ft == "minimal_home" or vim.b[bufnr].is_picker then return end
  local path = vim.api.nvim_buf_get_name(bufnr)
  if path == "" then return end
  if _G.recent_files_mru[1] == path then return end
  if not (vim.uv or vim.loop).fs_stat(path) then return end

  for i = #_G.recent_files_mru, 1, -1 do
    if _G.recent_files_mru[i] == path then
      table.remove(_G.recent_files_mru, i)
    end
  end
  table.insert(_G.recent_files_mru, 1, path)
  if #_G.recent_files_mru > 30 then
    table.remove(_G.recent_files_mru)
  end
end

_G.safe_autocmd({ "BufEnter" }, {
  callback = function(args)
    record_recent_file(args.buf)
  end,
})

_G.open_recent_files_picker = function()
  local cwd = (_G.safe_getcwd and _G.safe_getcwd()) or vim.fn.getcwd()
  local items = {}
  local seen = {}
  for _, b in ipairs(get_listed_editor_bufs()) do
    local p = vim.api.nvim_buf_get_name(b)
    if p ~= "" and not seen[p] and vim.fn.filereadable(p) == 1 then
      seen[p] = true
      table.insert(items, p)
    end
  end
  for _, p in ipairs(_G.recent_files_mru or {}) do
    if not seen[p] and vim.fn.filereadable(p) == 1 then
      seen[p] = true
      table.insert(items, p)
    end
  end
  if #items == 0 then
    vim.notify("No recent files yet", vim.log.levels.INFO)
    return
  end
  vim.ui.select(items, {
    prompt = "Recent Files",
    format_item = function(path)
      local rel = (path:sub(1, #cwd) == cwd) and path:sub(#cwd + 2) or path
      return vim.fn.fnamemodify(path, ":t") .. "  (" .. vim.fn.fnamemodify(rel, ":h") .. ")"
    end,
  }, function(choice)
    if choice and vim.fn.filereadable(choice) == 1 then
      vim.cmd("silent! edit " .. vim.fn.fnameescape(choice))
      pcall(vim.cmd, "startinsert")
    end
  end)
end
vim.api.nvim_create_user_command("RecentFiles", function() _G.open_recent_files_picker() end, {})

-- D. Project-Wide Multi-File Search & Replace (Ctrl+Shift+F)
_G.open_project_search = function(initial_query)
  require("minimal_panels").open_project_search(initial_query)
end
vim.api.nvim_create_user_command("FindInFiles", function() _G.open_project_search() end, {})
vim.api.nvim_create_user_command("ProjectSearch", function() _G.open_project_search() end, {})

-- =============================================================================
-- 24. PILLAR 4: WORKFLOW FLUIDITY (Zen Mode & In-Editor Markdown Live Preview)
-- =============================================================================

-- A. Zen / Focus Mode (F11 / Ctrl+K Z)
_G.is_zen_active = false
_G.zen_saved_state = {}

_G.toggle_zen_mode = function()
  local ok_t, api = pcall(require, "nvim-tree.api")
  if _G.is_zen_active then
    _G.is_zen_active = false
    local s = _G.zen_saved_state or {}
    vim.opt.showtabline = s.showtabline or 2
    vim.opt.laststatus = (s.laststatus ~= nil) and s.laststatus or 0
    if _G.update_window_winbar and vim.api.nvim_win_is_valid(s.win) then
      _G.update_window_winbar(s.win)
    elseif s.winbar and vim.api.nvim_win_is_valid(s.win) then
      pcall(function() vim.wo[s.win].winbar = s.winbar end)
    end
    if s.was_tree_open and ok_t then
      pcall(api.tree.open, { focus = false })
    end
    vim.notify("Zen Mode disabled", vim.log.levels.INFO)
  else
    local cur_win = vim.api.nvim_get_current_win()
    local was_tree = (ok_t and api.tree.is_visible()) or false
    _G.zen_saved_state = {
      showtabline = vim.o.showtabline,
      laststatus = vim.o.laststatus,
      winbar = vim.wo[cur_win].winbar,
      win = cur_win,
      was_tree_open = was_tree,
    }
    _G.is_zen_active = true
    if was_tree and ok_t then
      pcall(api.tree.close)
    end
    vim.opt.showtabline = 0
    vim.opt.laststatus = 0
    pcall(function() vim.wo[cur_win].winbar = nil end)
    vim.notify("Zen Mode enabled (Press F11 to exit)", vim.log.levels.INFO)
  end
end
vim.api.nvim_create_user_command("ZenMode", function() _G.toggle_zen_mode() end, {})

-- Focus Mode: hide sidebar/tabs/terminal (persisted preference).
_G.focus_mode_saved = _G.focus_mode_saved or { active = false }
_G.apply_focus_mode = function(enabled)
  enabled = (enabled == true)
  local st = _G.focus_mode_saved
  if enabled == st.active then return end
  local ok_t, api = pcall(require, "nvim-tree.api")
  if enabled then
    st.showtabline = vim.o.showtabline
    st.was_tree_open = (ok_t and api.tree.is_visible()) or false
    st.active = true
    if st.was_tree_open and ok_t then pcall(api.tree.close) end
    vim.opt.showtabline = 0
    if _G.close_terminal_drawer then pcall(_G.close_terminal_drawer) end
  else
    vim.opt.showtabline = st.showtabline or 2
    if st.was_tree_open and ok_t then pcall(api.tree.open, { focus = false }) end
    st.active = false
  end
end

_G.toggle_focus_mode = function()
  local p = _G.minimal_prefs or {}
  p.focusMode = not (p.focusMode == true)
  if _G.save_minimal_prefs then _G.save_minimal_prefs() end
  if _G.apply_minimal_prefs then pcall(_G.apply_minimal_prefs) end
  _G.apply_focus_mode(p.focusMode == true)
  vim.notify("Focus Mode: " .. (p.focusMode and "ON" or "OFF"), vim.log.levels.INFO)
end
vim.api.nvim_create_user_command("FocusMode", function() _G.toggle_focus_mode() end, {})

-- Zen Dim: dim inactive editor windows.
_G.apply_zen_dim = function(enabled)
  enabled = (enabled == true)
  local is_light = (vim.o.background == "light")
  if enabled then
    local norm = vim.api.nvim_get_hl(0, { name = "Normal", link = false })
    local bg = norm.bg
    local fg = norm.fg
    local function mixhex(h, t, toward)
      if not h then return nil end
      local r = math.floor(h / 65536) % 256
      local g = math.floor(h / 256) % 256
      local b = h % 256
      local tr, tg, tb = toward, toward, toward
      return (math.floor(r*(1-t)+tr*t) * 65536) + (math.floor(g*(1-t)+tg*t) * 256) + math.floor(b*(1-t)+tb*t)
    end
    local toward = is_light and 255 or 0
    local dimbg = bg and mixhex(bg, 0.18, toward) or nil
    local dimfg = fg and mixhex(fg, 0.25, toward) or nil
    local ok = pcall(vim.api.nvim_set_hl, 0, "NormalNC", { bg = dimbg, fg = dimfg })
    if not ok then pcall(vim.api.nvim_set_hl, 0, "NormalNC", { link = "Normal" }) end
  else
    pcall(vim.api.nvim_set_hl, 0, "NormalNC", { link = "Normal" })
  end
end

-- B. In-Editor Live Markdown Preview (Ctrl+K Ctrl+V / Alt+P) - lazy-loaded via minimal_markdown

function M.init()
  -- Session restoration triggers if startup happened without argc()
  if not session_restored and vim.v.vim_did_enter == 1 then
    vim.g.startup_done = true
    if vim.fn.argc() == 0 then
      restore_session()
    else
      session_restored = true
    end
  end
  if _G.apply_rainbow_hls then pcall(_G.apply_rainbow_hls) end
end

-- Synchronous pre-paint chrome bring-up (all module locals now defined).
-- Previously vim.schedule'd here, so the sidebar/session appeared after
-- the first frame and visibly shifted the editor layout.
pcall(_G.ensure_ui_chrome)

return M
