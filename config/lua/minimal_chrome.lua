-- =============================================================================
-- MINIMAL CODE EDITOR - UI CHROME (SIDEBAR TREE, TABS, RAINBOW, GIT, SESSION)
-- =============================================================================
local M = {}
if _G._minimal_chrome_loaded and type(_G._minimal_chrome_module) == "table" then
  return _G._minimal_chrome_module
end
_G._minimal_chrome_loaded = true
_G._minimal_chrome_module = M

local core_utils = require("minimal_core_utils")
local minimal_prefs = require("minimal_prefs")

local packadd_safe = core_utils.packadd_safe
local find_editor_win = core_utils.find_editor_win
local get_listed_editor_bufs = core_utils.get_listed_editor_bufs
local ensure_valid_cwd = core_utils.ensure_valid_cwd
local find_nearest_existing_dir = core_utils.find_nearest_existing_dir
local normalize_dir_path = core_utils.normalize_dir_path
local safe_getcwd = core_utils.safe_getcwd
local safe_autocmd = core_utils.safe_autocmd
local minimal_natural_name_less = core_utils.minimal_natural_name_less
local minimal_tree_sort = core_utils.minimal_tree_sort
local resolve_input_path = core_utils.resolve_input_path

-- Lazy requires to avoid circular dependency
local function get_homescreen()
  return require("minimal_homescreen")
end
local function get_ui_state()
  return require("minimal_ui_state")
end
local function get_themes()
  return require("minimal_themes")
end
local function get_core()
  return require("minimal_core")
end
local function get_terminal()
  return require("minimal_terminal")
end

-- Lazy require for minimal_pickers to avoid circular dependency
local function get_pickers()
  return require("minimal_pickers")
end

-- 5. Colorful Rainbow Indentations & Rainbow Delimiters (7-color indent blocks)
local function apply_rainbow_hls()
  local is_light = (vim.o.background == "light")
  local use_blocks = (minimal_prefs.prefs == nil or minimal_prefs.prefs.indentGuides == "rainbow")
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
    for _, name in ipairs({
      "RainbowRed",
      "RainbowYellow",
      "RainbowBlue",
      "RainbowOrange",
      "RainbowGreen",
      "RainbowViolet",
      "RainbowCyan",
    }) do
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

M.apply_rainbow_hls = apply_rainbow_hls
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
      enabled = (minimal_prefs.prefs.indentGuides or "off") ~= "off",
      debounce = 250,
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
M.ensure_gitsigns = function()
  if _G._gitsigns_loaded then
    return
  end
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
      watch_gitdir = { interval = 3000, follow_files = true },
      attach_to_untracked = true,
      current_line_blame = false,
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
safe_autocmd({ "BufReadPost", "BufNewFile" }, {
  group = vim.api.nvim_create_augroup("MinimalLazyGitsigns", { clear = true }),
  callback = function(args)
    if _G._gitsigns_loaded then
      return
    end
    local function attach_gs()
      if _G._gitsigns_loaded then
        return
      end
      if not args.buf or not vim.api.nvim_buf_is_valid(args.buf) then
        return
      end
      local name = vim.api.nvim_buf_get_name(args.buf)
      if name == "" then
        return
      end
      local dir = vim.fn.fnamemodify(name, ":h")
      local cached = _G._minimal_git_dir_cache and _G._minimal_git_dir_cache[dir]
      if cached == nil then
        cached = (vim.fn.finddir(".git", dir .. ";") ~= "" or vim.fn.findfile(".git", dir .. ";") ~= "")
        _G._minimal_git_dir_cache = _G._minimal_git_dir_cache or {}
        if #_G._minimal_git_dir_cache > 128 then
          _G._minimal_git_dir_cache = {}
        end
        _G._minimal_git_dir_cache[dir] = cached
      end
      if cached then
        pcall(M.ensure_gitsigns)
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
M.ensure_dap = function()
  if M.dap_available then
    return M.dap
  end
  if M._dap_loading then
    return M.dap
  end
  if minimal_prefs.prefs and minimal_prefs.prefs.debugAdapter == false then
    return nil
  end
  M._dap_loading = true
  packadd_safe("nvim-dap")
  packadd_safe("nvim-nio")
  packadd_safe("nvim-dap-ui")
  local ok_dap, dap = pcall(require, "dap")
  local ok_ui, dapui = pcall(require, "dapui")
  if not ok_dap then
    M._dap_loading = false
    return nil
  end
  M.dap = dap
  M.dap_available = true
  _G.dap_available = true
  _G.dap = dap
  if ok_ui then
    M.dapui = dapui
    _G.dapui = dapui
    dapui.setup({})
    dap.listeners.after.event_initialized["dapui_config"] = function()
      dapui.open()
    end
    dap.listeners.before.event_terminated["dapui_config"] = function()
      dapui.close()
    end
    dap.listeners.before.event_exited["dapui_config"] = function()
      dapui.close()
    end
  end

  -- Python (debugpy)
  dap.adapters.python = { type = "executable", command = "python3", args = { "-m", "debugpy.adapter" } }
  dap.configurations.python = {
    {
      type = "python",
      request = "launch",
      name = "Launch file",
      program = "${file}",
      pythonPath = function()
        return "python3"
      end,
    },
  }

  -- Go (delve)
  dap.adapters.delve =
    { type = "server", port = "${port}", executable = { command = "dlv", args = { "dap", "-l", "127.0.0.1:${port}" } } }
  dap.configurations.go = {
    { type = "delve", name = "Debug", request = "launch", program = "${file}" },
    { type = "delve", name = "Debug (test)", request = "launch", mode = "test", program = "${file}" },
  }

  -- C / C++ (gdb)
  dap.adapters.gdb = { type = "executable", command = "gdb", args = { "--interpreter=dap" } }
  dap.configurations.c = {
    {
      name = "Launch",
      type = "gdb",
      request = "launch",
      program = function()
        return vim.fn.input("Path to executable: ", vim.fn.getcwd() .. "/", "file")
      end,
      cwd = "${workspaceFolder}",
    },
  }
  dap.configurations.cpp = dap.configurations.c
  dap.configurations.rust = dap.configurations.c

  -- Node.js
  dap.adapters.node2 = {
    type = "executable",
    command = "node",
    args = { vim.fn.stdpath("data") .. "/dap/vscode-node-debug2/out/src/nodeDebug.js" },
  }
  dap.configurations.javascript =
    { { type = "node2", request = "launch", name = "Launch file", program = "${file}", cwd = vim.fn.getcwd() } }
  dap.configurations.typescript = dap.configurations.javascript

  -- PHP (Xdebug)
  dap.adapters.php = { type = "executable", command = "php-debug-adapter" }
  dap.configurations.php = { { type = "php", request = "launch", name = "Listen for Xdebug", port = 9003 } }

  -- Java (jdtls-dap setup on attach)
  safe_autocmd("FileType", {
    pattern = "java",
    callback = function()
      packadd_safe("nvim-jdtls")
      local ok_jdt, jdtls = pcall(require, "jdtls")
      if not ok_jdt then
        return
      end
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
          if jdtls_dap.setup_dap_main_class_configs then
            jdtls_dap.setup_dap_main_class_configs()
          end
        end
      end, 2000)
    end,
  })

  local function load_launch_json()
    local path = vim.fn.getcwd() .. "/.vscode/launch.json"
    if vim.fn.filereadable(path) ~= 1 then
      return
    end
    local ok, data = pcall(vim.fn.json_decode, table.concat(vim.fn.readfile(path), "\n"))
    if not ok or type(data) ~= "table" or type(data.configurations) ~= "table" then
      return
    end
    for _, cfg in ipairs(data.configurations) do
      if type(cfg) == "table" and cfg.type and cfg.name then
        local ft_list = {}
        if cfg.type == "python" then
          ft_list = { "python" }
        elseif cfg.type == "go" or cfg.type == "delve" then
          ft_list = { "go" }
        elseif cfg.type == "gdb" or cfg.type == "cppdbg" then
          ft_list = { "c", "cpp", "rust" }
        elseif cfg.type == "node" or cfg.type == "node2" or cfg.type == "pwa-node" then
          ft_list = { "javascript", "typescript", "javascriptreact", "typescriptreact" }
        end
        for _, ft in ipairs(ft_list) do
          dap.configurations[ft] = dap.configurations[ft] or {}
          table.insert(dap.configurations[ft], cfg)
        end
      end
    end
  end
  load_launch_json()
  M.dap_load_launch_json = load_launch_json

  M.dap_conditional_breakpoint = function()
    vim.ui.input({ prompt = "Breakpoint condition: " }, function(cond)
      if cond and cond ~= "" then
        dap.set_breakpoint(cond)
      end
    end)
  end
  M.dap_logpoint = function()
    vim.ui.input({ prompt = "Log message: " }, function(msg)
      if msg and msg ~= "" then
        dap.set_breakpoint(nil, nil, msg)
      end
    end)
  end
  _G.dap_conditional_breakpoint = M.dap_conditional_breakpoint
  _G.dap_logpoint = M.dap_logpoint
  M._dap_loading = false
  return dap
end

-- 14. INLINE FILE/FOLDER RENAME (Seamless VS Code-style Rename on 'r')
M.inline_rename = function()
  local ok_t, api = pcall(require, "nvim-tree.api")
  if not ok_t then
    return
  end

  local node = api.tree.get_node_under_cursor()
  if not node or node.name == ".." then
    return
  end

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
  if get_ui_state().restore_sidebar_cursor then
    get_ui_state().restore_sidebar_cursor()
  end
  pcall(vim.api.nvim_win_set_cursor, float_win, { 1, #node.name })

  local function commit_rename()
    local text = vim.trim(vim.api.nvim_buf_get_lines(buf, 0, 1, false)[1] or "")
    pcall(vim.api.nvim_win_close, float_win, true)
    if tree_win and vim.api.nvim_win_is_valid(tree_win) then
      vim.api.nvim_set_current_win(tree_win)
      if get_ui_state().hide_sidebar_cursor then
        get_ui_state().hide_sidebar_cursor()
      end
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
      if M.notify_lsp_watched_file then
        M.notify_lsp_watched_file(node.absolute_path, 3)
        M.notify_lsp_watched_file(new_path, 1)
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
      if get_ui_state().hide_sidebar_cursor then
        get_ui_state().hide_sidebar_cursor()
      end
    end
  end

  vim.keymap.set({ "i", "n", "s" }, "<CR>", commit_rename, { buffer = buf, nowait = true })
  vim.keymap.set({ "i", "n", "s" }, "<Esc>", cancel_rename, { buffer = buf, nowait = true })

  -- Allow Left/Right/Home/End navigation out of Select mode into Insert mode
  vim.keymap.set("s", "<Left>", function()
    vim.cmd("stopinsert")
    vim.api.nvim_win_set_cursor(float_win, { 1, 0 })
    pcall(vim.cmd, "startinsert")
  end, { buffer = buf, nowait = true })
  vim.keymap.set("s", "<Home>", function()
    vim.cmd("stopinsert")
    vim.api.nvim_win_set_cursor(float_win, { 1, 0 })
    pcall(vim.cmd, "startinsert")
  end, { buffer = buf, nowait = true })
  vim.keymap.set("s", "<Right>", function()
    vim.cmd("stopinsert")
    local line = vim.api.nvim_buf_get_lines(buf, 0, 1, false)[1] or ""
    vim.api.nvim_win_set_cursor(float_win, { 1, #line })
    pcall(vim.cmd, "startinsert!")
  end, { buffer = buf, nowait = true })
  vim.keymap.set("s", "<End>", function()
    vim.cmd("stopinsert")
    local line = vim.api.nvim_buf_get_lines(buf, 0, 1, false)[1] or ""
    vim.api.nvim_win_set_cursor(float_win, { 1, #line })
    pcall(vim.cmd, "startinsert!")
  end, { buffer = buf, nowait = true })

  -- Close on window/buffer leave
  safe_autocmd({ "BufLeave", "WinLeave" }, {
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
M.reapply_all_icon_colors = function(force)
  local _now = (vim.uv or vim.loop).now()
  local has_def = (vim.api.nvim_get_hl(0, { name = "DevIconDefault", link = false }) or {}).fg ~= nil
  if not force and has_def and M._minimal_icon_reapply_at and (_now - M._minimal_icon_reapply_at) < 50 then
    return
  end
  M._minimal_icon_reapply_at = _now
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

M.minimal_icons_set_theme = function(name)
  local ok_icons, minimal_icons = pcall(require, "minimal_icons")
  if ok_icons and minimal_icons.set_theme then
    minimal_icons.set_theme(name or "signature")
    -- Refresh the side file list and tabs so new signs show at once.
    pcall(function()
      local ok_tree, t_api = pcall(require, "nvim-tree.api")
      if ok_tree and t_api.tree.is_visible() then
        pcall(t_api.tree.reload)
      end
      pcall(vim.cmd, "redrawtabline")
    end)
  end
end

M.notify_lsp_watched_file = function(filepath, change_type)
  if not filepath or filepath == "" then
    return
  end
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

M.notify_lsp_file_deleted = function(filepath)
  if not filepath or filepath == "" then
    return
  end
  M.notify_lsp_watched_file(filepath, 3)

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

M.wipe_buffer_for_path = function(path, is_dir)
  if not path or path == "" then
    return
  end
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
                if get_homescreen().open_homescreen then
                  get_homescreen().open_homescreen()
                end
                if vim.api.nvim_win_is_valid(w) and vim.api.nvim_win_get_buf(w) == b then
                  local hs = get_homescreen().Homescreen
                  local fallback_buf = (hs and hs.buf and vim.api.nvim_buf_is_valid(hs.buf)) and hs.buf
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
M.recover_from_deleted_workspace = function(deleted_dir)
  if vim.g.minimal_is_quitting then
    return false
  end
  local target = (type(deleted_dir) == "string" and deleted_dir ~= "") and deleted_dir
    or (M.minimal_last_valid_cwd or "")
  if target == "" or vim.fn.isdirectory(target) == 1 then
    return false
  end
  if M._handled_deleted_workspace == target then
    if ensure_valid_cwd then
      ensure_valid_cwd()
    end
    return true
  end
  M._handled_deleted_workspace = target

  local fallback = (find_nearest_existing_dir and find_nearest_existing_dir(target)) or vim.fn.expand("~")
  pcall(vim.cmd.cd, fallback)
  M.minimal_last_valid_cwd = fallback
  if fallback == (normalize_dir_path and normalize_dir_path(vim.fn.expand("~")) or vim.fn.expand("~")) then
    vim.g.explicit_workspace_opened = false
  end

  pcall(M.wipe_buffer_for_path, target, true)
  if M.notify_lsp_file_deleted then
    pcall(M.notify_lsp_file_deleted, target)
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

  if M.invalidate_git_header_cache then
    pcall(M.invalidate_git_header_cache)
  end
  if M.refresh_sidebar_header then
    pcall(M.refresh_sidebar_header)
  end
  pcall(vim.cmd, "redrawtabline")
  pcall(vim.cmd, "redrawstatus!")

  local folder_name = vim.fn.fnamemodify(target, ":t")
  if folder_name == "" then
    folder_name = target
  end
  local short_fallback = vim.fn.fnamemodify(fallback, ":~")
  if short_fallback == "" then
    short_fallback = fallback
  end

  local uis = vim.api.nvim_list_uis()
  if not uis or #uis == 0 then
    return true
  end

  local mode = vim.fn.mode()
  if mode == "t" or get_ui_state().active_menu_close_fn ~= nil or not M.minimal_confirm then
    vim.notify(
      string.format(
        "Folder '%s' removed — workspace moved to %s (Ctrl+K Ctrl+O to open folder)",
        folder_name,
        short_fallback
      ),
      vim.log.levels.INFO,
      { timeout = 4500 }
    )
    return true
  end

  vim.schedule(function()
    if vim.g.minimal_is_quitting or get_ui_state().active_menu_close_fn ~= nil then
      return
    end
    M.minimal_confirm({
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
      if idx == 1 and get_pickers().open_folder_picker then
        get_pickers().open_folder_picker()
      elseif idx == 2 then
        local ok_mk = pcall(vim.fn.mkdir, target, "p")
        if ok_mk and vim.fn.isdirectory(target) == 1 then
          M._handled_deleted_workspace = nil
          if get_pickers().open_workspace_folder then
            get_pickers().open_workspace_folder(target)
          end
        else
          vim.notify("Could not recreate folder: " .. target, vim.log.levels.WARN)
        end
      elseif idx == 3 and get_homescreen().open_homescreen then
        get_homescreen().open_homescreen()
      end
    end)
  end)
  return true
end

-- Automatically sync open buffers with disk when files or folders are deleted outside
local is_syncing_buffers_with_disk = false
M.sync_buffers_with_disk = function()
  if vim.g.minimal_is_quitting or is_syncing_buffers_with_disk then
    return
  end
  is_syncing_buffers_with_disk = true
  local ok_sync, err_sync = pcall(function()
    local uv = vim.uv or vim.loop
    if M.get_valid_cwd and not M.get_valid_cwd() then
      M.recover_from_deleted_workspace(M.minimal_last_valid_cwd)
    elseif M.minimal_last_valid_cwd and M.minimal_last_valid_cwd ~= "" then
      local cwd_st = uv.fs_stat(M.minimal_last_valid_cwd)
      if not cwd_st or cwd_st.type ~= "directory" then
        M.recover_from_deleted_workspace(M.minimal_last_valid_cwd)
      end
    end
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
                M.wipe_buffer_for_path(bname, false)
                if M.notify_lsp_file_deleted then
                  M.notify_lsp_file_deleted(bname)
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
M.ensure_ui_chrome = function()
  if ui_chrome_ready then
    return
  end
  ui_chrome_ready = true

  packadd_safe("nvim-web-devicons")
  packadd_safe("nvim-tree.lua")

  local ok_icons, minimal_icons = pcall(require, "minimal_icons")
  if ok_icons then
    minimal_icons.setup_devicons()
    local saved_theme = (minimal_prefs.prefs or {}).iconTheme or "signature"
    minimal_icons.set_theme(saved_theme)
  end
  local ok_tree, tree = pcall(require, "nvim-tree")
  if ok_tree then
    local api = require("nvim-tree.api")
    if api and api.tree and api.tree.open then
      local orig_api_open = api.tree.open
      api.tree.open = function(opts)
        local prev_w = vim.api.nvim_get_current_win()
        local r = orig_api_open(opts)
        if type(opts) == "table" and opts.focus == false and prev_w and vim.api.nvim_win_is_valid(prev_w) then
          pcall(vim.api.nvim_set_current_win, prev_w)
        end
        if _G.update_sidebar_focus_visuals then
          local cw = vim.api.nvim_get_current_win()
          local cb = (cw and vim.api.nvim_win_is_valid(cw)) and vim.api.nvim_win_get_buf(cw) or nil
          pcall(
            _G.update_sidebar_focus_visuals,
            cb and vim.api.nvim_buf_is_valid(cb) and vim.bo[cb].filetype == "NvimTree",
            true
          )
        end
        return r
      end
    end
    local ok_view, ntree_view = pcall(require, "nvim-tree.view")
    if ok_view and ntree_view.open then
      local orig_open = ntree_view.open
      ntree_view.open = function(opts)
        local prev_win = vim.api.nvim_get_current_win()
        local res
        if ntree_view.is_buf_flat and ntree_view.is_buf_flat() then
          res = orig_open(opts)
        else
          local cur_win = ntree_view.winid()
          if cur_win and vim.api.nvim_win_is_valid(cur_win) then
            res = orig_open(opts)
          else
            local w = M.sidebar_width or 24
            vim.cmd("silent! topleft " .. w .. "vnew")
            local tw = vim.api.nvim_get_current_win()
            vim.wo[tw].winfixwidth = true
            vim.wo[tw].winbar = ""
            vim.wo[tw].cursorline = true
            res = ntree_view.open_in_win({ winid = tw, hijack_current_buf = true, resize = false })
          end
        end
        if type(opts) == "table" and opts.focus == false and prev_win and vim.api.nvim_win_is_valid(prev_win) then
          pcall(vim.api.nvim_set_current_win, prev_win)
        end
        vim.schedule(function()
          if _G.update_sidebar_focus_visuals then
            local cw = vim.api.nvim_get_current_win()
            local cb = (cw and vim.api.nvim_win_is_valid(cw)) and vim.api.nvim_win_get_buf(cw) or nil
            local is_sb = (cb and vim.api.nvim_buf_is_valid(cb) and vim.bo[cb].filetype == "NvimTree") or false
            pcall(_G.update_sidebar_focus_visuals, is_sb, true)
          end
        end)
        return res
      end
    end
    local minimal_icon_decorator = ok_icons and minimal_icons.create_decorator(api) or nil
    M.minimal_icon_decorator = minimal_icon_decorator

    M.sidebar_delete_node = function()
      local node = api.tree.get_node_under_cursor()
      if not node or node.name == ".." then
        return
      end

      local path = node.absolute_path
      local is_dir = (node.type == "directory" or vim.fn.isdirectory(path) == 1)
      local item_desc = is_dir and ("folder '" .. node.name .. "/' and all its contents")
        or ("file '" .. node.name .. "'")

      local function perform_delete()
        M.wipe_buffer_for_path(path, is_dir)
        local ok_del, err
        if is_dir then
          ok_del, err = pcall(vim.fn.delete, path, "rf")
        else
          ok_del, err = pcall(vim.fn.delete, path)
        end
        if M.notify_lsp_file_deleted then
          M.notify_lsp_file_deleted(path)
        end
        pcall(api.tree.reload)
        if ok_del and (err == 0 or err == nil) then
          vim.notify("Deleted " .. node.name, vim.log.levels.INFO)
        else
          vim.notify("Failed to delete " .. node.name, vim.log.levels.WARN)
        end
      end

      if M.minimal_confirm then
        M.minimal_confirm({
          title = "Delete " .. (is_dir and "Folder" or "File"),
          message = "Delete " .. item_desc .. "?",
          choices = {
            { label = "Delete", key = "y", hl = "DiagnosticError" },
            { label = "Cancel", key = "n", hl = "Comment" },
          },
          default_idx = 2,
        }, function(idx)
          if idx == 1 then
            perform_delete()
          end
        end)
      else
        local choice = vim.fn.confirm("Are you sure you want to delete " .. item_desc .. "?", "&Yes\n&No", 2)
        if choice == 1 then
          perform_delete()
        end
      end
    end

    local function sidebar_open_item()
      local node = api.tree.get_node_under_cursor()
      if not node or node.name == ".." then
        return
      end
      local path = node.absolute_path
      local is_dir = (node.type == "directory")
      local ok_open = pcall(api.node.open.edit)
      if not ok_open and path and path ~= "" and not is_dir then
        local ed = find_editor_win()
        if ed and vim.api.nvim_win_is_valid(ed) then
          vim.api.nvim_set_current_win(ed)
        end
        pcall(vim.cmd, "stopinsert")
        pcall(vim.cmd, "silent! edit " .. vim.fn.fnameescape(path))
      end
      if not is_dir then
        vim.schedule(function()
          local ed = find_editor_win()
          if ed and vim.api.nvim_win_is_valid(ed) then
            vim.api.nvim_set_current_win(ed)
          end
          local b = vim.api.nvim_get_current_buf()
          local bt = vim.bo[b].buftype
          local ft = vim.bo[b].filetype
          if
            bt == ""
            and ft ~= "NvimTree"
            and ft ~= "minimal_home"
            and not vim.b[b].is_homescreen
            and not vim.b[b].is_picker
          then
            pcall(vim.cmd, "startinsert")
          end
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
      elseif minimal_prefs.prefs and minimal_prefs.prefs.explorerOpenOnSingleClick then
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
      for _, blk in ipairs({
        "<BS>",
        "<S-BS>",
        "<S-BackSpace>",
        "<Del>",
        "<kDel>",
        "<S-Del>",
        "<S-Delete>",
        "<Insert>",
        "<kInsert>",
        "<S-Insert>",
        "<S-kInsert>",
        "<C-a>",
        "<C-d>",
        "<C-r>",
        "<C-u>",
        "<C-v>",
        "<C-x>",
        "<C-y>",
        "<C-z>",
        "<C-S-z>",
        "<C-S-d>",
        "<C-S-l>",
        "<C-S-b>",
        "<C-/>",
        "<M-A>",
        "<M-S-i>",
        "<C-k>s",
        "<C-CR>",
        "<C-S-CR>",
        "<C-BS>",
        "<C-Del>",
        "<C-]>",
        "<C-[>",
        "<S-Tab>",
        "<C-M-Down>",
        "<C-M-Up>",
        "<M-Down>",
        "<M-Up>",
        "<M-S-Down>",
        "<M-S-Up>",
        "<M-u>",
        "<M-l>",
        "<F7>",
        "<F8>",
        "<CR>",
        "<Tab>",
      }) do
        vim.keymap.set({ "n", "i", "v", "s" }, blk, "<nop>", { buffer = bufnr, nowait = true, silent = true })
      end

      local function _sb_stopinsert_then(fn)
        return function()
          if vim.fn.mode() ~= "n" then
            pcall(vim.cmd, "stopinsert")
          end
          fn()
        end
      end

      local function _sb_norm(cmd)
        return function()
          if vim.fn.mode() ~= "n" then
            pcall(vim.cmd, "stopinsert")
          end
          vim.cmd("normal! " .. cmd)
        end
      end

      -- Navigation & Expand/Collapse (work in Normal and Insert/select modes).
      for _, m in ipairs({ "n", "i", "v", "s" }) do
        vim.keymap.set(
          m,
          "<Up>",
          _sb_norm("k"),
          { buffer = bufnr, noremap = true, silent = true, nowait = true, desc = "Move Up" }
        )
        vim.keymap.set(
          m,
          "<Down>",
          _sb_norm("j"),
          { buffer = bufnr, noremap = true, silent = true, nowait = true, desc = "Move Down" }
        )
        vim.keymap.set(
          m,
          "<Left>",
          _sb_stopinsert_then(api.node.navigate.parent_close),
          { buffer = bufnr, noremap = true, silent = true, nowait = true, desc = "Collapse Directory" }
        )
        vim.keymap.set(
          m,
          "<Right>",
          _sb_stopinsert_then(sidebar_open_item),
          { buffer = bufnr, noremap = true, silent = true, nowait = true, desc = "Open File or Expand Folder" }
        )
        vim.keymap.set(
          m,
          "<CR>",
          _sb_stopinsert_then(sidebar_open_item),
          { buffer = bufnr, noremap = true, silent = true, nowait = true, desc = "Open File or Toggle Folder" }
        )
        vim.keymap.set(
          m,
          "<Space>",
          _sb_stopinsert_then(sidebar_open_item),
          { buffer = bufnr, noremap = true, silent = true, nowait = true, desc = "Open File or Toggle Folder" }
        )
        vim.keymap.set(
          m,
          "<Tab>",
          _sb_stopinsert_then(sidebar_open_item),
          { buffer = bufnr, noremap = true, silent = true, nowait = true, desc = "Open File or Toggle Folder" }
        )
      end

      vim.keymap.set(
        "n",
        "h",
        _sb_stopinsert_then(api.node.navigate.parent_close),
        { desc = "Collapse Directory", buffer = bufnr, noremap = true, silent = true, nowait = true }
      )
      vim.keymap.set(
        "n",
        "l",
        _sb_stopinsert_then(sidebar_open_item),
        { desc = "Open File or Expand Folder", buffer = bufnr, noremap = true, silent = true, nowait = true }
      )
      vim.keymap.set(
        "n",
        "o",
        _sb_stopinsert_then(sidebar_open_item),
        { desc = "Open File or Toggle Folder", buffer = bufnr, noremap = true, silent = true, nowait = true }
      )
      vim.keymap.set("n", "j", "j", { buffer = bufnr, noremap = true, silent = true, nowait = true })
      vim.keymap.set("n", "k", "k", { buffer = bufnr, noremap = true, silent = true, nowait = true })

      -- Click to open files / toggle folders
      vim.keymap.set(
        "n",
        "<2-LeftMouse>",
        _sb_stopinsert_then(sidebar_open_item),
        { desc = "Open File or Toggle Folder", buffer = bufnr, noremap = true, silent = true, nowait = true }
      )
      vim.keymap.set(
        "n",
        "<LeftRelease>",
        sidebar_single_click,
        { desc = "Select in Sidebar", buffer = bufnr, noremap = true, silent = true, nowait = true }
      )

      -- File operations (create, rename, delete, copy, cut, paste, refresh)
      vim.keymap.set(
        "n",
        "a",
        api.fs.create,
        { desc = "Create File or Directory", buffer = bufnr, noremap = true, silent = true, nowait = true }
      )
      vim.keymap.set(
        "n",
        "n",
        api.fs.create,
        { desc = "Create File or Directory", buffer = bufnr, noremap = true, silent = true, nowait = true }
      )
      vim.keymap.set(
        "n",
        "r",
        M.inline_rename,
        { desc = "Inline Rename File or Folder", buffer = bufnr, noremap = true, silent = true, nowait = true }
      )
      vim.keymap.set(
        "n",
        "d",
        M.sidebar_delete_node,
        {
          desc = "Delete File or Folder with Confirmation",
          buffer = bufnr,
          noremap = true,
          silent = true,
          nowait = true,
        }
      )
      vim.keymap.set(
        "n",
        "D",
        M.sidebar_delete_node,
        {
          desc = "Delete File or Folder with Confirmation",
          buffer = bufnr,
          noremap = true,
          silent = true,
          nowait = true,
        }
      )
      vim.keymap.set(
        "n",
        "<Del>",
        M.sidebar_delete_node,
        {
          desc = "Delete File or Folder with Confirmation",
          buffer = bufnr,
          noremap = true,
          silent = true,
          nowait = true,
        }
      )
      vim.keymap.set(
        "n",
        "c",
        api.fs.copy.node,
        { desc = "Copy File or Folder", buffer = bufnr, noremap = true, silent = true, nowait = true }
      )
      vim.keymap.set(
        "n",
        "x",
        api.fs.cut,
        { desc = "Cut File or Folder", buffer = bufnr, noremap = true, silent = true, nowait = true }
      )
      vim.keymap.set(
        "n",
        "p",
        api.fs.paste,
        { desc = "Paste File or Folder", buffer = bufnr, noremap = true, silent = true, nowait = true }
      )
      vim.keymap.set(
        "n",
        "y",
        api.fs.copy.filename,
        { desc = "Copy Filename", buffer = bufnr, noremap = true, silent = true, nowait = true }
      )
      vim.keymap.set(
        "n",
        "Y",
        api.fs.copy.relative_path,
        { desc = "Copy Relative Path", buffer = bufnr, noremap = true, silent = true, nowait = true }
      )
      vim.keymap.set(
        "n",
        "R",
        api.tree.reload,
        { desc = "Refresh Explorer", buffer = bufnr, noremap = true, silent = true, nowait = true }
      )
      vim.keymap.set(
        "n",
        "H",
        api.tree.toggle_hidden_filter,
        { desc = "Toggle Hidden Files", buffer = bufnr, noremap = true, silent = true, nowait = true }
      )
      vim.keymap.set(
        "n",
        "W",
        api.tree.collapse_all,
        { desc = "Collapse All Folders", buffer = bufnr, noremap = true, silent = true, nowait = true }
      )
      vim.keymap.set(
        "n",
        "E",
        api.tree.expand_all,
        { desc = "Expand All Folders", buffer = bufnr, noremap = true, silent = true, nowait = true }
      )

      -- Searchbar / Live Filter for Sidebar Files (/ or f or Ctrl+F to filter, F to clear)
      vim.keymap.set("n", "/", function()
        pcall(vim.cmd, "stopinsert")
        api.live_filter.start()
      end, { desc = "Filter Files in Sidebar", buffer = bufnr, noremap = true, silent = true, nowait = true })
      vim.keymap.set("n", "f", function()
        pcall(vim.cmd, "stopinsert")
        api.live_filter.start()
      end, { desc = "Filter Files in Sidebar", buffer = bufnr, noremap = true, silent = true, nowait = true })
      vim.keymap.set("n", "<C-f>", function()
        pcall(vim.cmd, "stopinsert")
        api.live_filter.start()
      end, { desc = "Filter Files in Sidebar", buffer = bufnr, noremap = true, silent = true, nowait = true })
      vim.keymap.set("n", "F", function()
        api.live_filter.clear()
      end, { desc = "Clear Filter in Sidebar", buffer = bufnr, noremap = true, silent = true, nowait = true })
      vim.keymap.set({ "n", "i", "v", "s" }, "<Esc>", function()
        pcall(api.live_filter.clear)
        local ed = find_editor_win()
        if ed and vim.api.nvim_win_is_valid(ed) then
          vim.api.nvim_set_current_win(ed)
          local eb = vim.api.nvim_win_get_buf(ed)
          if
            eb
            and vim.api.nvim_buf_is_valid(eb)
            and vim.bo[eb].modifiable
            and not vim.bo[eb].readonly
            and vim.bo[eb].buftype == ""
            and vim.bo[eb].filetype ~= "minimal_home"
            and vim.bo[eb].filetype ~= "NvimTree"
          then
            pcall(vim.cmd, "startinsert")
          end
        end
      end, {
        desc = "Clear Filter & Return to Editor",
        buffer = bufnr,
        noremap = true,
        silent = true,
        nowait = true,
      })

      -- Resize Sidebar with Alt+Left / Alt+Right
      local function shrink_sb()
        get_terminal().resize_sidebar(-2)
      end
      local function grow_sb()
        get_terminal().resize_sidebar(2)
      end
      for _, k in ipairs({ "<M-Left>", "<A-Left>" }) do
        vim.keymap.set(
          { "n", "i", "v", "s" },
          k,
          shrink_sb,
          { desc = "Shrink Sidebar Width", buffer = bufnr, noremap = true, silent = true }
        )
      end
      for _, k in ipairs({ "<M-Right>", "<A-Right>" }) do
        vim.keymap.set(
          { "n", "i", "v", "s" },
          k,
          grow_sb,
          { desc = "Grow Sidebar Width", buffer = bufnr, noremap = true, silent = true }
        )
      end
    end

    local initial_cfg = get_themes().FontEngine and get_themes().FontEngine.get_config() or {}
    local sb_cfg = initial_cfg.sidebar
      or { width = 24, icon_padding = " ", indent_width = 2, chevron_style = 1, git_badge = 1 }
    local chev = (
      get_themes().FontEngine
      and get_themes().FontEngine.chevron_styles
      and get_themes().FontEngine.chevron_styles[sb_cfg.chevron_style]
    ) or { id = "sleek", closed = "›", open = "⌄" }
    local git_opt = (
      get_themes().FontEngine
      and get_themes().FontEngine.git_badge_styles
      and get_themes().FontEngine.git_badge_styles[sb_cfg.git_badge]
    ) or { placement = "after", show = true, style = "dot" }
    local git_glyphs = {
      unstaged = (git_opt.style == "dot") and "●" or "M",
      staged = (git_opt.style == "dot") and "●" or "A",
      unmerged = "!",
      renamed = "R",
      untracked = (git_opt.style == "dot") and "●" or "U",
      deleted = "D",
      ignored = "·",
    }
    M.sidebar_width = tonumber(vim.g._minimal_saved_sidebar_width) or tonumber(sb_cfg.width) or M.sidebar_width or 24

    tree.setup({
      on_attach = sidebar_on_attach,
      disable_netrw = true,
      hijack_netrw = true,
      hijack_cursor = false, -- Standard block cursor in sidebar
      sync_root_with_cwd = true, -- Only show files and folders of directory opened in editor
      respect_buf_cwd = true,
      sort = minimal_tree_sort,
      update_focused_file = {
        enable = true,
        update_root = false,
      },
      filesystem_watchers = {
        enable = true,
        debounce_delay = 600,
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
        timeout = 400,
      },
      diagnostics = {
        enable = true,
        show_on_dirs = false,
        show_on_open_dirs = false,
        debounce_delay = 250,
        severity = {
          min = vim.diagnostic.severity.WARN,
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
        width = function()
          return M.sidebar_width or 24
        end,
        side = "left",
        signcolumn = "no",
        cursorline = true, -- Highlights row under block cursor
        preserve_window_proportions = true,
      },
      renderer = {
        highlight_git = "name", -- Highlights filename for git changes while preserving icon colors
        highlight_diagnostics = "name", -- Highlights filename with Red/Yellow/Blue while preserving authentic logo icon colors!
        highlight_opened_files = "name",
        root_folder_label = false, -- Hides '..' root line so Enter never executes cd ..
        group_empty = ((minimal_prefs.prefs or {}).explorerGroupEmpty == true),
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
          enable = false,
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
            file = ((minimal_prefs.prefs or {}).showFileIcons ~= false),
            folder = ((minimal_prefs.prefs or {}).showFolderIcons ~= false),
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
        dotfiles = not (minimal_prefs.prefs.explorerShowHidden ~= false),
        custom = { "^\\.git$", "^node_modules$", "^\\.venv$", "^__pycache__$", "^\\.cache$" },
      },
      actions = {
        change_dir = {
          enable = false, -- Prevent accidental cd ..
        },
        open_file = {
          quit_on_open = false,
          resize_window = false, -- Keep window size stable
          window_picker = {
            enable = false,
            exclude = {
              filetype = { "terminal", "NvimTree", "minimal_home" },
              buftype = { "terminal", "nofile" },
            },
          },
        },
      },
    })

    -- Automatically wipe buffers and notify LSP when files or folders are removed
    api.events.subscribe(api.events.Event.FileRemoved, function(data)
      if data and data.fname then
        M.wipe_buffer_for_path(data.fname, false)
        if M.notify_lsp_file_deleted then
          M.notify_lsp_file_deleted(data.fname)
        end
      end
    end)

    api.events.subscribe(api.events.Event.FolderRemoved, function(data)
      if data and data.folder_name then
        M.wipe_buffer_for_path(data.folder_name, true)
        if M.notify_lsp_file_deleted then
          M.notify_lsp_file_deleted(data.folder_name)
        end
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
        if M.notify_lsp_watched_file then
          M.notify_lsp_watched_file(data.fname, 1)
        end
      end
    end)

    -- Sidebar Git & Diagnostics colors (respect active light/dark theme)
    M.apply_nvimtree_theme_highlights = function()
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
        if #h ~= 6 then
          return nil
        end
        return tonumber(h:sub(1, 2), 16), tonumber(h:sub(3, 4), 16), tonumber(h:sub(5, 6), 16)
      end
      local function rgb_to_hex(r, g, b)
        r = math.max(0, math.min(255, math.floor(r + 0.5)))
        g = math.max(0, math.min(255, math.floor(g + 0.5)))
        b = math.max(0, math.min(255, math.floor(b + 0.5)))
        return string.format("#%02x%02x%02x", r, g, b)
      end
      local function mix(h1, h2, t)
        local r1, g1, b1 = hex_to_rgb(h1)
        local r2, g2, b2 = hex_to_rgb(h2)
        if not r1 or not r2 then
          return h1
        end
        return rgb_to_hex(r1 * (1 - t) + r2 * t, g1 * (1 - t) + g2 * t, b1 * (1 - t) + b2 * t)
      end

      local vis_hl = vim.api.nvim_get_hl(0, { name = "Visual", link = false })
      local norm_hl = vim.api.nvim_get_hl(0, { name = "Normal", link = false })
      local fn_hl = vim.api.nvim_get_hl(0, { name = "Function", link = false })
      local kw_hl = vim.api.nvim_get_hl(0, { name = "Keyword", link = false })
      local vis_bg = (vis_hl and vis_hl.bg) and string.format("#%06x", vis_hl.bg)
        or (is_light and "#dce4f0" or "#3e4451")
      local norm_bg = (norm_hl and norm_hl.bg) and string.format("#%06x", norm_hl.bg)
        or (is_light and "#f6f4ef" or "#1e222a")
      local norm_fg = (norm_hl and norm_hl.fg) and string.format("#%06x", norm_hl.fg)
        or (is_light and "#1e2430" or "#e2ebf5")
      local accent = (fn_hl and fn_hl.fg) and string.format("#%06x", fn_hl.fg)
        or (kw_hl and kw_hl.fg) and string.format("#%06x", kw_hl.fg)
        or (is_light and "#2468c8" or "#61afef")

      -- Theme-aware tint: subtle when unfocused, distinct accent tint when focused
      -- so the user always knows whether focus is in the sidebar vs editor.
      local sidebar_sel_bg_unfocused = mix(norm_bg, accent, is_light and 0.04 or 0.05)
      if sidebar_sel_bg_unfocused:lower() == vis_bg:lower() then
        sidebar_sel_bg_unfocused = mix(norm_bg, accent, is_light and 0.08 or 0.10)
      end
      if sidebar_sel_bg_unfocused:lower() == vis_bg:lower() then
        sidebar_sel_bg_unfocused = is_light and "#eef2f7" or "#252a33"
      end
      local sidebar_sel_bg_focused = mix(norm_bg, accent, is_light and 0.22 or 0.26)
      if sidebar_sel_bg_focused:lower() == vis_bg:lower() then
        sidebar_sel_bg_focused = mix(norm_bg, accent, is_light and 0.28 or 0.34)
      end
      _G._sidebar_sel_bg_unfocused = sidebar_sel_bg_unfocused
      _G._sidebar_sel_bg_focused = sidebar_sel_bg_focused
      _G._sidebar_accent_fg = accent
      _G._sidebar_norm_fg = norm_fg
      if _G.update_sidebar_focus_visuals then
        _G.update_sidebar_focus_visuals(vim.bo.filetype == "NvimTree", true)
      else
        local is_sb_focused = (vim.bo.filetype == "NvimTree")
        local sidebar_sel_bg = is_sb_focused and sidebar_sel_bg_focused or sidebar_sel_bg_unfocused
        vim.api.nvim_set_hl(0, "NvimTreeCursorLine", { bg = sidebar_sel_bg })
        vim.api.nvim_set_hl(0, "NvimTreeCursorLineNr", { bg = sidebar_sel_bg })
        pcall(
          vim.api.nvim_set_hl,
          0,
          "NvimTreeCursor",
          { bg = sidebar_sel_bg, fg = sidebar_sel_bg, blend = 100, nocombine = true }
        )
        pcall(
          vim.api.nvim_set_hl,
          0,
          "SidebarCursorHidden",
          { blend = 100, nocombine = true, fg = sidebar_sel_bg, bg = sidebar_sel_bg }
        )
        pcall(
          vim.api.nvim_set_hl,
          0,
          "CursorHidden",
          { blend = 100, nocombine = true, fg = sidebar_sel_bg, bg = sidebar_sel_bg }
        )
        pcall(vim.api.nvim_set_hl, 0, "NvimTreeSelectedFile", { bg = sidebar_sel_bg, fg = norm_fg, bold = true })
        pcall(vim.api.nvim_set_hl, 0, "NvimTreeSelectedFileHL", { bg = sidebar_sel_bg, fg = norm_fg, bold = true })
      end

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
    M.apply_nvimtree_theme_highlights()
    if M.reapply_all_icon_colors then
      M.reapply_all_icon_colors()
    end

    -- Normalize external startup targets (file:// URIs, ~, quotes, C:\, relative)
    local function clean_startup_target(raw)
      if raw == "-p" then
        return ""
      end
      if resolve_input_path then
        return resolve_input_path(raw)
      end
      return raw or ""
    end

    local function startup_argv()
      local out = {}
      for _, a in ipairs(vim.fn.argv()) do
        if a ~= "-p" then
          table.insert(out, a)
        end
      end
      return out
    end

    local function find_root_for_file(abs_file)
      local fdir = vim.fn.fnamemodify(abs_file, ":h")
      -- Climb to nearest existing ancestor directory when creating a new nested path
      local probe = fdir
      while probe and probe ~= "" and vim.fn.isdirectory(probe) ~= 1 do
        local parent = vim.fn.fnamemodify(probe, ":h")
        if not parent or parent == "" or parent == probe then
          break
        end
        probe = parent
      end
      if vim.fn.isdirectory(probe) ~= 1 then
        return normalize_dir_path and normalize_dir_path(vim.fn.getcwd()) or vim.fn.getcwd()
      end
      local git_hit = vim.fs.find(".git", { path = probe, upward = true })[1]
      if git_hit then
        return vim.fn.fnamemodify(git_hit, ":h")
      end
      return normalize_dir_path and normalize_dir_path(probe) or probe
    end

    local function norm_buf_abs(buf)
      if not buf or not vim.api.nvim_buf_is_valid(buf) then
        return ""
      end
      local n = vim.api.nvim_buf_get_name(buf)
      if n == "" then
        return ""
      end
      return clean_startup_target(n)
    end

    -- Automatically open sidebar on startup
    local function open_sidebar_on_startup(data)
      local target = clean_startup_target((data and data.file) or "")
      if (target == "" or target:match("NvimTree")) and #startup_argv() > 0 then
        target = clean_startup_target(startup_argv()[1] or "")
      end

      local is_dir = false
      local dir_path = nil

      if target ~= "" and vim.fn.isdirectory(target) == 1 then
        is_dir = true
        dir_path = normalize_dir_path and normalize_dir_path(target) or vim.fn.fnamemodify(target, ":p"):gsub("/+$", "")
      elseif target == "." then
        is_dir = true
        dir_path = vim.fn.getcwd()
      elseif target:match("NvimTree") or (vim.bo and vim.bo.filetype == "NvimTree") then
        if #startup_argv() > 0 then
          local arg0 = clean_startup_target(startup_argv()[1] or "")
          if arg0 ~= "" and vim.fn.isdirectory(arg0) == 1 then
            is_dir = true
            dir_path = normalize_dir_path and normalize_dir_path(arg0) or vim.fn.fnamemodify(arg0, ":p"):gsub("/+$", "")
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
          "index.html",
          "main.py",
          "app.py",
          "index.js",
          "index.ts",
          "App.tsx",
          "App.jsx",
          "src/index.html",
          "src/main.py",
          "src/app.py",
          "src/App.tsx",
          "src/App.jsx",
          "src/index.js",
          "src/index.ts",
          "package.json",
          "README.md",
          "Cargo.toml",
          "go.mod",
          "Makefile",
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
              if not name then
                break
              end
              if t == "file" and not name:match("^%.") then
                table.insert(cand_files, name)
              end
            end
            table.sort(cand_files, minimal_natural_name_less)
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
          if vim.bo.filetype == "" then
            pcall(vim.cmd, "filetype detect")
          end
          pcall(vim.cmd, "startinsert")
        else
          if get_homescreen().open_homescreen then
            get_homescreen().open_homescreen()
          end
        end

        -- Synchronous: deferring this past first paint makes the sidebar
        -- pop in and shift the editor (visible startup blink).
        local tree_win = api.tree.winid()
        if tree_win and vim.api.nvim_win_is_valid(tree_win) then
          if
            vim.api.nvim_win_is_valid(tree_win) and vim.api.nvim_win_get_width(tree_win) ~= (M.sidebar_width or 24)
          then
            pcall(vim.api.nvim_win_set_width, tree_win, M.sidebar_width or 24)
          end
        end
        local editor = find_editor_win()
        if editor and vim.api.nvim_win_is_valid(editor) then
          vim.api.nvim_set_current_win(editor)
          if entry then
            pcall(vim.cmd, "startinsert")
          end
        end
        return
      elseif #startup_argv() > 0 then
        vim.g.explicit_workspace_opened = true
        local arg_file = clean_startup_target(startup_argv()[1] or "")
        local abs_file = (arg_file ~= "") and clean_startup_target(arg_file) or ""
        local target_root = (abs_file ~= "") and find_root_for_file(abs_file) or vim.fn.getcwd()
        if target_root ~= "" and vim.fn.isdirectory(target_root) == 1 then
          pcall(vim.cmd.cd, target_root)
        end

        -- Open NvimTree at saved width FIRST so the editor buffer appears in
        -- its final split position without jumping right after opening.
        do
          for _, w in ipairs(vim.api.nvim_list_wins()) do
            if vim.api.nvim_win_is_valid(w) then
              local wb = vim.api.nvim_win_get_buf(w)
              local wnm = vim.api.nvim_buf_get_name(wb)
              if wnm:match("NvimTree_") and vim.bo[wb].filetype ~= "NvimTree" and #vim.api.nvim_list_wins() > 1 then
                pcall(vim.api.nvim_win_close, w, true)
              end
            end
          end
          vim.g.minimal_ignore_tree_stopinsert = true
          if target_root ~= "" and vim.fn.isdirectory(target_root) == 1 then
            pcall(api.tree.change_root, target_root)
          end
          pcall(api.tree.open, { focus = false, find_file = false })
          local tree_win = api.tree.winid()
          if tree_win and vim.api.nvim_win_is_valid(tree_win) then
            pcall(function()
              vim.wo[tree_win].winfixwidth = true
            end)
            if vim.api.nvim_win_get_width(tree_win) ~= (M.sidebar_width or 24) then
              pcall(vim.api.nvim_win_set_width, tree_win, M.sidebar_width or 24)
            end
          end
        end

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
          if vim.bo.filetype == "" then
            pcall(vim.cmd, "filetype detect")
          end
          pcall(api.tree.find_file, { buf = abs_file, focus = false })
        end
        vim.g.minimal_ignore_tree_stopinsert = false
        pcall(vim.cmd, "startinsert")

        do
          local cur_ed = find_editor_win()
          if cur_ed and vim.api.nvim_win_is_valid(cur_ed) then
            vim.api.nvim_set_current_win(cur_ed)
            local cur_buf = vim.api.nvim_win_get_buf(cur_ed)
            if
              vim.bo[cur_buf].buftype == ""
              and vim.bo[cur_buf].filetype ~= "NvimTree"
              and not vim.b[cur_buf].is_renaming
              and not vim.b[cur_buf].is_picker
              and vim.fn.mode() ~= "i"
              and vim.fn.mode() ~= "s"
            then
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

    safe_autocmd({ "VimEnter" }, { callback = open_sidebar_on_startup })
    if vim.v.vim_did_enter == 1 then
      open_sidebar_on_startup({ file = startup_argv()[1] or "" })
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

    -- Keep sidebar width stable on real GUI resize and after :restart SessionLoadPost.
    -- Do not listen to WinResized: split create/close fires it and can
    -- cause a resize loop that freezes mouse and keyboard.
    local locking_sidebar_width = false
    safe_autocmd({ "VimResized", "SessionLoadPost" }, {
      callback = function(ev)
        if ev and ev.event == "SessionLoadPost" then
          for _, w in ipairs(vim.api.nvim_list_wins()) do
            if vim.api.nvim_win_is_valid(w) then
              local wb = vim.api.nvim_win_get_buf(w)
              local wnm = vim.api.nvim_buf_get_name(wb)
              if wnm:match("NvimTree_") and vim.bo[wb].filetype ~= "NvimTree" and #vim.api.nvim_list_wins() > 1 then
                pcall(vim.api.nvim_win_close, w, true)
              end
            end
          end
          local ok_s, sess = pcall(require, "minimal_session")
          if ok_s and sess and sess.reapply_after_session_load then
            pcall(sess.reapply_after_session_load)
          end
        end
        if locking_sidebar_width then
          return
        end
        if not api.tree.is_visible() then
          return
        end
        local tw = api.tree.winid()
        local target_w = M.sidebar_width or 24
        if tw and vim.api.nvim_win_is_valid(tw) then
          pcall(function()
            vim.wo[tw].winfixwidth = true
          end)
          if vim.api.nvim_win_get_width(tw) ~= target_w then
            locking_sidebar_width = true
            pcall(vim.api.nvim_win_set_width, tw, target_w)
            locking_sidebar_width = false
          end
        end
      end,
    })

    -- Close editor cleanly when only the sidebar remains
    safe_autocmd("QuitPre", {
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
      local comm = vim.api.nvim_get_hl(0, { name = "Comment", link = false })
      local fn_h = vim.api.nvim_get_hl(0, { name = "Function", link = false })
      local warn_h = vim.api.nvim_get_hl(0, { name = "WarningMsg", link = false })
      local border_h = vim.api.nvim_get_hl(0, { name = "FloatBorder", link = false })
      local cl_h = vim.api.nvim_get_hl(0, { name = "CursorLine", link = false })
      local nf_h = vim.api.nvim_get_hl(0, { name = "NormalFloat", link = false })

      local hex = function(h, key, fallback)
        return (h and h[key]) and string.format("#%06x", h[key]) or fallback
      end

      local cu = require("minimal_core_utils")
      local tg = cu.get_theme_gradient and cu.get_theme_gradient(6) or nil
      local is_trans = (vim.g.minimal_transparent == true)
      local norm_fg = hex(norm, "fg", is_light and "#16191f" or "#ffffff")
      local raw_norm_bg = hex(norm, "bg", is_light and "#fafbfd" or "#0b0e17")
      local nb = (cu.hex_to_int and cu.hex_to_int(raw_norm_bg)) or (is_light and 0xfafbfd or 0x0b0e17)
      local bar_bg
      local sel_bg
      if is_trans then
        bar_bg = "NONE"
        sel_bg = "NONE"
      elseif cu.blend_rgb then
        local shade = is_light and 0xd8e0ec or 0x04060a
        bar_bg = string.format("#%06x", cu.blend_rgb(nb, shade, is_light and 0.50 or 0.45))
        if is_light then
          sel_bg = string.format("#%06x", cu.blend_rgb(nb, 0xffffff, 0.85))
        else
          local lift_rgb = (cl_h and cl_h.bg and cl_h.bg ~= nb) and cl_h.bg
            or ((nf_h and nf_h.bg and nf_h.bg ~= nb) and nf_h.bg)
            or 0x282f42
          sel_bg = string.format("#%06x", cu.blend_rgb(nb, lift_rgb, 0.65))
        end
      else
        bar_bg = is_light and "#e8edf5" or "#080a11"
        sel_bg = is_light and "#ffffff" or "#141827"
      end
      local muted_fg = hex(comm, "fg", is_light and "#525b68" or "#6c7086")
      local close_sel_fg = is_light and "#2f3540" or "#abb2bf"
      local accent_fg = (tg and tg.stops and string.format("#%06x", tg.stops[1]))
        or hex(fn_h, "fg", is_light and "#0052cc" or "#61afef")
      local mod_fg = hex(warn_h, "fg", is_light and "#944a00" or "#fab387")
      local sep_fg = hex(border_h, "fg", is_light and "#dce2ec" or "#1c1f26")
      local tab_fg = (tg and tg.stops and string.format("#%06x", tg.stops[2])) or accent_fg

      return {
        fill = { bg = bar_bg },
        background = { fg = muted_fg, bg = bar_bg },
        buffer_visible = { fg = muted_fg, bg = bar_bg },
        buffer_selected = {
          fg = is_light and norm_fg or "#ffffff",
          sp = accent_fg,
          bg = sel_bg,
          bold = true,
          italic = false,
          underline = false,
        },
        close_button = { fg = muted_fg, bg = bar_bg },
        close_button_visible = { fg = muted_fg, bg = bar_bg },
        close_button_selected = { fg = close_sel_fg, bg = sel_bg },
        modified = { fg = mod_fg, bg = bar_bg },
        modified_visible = { fg = mod_fg, bg = bar_bg },
        modified_selected = { fg = mod_fg, bg = sel_bg },
        duplicate = { fg = muted_fg, bg = bar_bg, italic = false },
        duplicate_visible = { fg = muted_fg, bg = bar_bg, italic = false },
        duplicate_selected = { fg = is_light and norm_fg or "#ffffff", bg = sel_bg, italic = false },
        tab = { fg = muted_fg, bg = bar_bg },
        tab_selected = { fg = tab_fg, bg = sel_bg, bold = true },
        separator = { fg = bar_bg, bg = bar_bg },
        separator_visible = { fg = bar_bg, bg = bar_bg },
        separator_selected = { fg = sel_bg, bg = sel_bg },
        offset_separator = { fg = sep_fg, bg = bar_bg },
        indicator_selected = { fg = accent_fg, bg = sel_bg, bold = true },
      }
    end

    -- Git header probe without blocking the UI thread: async vim.system + TTL cache.
    local git_header_cache = {}
    local git_probe_inflight = {}
    local git_cache_ttl = (vim.fn.has("win32") == 1) and 15 or 10
    local last_sidebar_header_text = nil
    local last_sidebar_is_git = nil

    local function apply_sidebar_header_ui(header_text, is_git)
      if header_text ~= last_sidebar_header_text then
        last_sidebar_header_text = header_text
        M.setup_bufferline_with_header(header_text)
      end
      if is_git ~= last_sidebar_is_git then
        last_sidebar_is_git = is_git
        local fg = is_git and ((vim.o.background == "light") and "#2f7d4f" or "#7ee787")
          or ((vim.o.background == "light") and "#2c313c" or "#ffffff")
        pcall(vim.api.nvim_set_hl, 0, "sidebar_header", { fg = fg, bold = true })
      end
    end

    local function format_sidebar_header(cwd, git_info)
      local name = vim.fn.fnamemodify(cwd, ":t")
      if name == "" or name == "/" then
        name = cwd
      end
      local branch = ""
      if git_info and git_info.is_git and git_info.branch and git_info.branch ~= "" then
        branch = "   " .. vim.trim(git_info.branch)
      end
      local sw = (M.sidebar_width or 24) - 4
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
    M.invalidate_git_header_cache = function()
      git_header_cache = {}
    end

    M.sidebar_header_text = function()
      local cwd = (safe_getcwd and safe_getcwd()) or vim.fn.getcwd()
      return format_sidebar_header(
        cwd,
        git_header_info(cwd, function()
          if M.refresh_sidebar_header then
            pcall(M.refresh_sidebar_header)
          end
        end)
      )
    end

    M.setup_bufferline_with_header = function(header_text)
      -- bufferline.setup() always requires bufferline.hover even when hover is
      -- disabled. mousemoveevent is off in this config so the hover handler can
      -- never fire; stub the module to skip loading it (~5 ms of startup).
      if not vim.o.mousemoveevent and package.loaded["bufferline.hover"] == nil then
        package.loaded["bufferline.hover"] = { setup = function() end }
      end
      bufferline.setup({
        options = {
          mode = "buffers",
          style_preset = bufferline.style_preset.default,
          themable = true,
          numbers = "none",
          close_command = function(bufnr)
            M.close_buffer(bufnr)
          end,
          right_mouse_command = nil,
          left_mouse_command = function(bufnr)
            local cur = vim.api.nvim_get_current_win()
            local ed = nil
            if cur and vim.api.nvim_win_is_valid(cur) and vim.api.nvim_win_get_config(cur).relative == "" then
              local b = vim.api.nvim_win_get_buf(cur)
              if
                vim.api.nvim_buf_is_valid(b)
                and vim.bo[b].buftype == ""
                and vim.bo[b].filetype ~= "NvimTree"
                and vim.bo[b].filetype ~= "minimal_home"
              then
                ed = cur
              end
            end
            if not ed then
              ed = find_editor_win()
            end
            if ed then
              vim.api.nvim_set_current_win(ed)
            end
            if bufnr and vim.api.nvim_buf_is_valid(bufnr) then
              pcall(vim.api.nvim_set_current_buf, bufnr)
              pcall(vim.cmd, "startinsert")
            end
          end,
          middle_mouse_command = function(bufnr)
            M.close_buffer(bufnr)
          end,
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
          -- 34 padded every tab far wider than its name (bufferline splits the
          -- surplus left/right around the filename). 20 keeps one space of air
          -- on each side; the slim setting goes tighter still.
          tab_size = 20,
          name_formatter = function(buf)
            if not buf.name or buf.name == "" or buf.name == "[No Name]" then
              return "Untitled"
            end
            return buf.name
          end,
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
            if not ok_d then
              return
            end
            local icon, hl = d.get_icon(fname, ext, { default = true })
            return icon, hl or "DevIconDefault"
          end,
          show_buffer_icons = ((minimal_prefs.prefs or {}).showFileIcons ~= false),
          show_buffer_close_icons = false,
          show_close_icon = false,
          show_tab_indicators = true,
          persist_buffer_sort = true,
          enforce_regular_tabs = false,
          always_show_bufferline = true,
          auto_toggle_bufferline = false,
          separator_style = "none",
          always_show_bufferline = true,
          auto_toggle_bufferline = false,
          custom_filter = function(buf_number)
            local ft = vim.bo[buf_number].filetype
            local bt = vim.bo[buf_number].buftype
            if ft == "NvimTree" or ft == "minimal_home" or bt == "terminal" then
              return false
            end
            if vim.b[buf_number].is_picker or vim.b[buf_number].is_homescreen then
              return false
            end
            local name = vim.api.nvim_buf_get_name(buf_number)
            if name:match("NvimTree_") then
              return false
            end
            -- After reload the homescreen buffer (named "minimal") can lose
            -- its filetype for one frame and show as an empty "minimal"
            -- file tab. Filter the homescreen/phantom "minimal" buffer, while
            -- allowing real unnamed New File buffers ("Untitled").
            if
              name == "minimal"
              or (vim.fn.fnamemodify(name, ":t") == "minimal" and vim.fn.filereadable(name) ~= 1)
            then
              return false
            end
            if not vim.bo[buf_number].buflisted then
              return false
            end
            if bt ~= "" then
              return false
            end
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

    local _explorer_applying = false
    local _explorer_queued = false
    M._last_explorer_sig = nil
    M.apply_explorer_prefs = function(force)
      local pp = minimal_prefs.prefs or {}
      local ok_th, th = pcall(require, "minimal_themes")
      local _cfg = (ok_th and th.FontEngine and th.FontEngine.get_config) and th.FontEngine.get_config() or {}
      local _sb = _cfg.sidebar or {}
      local sig = table.concat({
        tostring(pp.showFileIcons ~= false),
        tostring(pp.showFolderIcons ~= false),
        tostring(pp.explorerShowHidden ~= false),
        tostring(pp.explorerGroupEmpty == true),
        tostring(_sb.width),
        tostring(_sb.indent_width),
        tostring(_sb.icon_padding),
        tostring(_sb.chevron_style),
        tostring(_sb.git_badge),
        tostring(pp.compactIcons ~= false),
      }, "|")
      if not force and M._last_explorer_sig == sig then
        return
      end
      M._last_explorer_sig = sig
      if _explorer_applying then
        _explorer_queued = true
        return
      end
      _explorer_applying = true
      local _ok_call, _err_call = pcall(function()
        -- Re-setup nvim-tree with live explorer prefs (icons, hidden, compact folders, chevrons/padding/indent from font cfg)
        local ok_t, tree = pcall(require, "nvim-tree")
        if ok_t and tree then
          local ok_th, th = pcall(require, "minimal_themes")
          local _cfg = (ok_th and th.FontEngine and th.FontEngine.get_config) and th.FontEngine.get_config() or {}
          local _sb = _cfg.sidebar or {}
          local _chev = (
            (_cfg or {}).sidebar
            and th.FontEngine.chevron_styles
            and th.FontEngine.chevron_styles[_sb.chevron_style]
          ) or { id = "sleek", closed = ">", open = "v" }
          local _git_opt = (
            th.FontEngine
            and th.FontEngine.git_badge_styles
            and th.FontEngine.git_badge_styles[_sb.git_badge]
          ) or { placement = "after", show = true, style = "dot" }
          local _git_glyphs = {
            unstaged = (_git_opt.style == "dot") and "\226\151\143" or "M",
            staged = (_git_opt.style == "dot") and "\226\151\143" or "A",
            unmerged = "!",
            renamed = "R",
            untracked = (_git_opt.style == "dot") and "\226\151\143" or "U",
            deleted = "D",
            ignored = "\194\183",
          }
          -- Re-running nvim-tree.setup() mid-flight breaks a visible explorer
          -- (empty window), so close it first and reopen after — otherwise
          -- toggling explorer settings (icons, hidden files, chevrons) makes
          -- the sidebar vanish or render blank.
          local was_visible = false
          do
            local ok_pre, api_pre = pcall(require, "nvim-tree.api")
            was_visible = (ok_pre and api_pre.tree and api_pre.tree.is_visible and api_pre.tree.is_visible()) or false
            if was_visible and api_pre.tree.close then pcall(api_pre.tree.close) end
          end
          pcall(function()
            local ok_nc, nc = pcall(require, "nvim-tree.config")
            local prev = (ok_nc and nc.u_clone and nc.u_clone()) or {}
            tree.setup(vim.tbl_deep_extend("force", prev, {
              sort = minimal_tree_sort,
              view = {
                width = function()
                  return M.sidebar_width or (tonumber(_sb.width) or 24)
                end,
                side = "left",
                signcolumn = "no",
                cursorline = true,
                preserve_window_proportions = true,
              },
              filters = {
                dotfiles = not (pp.explorerShowHidden ~= false),
                custom = { "^\\.git$", "^node_modules$", "^\\.venv$", "^__pycache__$", "^\\.cache$" },
              },
              renderer = {
                group_empty = (pp.explorerGroupEmpty == true),
                root_folder_label = false,
                indent_width = tonumber(_sb.indent_width) or 2,
                icons = {
                  padding = _sb.icon_padding or " ",
                  git_placement = _git_opt.placement or "after",
                  modified_placement = "after",
                  show = {
                    file = (pp.showFileIcons ~= false),
                    folder = (pp.showFolderIcons ~= false),
                    folder_arrow = (_chev.id ~= "hidden"),
                    git = _git_opt.show,
                    modified = true,
                    diagnostics = true,
                  },
                  glyphs = {
                    folder = { arrow_closed = _chev.closed or ">", arrow_open = _chev.open or "v" },
                    git = _git_glyphs,
                  },
                },
              },
              actions = { open_file = { quit_on_open = false, resize_window = false } },
            }))
            local ok_a, api = pcall(require, "nvim-tree.api")
            if ok_a and api and api.tree then
              if was_visible and api.tree.is_visible and not api.tree.is_visible() then
                -- setup() closed it; bring the sidebar back so the change is visible
                pcall(api.tree.open, { focus = false })
              end
              if api.tree.is_visible and api.tree.is_visible() then
                if api.tree.reload then
                  pcall(api.tree.reload)
                end
                if api.tree.resize and M.sidebar_width then
                  pcall(api.tree.resize, { width = M.sidebar_width })
                end
              end
            end
          end)
        end
        pcall(vim.cmd, "redrawtabline")
        pcall(vim.cmd, "redrawstatus")
      end)
      _explorer_applying = false
      if not _ok_call then
        pcall(vim.notify, "Explorer apply failed: " .. tostring(_err_call), vim.log.levels.WARN)
      end
      if _explorer_queued then
        _explorer_queued = false
        vim.schedule(function()
          M.apply_explorer_prefs()
        end)
      end
    end

    M.refresh_sidebar_header = function()
      local cwd = (safe_getcwd and safe_getcwd()) or vim.fn.getcwd()
      local git_info = git_header_info(cwd, function(async_info)
        local cur_cwd = (safe_getcwd and safe_getcwd()) or vim.fn.getcwd()
        if cur_cwd == cwd then
          apply_sidebar_header_ui(format_sidebar_header(cwd, async_info), async_info.is_git)
        end
      end)
      apply_sidebar_header_ui(format_sidebar_header(cwd, git_info), git_info.is_git)
    end

    last_sidebar_header_text = M.sidebar_header_text()
    M.setup_bufferline_with_header(last_sidebar_header_text)

    -- Refresh sidebar header (cwd basename + git branch) on directory/focus changes
    local header_refresh_timer = (vim.uv or vim.loop).new_timer()
    local header_refresh_cb = vim.schedule_wrap(function()
      M.refresh_sidebar_header()
    end)
    safe_autocmd({ "DirChanged", "VimEnter", "FocusGained" }, {
      callback = function(args)
        if args and args.event == "DirChanged" and M.invalidate_git_header_cache then
          M.invalidate_git_header_cache()
        end
        if header_refresh_timer then
          pcall(header_refresh_timer.stop, header_refresh_timer)
          pcall(header_refresh_timer.start, header_refresh_timer, 300, 0, header_refresh_cb)
        end
      end,
    })

    -- Sync BufferLine & slim separators with the active theme (light or dark)
    M.apply_bufferline_theme_highlights = function()
      local is_light = (vim.o.background == "light")
      local border_h = vim.api.nvim_get_hl(0, { name = "FloatBorder", link = false })
      local sep_fg = (border_h and border_h.fg) and string.format("#%06x", border_h.fg)
        or (is_light and "#dce2ec" or "#2c313c")

      local ok_icons, minimal_icons = pcall(require, "minimal_icons")
      if ok_icons and minimal_icons and minimal_icons.apply_highlights then
        pcall(minimal_icons.apply_highlights)
      end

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
        if bl_hl.reset_icon_hl_cache then
          pcall(bl_hl.reset_icon_hl_cache)
        end
      end

      _G._sidebar_sep_fg = sep_fg
      _G._sidebar_header_fg = is_light and "#2c313c" or "#ffffff"
      vim.api.nvim_set_hl(0, "WinSeparator", { fg = sep_fg, bg = "NONE", bold = false })
      vim.api.nvim_set_hl(0, "VertSplit", { fg = sep_fg, bg = "NONE", bold = false })
      if _G.update_sidebar_focus_visuals then
        _G.update_sidebar_focus_visuals(vim.bo.filetype == "NvimTree", true)
      else
        vim.api.nvim_set_hl(0, "NvimTreeWinSeparator", { fg = sep_fg, bg = "NONE", bold = false })
        vim.api.nvim_set_hl(0, "sidebar_header", { fg = _G._sidebar_header_fg, bold = true })
      end
      pcall(vim.cmd, "redrawtabline")
    end

    safe_autocmd({ "ColorScheme", "VimEnter" }, {
      callback = function()
        local _started = _G._minimal_theme_apply_started_at
        if _G._minimal_theme_applying and _started and ((vim.uv or vim.loop).now() - _started) < 2000 then
          return
        end
        -- Synchronous: deferring made bufferline/icon colors pop in one
        -- tick after the colorscheme text itself repainted.
        if M.apply_bufferline_theme_highlights then
          M.apply_bufferline_theme_highlights()
        end
        if M.reapply_all_icon_colors then
          M.reapply_all_icon_colors()
        end
        if _G.apply_statusline_capsule_highlights then
          pcall(_G.apply_statusline_capsule_highlights)
        end
      end,
    })
  end
  -- Clear italic defaults added by BufferLine during ensure_ui_chrome
  pcall(function()
    for hl_name, hl_def in pairs(vim.api.nvim_get_hl(0, {})) do
      if hl_name:sub(1, 10) == "BufferLine" and type(hl_def) == "table" and not hl_def.link and (hl_def.italic == true or (type(hl_def.cterm) == "table" and hl_def.cterm.italic == true)) then
        hl_def.italic = false
        hl_def.default = nil
        if type(hl_def.cterm) == "table" then hl_def.cterm.italic = false end
        pcall(vim.api.nvim_set_hl, 0, hl_name, hl_def)
      end
    end
  end)
end -- end M.ensure_ui_chrome

-- ensure_ui_chrome is invoked lazily after UIEnter / first paint
-- (see bottom): chrome must exist before first paint or the sidebar
-- opening shifts the editor horizontally after the first frame.

-- Track file disk presence on read & write
safe_autocmd({ "BufReadPost", "BufWritePost" }, {
  callback = function(args)
    if args.buf and vim.api.nvim_buf_is_valid(args.buf) then
      local n = vim.api.nvim_buf_get_name(args.buf)
      if n ~= "" and (vim.uv or vim.loop).fs_stat(n) then
        local was_on_disk = vim.b[args.buf].was_on_disk
        vim.b[args.buf].was_on_disk = true
        if args.event == "BufWritePost" and vim.bo[args.buf].buftype == "" and M.notify_lsp_watched_file then
          M.notify_lsp_watched_file(n, was_on_disk and 2 or 1)
        end
      end
    end
  end,
})

-- Auto-sync open buffers when returning to editor or switching buffers.
safe_autocmd({ "FocusGained", "TermLeave", "TermClose" }, {
  callback = function()
    if not vim.g.minimal_is_quitting and M.sync_buffers_with_disk then
      M.sync_buffers_with_disk()
    end
  end,
})
-- Slow background check. This only scans open editor buffers.
local disk_sync_timer = (vim.uv or vim.loop).new_timer()
if disk_sync_timer then
  disk_sync_timer:start(
    15000,
    15000,
    vim.schedule_wrap(function()
      if not vim.g.minimal_is_quitting and M.sync_buffers_with_disk and vim.api.nvim_get_mode().mode ~= "i" then
        M.sync_buffers_with_disk()
      end
    end)
  )
end

-- Tab Position Reordering (VS Code style) & User Commands
M.move_tab_left = function()
  local ok, bl = pcall(require, "bufferline")
  if ok and bl.move then
    bl.move(-1)
  end
end

M.move_tab_right = function()
  local ok, bl = pcall(require, "bufferline")
  if ok and bl.move then
    bl.move(1)
  end
end

M.move_tab_to = function(pos)
  local num = tonumber(pos)
  if not num then
    return
  end
  local ok, bl = pcall(require, "bufferline")
  if ok and bl.move_to then
    bl.move_to(num)
  end
end

vim.api.nvim_create_user_command("TabMoveLeft", function()
  M.move_tab_left()
end, { desc = "Move active tab left" })
vim.api.nvim_create_user_command("TabMoveRight", function()
  M.move_tab_right()
end, { desc = "Move active tab right" })
vim.api.nvim_create_user_command("TabMove", function(opts)
  M.move_tab_to(opts.args)
end, { nargs = 1, desc = "Move active tab to position n" })
vim.api.nvim_create_user_command("BufferMove", function(opts)
  M.move_tab_to(opts.args)
end, { nargs = 1, desc = "Move active buffer to position n" })
vim.api.nvim_create_user_command("BufferLineMovePrev", function()
  M.move_tab_left()
end, { desc = "Move active tab left" })
vim.api.nvim_create_user_command("BufferLineMoveNext", function()
  M.move_tab_right()
end, { desc = "Move active tab right" })

-- Toggle opened files inside editor like VS Code (follows visual bufferline order)
M.tab_next = function()
  local ok, bl = pcall(require, "bufferline")
  if ok and bl.cycle then
    bl.cycle(1)
    if vim.bo.buftype == "" and vim.bo.filetype ~= "NvimTree" then
      pcall(vim.cmd, "startinsert")
    end
    return
  end
  local bufs = get_listed_editor_bufs()
  if #bufs <= 1 then
    return
  end
  local cur = vim.api.nvim_get_current_buf()
  local idx = 1
  for i, b in ipairs(bufs) do
    if b == cur then
      idx = i
      break
    end
  end
  local next_idx = (idx % #bufs) + 1
  local target = bufs[next_idx]
  if target and vim.api.nvim_buf_is_valid(target) then
    pcall(vim.api.nvim_set_current_buf, target)
    pcall(vim.cmd, "startinsert")
  end
end

M.tab_prev = function()
  local ok, bl = pcall(require, "bufferline")
  if ok and bl.cycle then
    bl.cycle(-1)
    if vim.bo.buftype == "" and vim.bo.filetype ~= "NvimTree" then
      pcall(vim.cmd, "startinsert")
    end
    return
  end
  local bufs = get_listed_editor_bufs()
  if #bufs <= 1 then
    return
  end
  local cur = vim.api.nvim_get_current_buf()
  local idx = 1
  for i, b in ipairs(bufs) do
    if b == cur then
      idx = i
      break
    end
  end
  local prev_idx = idx - 1
  if prev_idx < 1 then
    prev_idx = #bufs
  end
  local target = bufs[prev_idx]
  if target and vim.api.nvim_buf_is_valid(target) then
    pcall(vim.api.nvim_set_current_buf, target)
    pcall(vim.cmd, "startinsert")
  end
end

M.is_unnamed_unsaved = function(bufnr)
  if not bufnr or not vim.api.nvim_buf_is_valid(bufnr) then
    return false
  end
  if vim.bo[bufnr].buftype ~= "" or not vim.bo[bufnr].modified then
    return false
  end
  if vim.api.nvim_buf_get_name(bufnr) ~= "" then
    return false
  end
  local lines = vim.api.nvim_buf_get_lines(bufnr, 0, -1, false)
  return (#lines > 1) or (#lines == 1 and lines[1] ~= "")
end

-- Close active file from editor (Ctrl+W) with unsaved untitled buffer guard
M.close_buffer = function(bufnr, opts)
  opts = opts or {}
  bufnr = bufnr or vim.api.nvim_get_current_buf()
  if vim.bo[bufnr].filetype == "NvimTree" then
    return
  end
  if vim.bo[bufnr].filetype == "minimal_home" or vim.b[bufnr].is_homescreen then
    return
  end
  if vim.bo[bufnr].buftype == "terminal" then
    M.toggle_terminal()
    return
  end

  if not opts.force and M.is_unnamed_unsaved(bufnr) and M.minimal_confirm then
    M.minimal_confirm({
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
        if M.save_file_as then
          M.save_file_as(bufnr)
        end
      elseif idx == 2 then
        M.close_buffer(bufnr, { force = true })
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
    local cur = vim.api.nvim_get_current_buf()
    if bufnr == cur then
      M.tab_prev()
    end
    vim.bo[bufnr].buflisted = false
    vim.schedule(function()
      if vim.api.nvim_buf_is_valid(bufnr) then
        pcall(vim.cmd, "silent! bdelete! " .. bufnr)
      end
    end)
    local _cb = vim.api.nvim_get_current_buf()
    if
      _cb
      and vim.api.nvim_buf_is_valid(_cb)
      and vim.bo[_cb].buftype == ""
      and vim.bo[_cb].modifiable
      and vim.bo[_cb].filetype ~= "NvimTree"
      and vim.bo[_cb].filetype ~= "minimal_home"
      and not vim.b[_cb].is_homescreen
    then
      pcall(vim.cmd, "startinsert")
    end
  else
    vim.bo[bufnr].buflisted = false
    pcall(vim.cmd, "silent! bdelete! " .. bufnr)
    if get_homescreen().open_homescreen then
      get_homescreen().open_homescreen()
    else
      vim.cmd("enew")
      pcall(vim.cmd, "startinsert")
    end
  end
end

-- Session persistence/autosave extracted to minimal_session (loaded here
-- to preserve registration order relative to the chrome code above).
pcall(require, "minimal_session")

-- =============================================================================
-- 24. PILLAR 4: WORKFLOW FLUIDITY (Zen Mode & In-Editor Markdown Live Preview)
-- =============================================================================

-- A. Zen / Focus Mode (F11 / Ctrl+K Z)
M.is_zen_active = false
_G.is_zen_active = false
M.zen_saved_state = {}

M.toggle_zen_mode = function()
  local ok_t, api = pcall(require, "nvim-tree.api")
  if M.is_zen_active then
    M.is_zen_active = false
    _G.is_zen_active = false
    local s = M.zen_saved_state or {}
    if _G.sync_top_tabline then
      pcall(_G.sync_top_tabline)
    else
      vim.opt.showtabline = s.showtabline or 2
    end
    vim.opt.laststatus = (s.laststatus ~= nil) and s.laststatus or 0
    local saved_wb = s.winbars or {}
    for _, w in ipairs(vim.api.nvim_list_wins()) do
      if vim.api.nvim_win_is_valid(w) and vim.api.nvim_win_get_config(w).relative == "" then
        if M.update_window_winbar then
          M.update_window_winbar(w)
        elseif saved_wb[w] then
          pcall(function()
            vim.wo[w].winbar = saved_wb[w]
          end)
        end
      end
    end
    if not M.update_window_winbar and s.winbar and s.win and vim.api.nvim_win_is_valid(s.win) then
      pcall(function()
        vim.wo[s.win].winbar = s.winbar
      end)
    end
    if s.was_tree_open and ok_t then
      pcall(api.tree.open, { focus = false })
    end
    vim.notify("Zen Mode off", vim.log.levels.INFO)
  else
    local cur_win = vim.api.nvim_get_current_win()
    local was_tree = (ok_t and api.tree.is_visible()) or false
    local winbars = {}
    for _, w in ipairs(vim.api.nvim_list_wins()) do
      if vim.api.nvim_win_is_valid(w) and vim.api.nvim_win_get_config(w).relative == "" then
        winbars[w] = vim.wo[w].winbar
      end
    end
    M.zen_saved_state = {
      showtabline = vim.o.showtabline,
      laststatus = vim.o.laststatus,
      winbar = vim.wo[cur_win].winbar,
      win = cur_win,
      winbars = winbars,
      was_tree_open = was_tree,
    }
    M.is_zen_active = true
    _G.is_zen_active = true
    if was_tree and ok_t then
      pcall(api.tree.close)
    end
    vim.opt.showtabline = 0
    vim.opt.laststatus = 0
    for w, _ in pairs(winbars) do
      if vim.api.nvim_win_is_valid(w) then
        pcall(function()
          vim.wo[w].winbar = nil
        end)
      end
    end
    vim.notify("Zen Mode on (F11 to exit)", vim.log.levels.INFO)
  end
end
vim.api.nvim_create_user_command("ZenMode", function()
  M.toggle_zen_mode()
end, {})

-- Focus Mode (backup only): task + custom Pomodoro + quiet view.
-- Sidebar and terminal stay open so the user can switch files and make
-- new ones. Tab bar hides; status bar stays (timer lives there).
-- Everything added here turns off again when Focus Mode turns off.
-- Stopwatch (backup): time spent coding, all modes. Independent of Focus.
M._stopwatch_state = M._stopwatch_state
  or {
    running = false,
    started_at = 0,
    accumulated = 0,
    _timer = nil,
    _timer_on = false,
  }
local _sw = M._stopwatch_state
_G._minimal_stopwatch = _sw

local function _sw_fmt(sec)
  sec = math.max(0, math.floor(tonumber(sec) or 0))
  local h = math.floor(sec / 3600)
  local m = math.floor((sec % 3600) / 60)
  local s = sec % 60
  if h > 0 then
    return string.format("%d:%02d:%02d", h, m, s)
  end
  return string.format("%d:%02d", m, s)
end

local _sw_save_state
local function _sw_tick()
  if not _sw.running then
    if _sw._timer_on and _sw._timer then
      pcall(function()
        _sw._timer:stop()
      end)
      _sw._timer_on = false
    end
    return
  end
  local e = _sw.elapsed and _sw.elapsed() or 0
  if e > 0 and (e % 30) == 0 then
    _sw_save_state()
  end
  pcall(vim.cmd, "redrawstatus")
end

local function _sw_ensure_tick()
  if _sw._timer_on then
    return
  end
  if not _sw._timer then
    local uv = vim.uv or vim.loop
    if uv then
      _sw._timer = uv.new_timer()
    end
  end
  if _sw._timer then
    _sw._timer:start(0, 1000, vim.schedule_wrap(_sw_tick))
    _sw._timer_on = true
  end
end

function _sw.elapsed()
  if _sw.running and _sw.started_at and _sw.started_at > 0 then
    return (_sw.accumulated or 0) + math.max(0, os.time() - _sw.started_at)
  end
  return _sw.accumulated or 0
end

-- Clickable text for the bar. Timer icon + time.
-- Left click: start/pause. Right click: reset.
-- Statusline click syntax: %@LuaFn@text%X. The third handler argument is
-- the button: "l" left, "r" right, "m" middle.
local _sw_timer_icon = "\u{f2f2}"
local function _sw_sync_bar()
  -- Show the bar while the stopwatch runs, but never over an open terminal:
  -- with the drawer open the line above it stays a clean separator.
  if not (_sw.running == true) then
    return
  end
  local tw = (_G.get_term_win and _G.get_term_win()) or nil
  if tw and vim.api.nvim_win_is_valid(tw) then
    return
  end
  vim.opt_global.laststatus = 2
  vim.opt.laststatus = 2
end
_sw_save_state = function()
  local p = (minimal_prefs and minimal_prefs.prefs) or nil
  if not p then
    return
  end
  p.stopwatchRunning = (_sw.running == true)
  p.stopwatchAccumulated = math.max(0, math.floor(_sw.elapsed and _sw.elapsed() or (_sw.accumulated or 0)))
  if minimal_prefs.save then
    pcall(minimal_prefs.save)
  end
end

local function _sw_restore_state()
  if _sw._restored then
    return
  end
  _sw._restored = true
  local p = (minimal_prefs and minimal_prefs.prefs) or nil
  if not p then
    return
  end
  local acc = math.max(0, math.floor(tonumber(p.stopwatchAccumulated) or 0))
  _sw.accumulated = acc
  _sw.started_at = 0
  _sw.running = false
  if p.stopwatchRunning == true then
    _sw.running = true
    _sw.started_at = os.time()
    _sw_ensure_tick()
    _sw_sync_bar()
  end
end
M.stopwatch_status_segment = function()
  local e = _sw.elapsed()
  return "%@v:lua._G.stopwatch_click@%#StatusLineAccent#" .. _sw_timer_icon .. " %#StatusLine#" .. _sw_fmt(e) .. "%X"
end
_G.minimal_stopwatch_status_segment = M.stopwatch_status_segment

M.start_stopwatch = function()
  if _sw.running then
    return
  end
  _sw.running = true
  _sw_sync_bar()
  _sw.started_at = os.time()
  _sw_ensure_tick()
  _sw_save_state()
  pcall(vim.cmd, "redrawstatus")
  vim.notify("Stopwatch: " .. _sw_fmt(_sw.elapsed()), vim.log.levels.INFO)
end

M.pause_stopwatch = function()
  if not _sw.running then
    return
  end
  _sw.accumulated = _sw.elapsed()
  _sw.started_at = 0
  _sw.running = false
  _sw_save_state()
  pcall(vim.cmd, "redrawstatus")
  vim.notify("Paused: " .. _sw_fmt(_sw.accumulated), vim.log.levels.INFO)
end

M.toggle_stopwatch = function()
  if _sw.running then
    M.pause_stopwatch()
  else
    M.start_stopwatch()
  end
end

M.reset_stopwatch = function()
  _sw.running = false
  local p = (minimal_prefs and minimal_prefs.prefs) or {}
  if not ((_G._minimal_focus and _G._minimal_focus.active == true) or p.focusMode == true) then
    vim.opt_global.laststatus = (p.showStatusBar == false) and 0 or 2
    vim.opt.laststatus = (p.showStatusBar == false) and 0 or 2
  end
  _sw.started_at = 0
  _sw.accumulated = 0
  _sw_save_state()
  pcall(vim.cmd, "redrawstatus")
  vim.notify("Stopwatch reset", vim.log.levels.INFO)
end

-- Click handlers (must be plain globals for %@v:lua._G...@)
_G.stopwatch_start_click = function()
  M.start_stopwatch()
end
_G.stopwatch_pause_click = function()
  M.pause_stopwatch()
end
_G.stopwatch_reset_click = function()
  M.reset_stopwatch()
end
-- One handler for the icon: left click toggles, right click resets.
_G.stopwatch_click = function(_minwid, _clicks, button, _mods)
  if button == "r" then
    M.reset_stopwatch()
  else
    M.toggle_stopwatch()
  end
end
_G.stopwatch_toggle_click = function()
  M.toggle_stopwatch()
end

vim.api.nvim_create_user_command("StopwatchStart", function()
  M.start_stopwatch()
end, {})
vim.api.nvim_create_user_command("StopwatchPause", function()
  M.pause_stopwatch()
end, {})
vim.api.nvim_create_user_command("StopwatchToggle", function()
  M.toggle_stopwatch()
end, {})
vim.api.nvim_create_user_command("StopwatchReset", function()
  M.reset_stopwatch()
end, {})
M.restore_stopwatch_state = function()
  _sw_restore_state()
end
M.save_stopwatch_state = function()
  _sw_save_state()
end

M._focus_state = M._focus_state
  or {
    active = false,
    started_at = nil,
    task = "",
    completed = 0,
    coded_sec = 0,
    session_in_cycle = 0,
    pomo = { phase = "idle", running = false, ends_at = 0, remaining = 0, total = 0 },
    last_done = "",
    _saved_wins = {},
    _saved_bufs = {},
    _saved_tree_open = nil,
    _timer = nil,
    _timer_on = false,
  }
local _focus = M._focus_state
_G._minimal_focus = _focus

local _focus_ensure_tick_fwd, _focus_work_sec_fwd
local function _focus_save_state()
  local p = (minimal_prefs and minimal_prefs.prefs) or nil
  if not p then
    return
  end
  local st = _focus.pomo
  if st.running and st.ends_at and st.ends_at > 0 then
    st.remaining = math.max(0, st.ends_at - os.time())
  end
  p.focusTimerPhase = st.phase or "idle"
  p.focusTimerRunning = (st.running == true)
  p.focusTimerEndsAt = (st.running and st.ends_at) or 0
  p.focusTimerRemaining = math.max(0, math.floor(tonumber(st.remaining) or 0))
  p.focusTimerTotal = math.max(0, math.floor(tonumber(st.total) or 0))
  p.focusCompleted = math.max(0, math.floor(tonumber(_focus.completed) or 0))
  p.focusCodedSec = math.max(0, math.floor(tonumber(_focus.coded_sec) or 0))
  if minimal_prefs.save then
    pcall(minimal_prefs.save)
  end
end

local function _focus_restore_state()
  local p = (minimal_prefs and minimal_prefs.prefs) or nil
  if not p then
    return
  end
  local phase = p.focusTimerPhase
  if type(phase) ~= "string" or phase == "" or phase == "idle" or phase == "done" then
    return
  end
  if phase ~= "work" and phase ~= "break" then
    return
  end
  local st = _focus.pomo
  st.phase = phase
  st.total =
    math.max(1, math.floor(tonumber(p.focusTimerTotal) or (_focus_work_sec_fwd and _focus_work_sec_fwd() or 1500)))
  st.remaining = math.max(0, math.floor(tonumber(p.focusTimerRemaining) or 0))
  st.running = false
  st.ends_at = 0
  _focus.completed = math.max(0, math.floor(tonumber(p.focusCompleted) or 0))
  _focus.coded_sec = math.max(0, math.floor(tonumber(p.focusCodedSec) or 0))
  if p.focusTimerRunning == true then
    st.running = true
    st.ends_at = os.time() + st.remaining
    if _focus_ensure_tick_fwd then
      _focus_ensure_tick_fwd()
    end
  end
end

local function _focus_prefs()
  return minimal_prefs.prefs or minimal_prefs.defaults or {}
end

local function _focus_work_sec()
  local mins = tonumber(_focus_prefs().focusPomodoroMinutes) or 25
  mins = math.max(1, math.min(120, mins))
  return math.floor(mins * 60)
end
_focus_work_sec_fwd = _focus_work_sec

local function _focus_break_sec()
  return 300
end

local function _focus_long_break_sec()
  return 900
end

local function _focus_long_every()
  return 0
end

-- True when the break after this work round must be a long break.
local function _focus_is_long_break()
  local every = _focus_long_every()
  return every > 0 and (_focus.completed % every == 0) and _focus.completed > 0
end

local function _focus_fmt(sec)
  sec = math.max(0, math.floor(tonumber(sec) or 0))
  return string.format("%d:%02d", math.floor(sec / 60), sec % 60)
end

local function _focus_elapsed_str(sec)
  sec = math.max(0, math.floor(tonumber(sec) or 0))
  if sec < 3600 then
    return math.floor(sec / 60) .. "m"
  end
  return string.format("%dh %02dm", math.floor(sec / 3600), math.floor((sec % 3600) / 60))
end

local function _focus_is_editor_win(w)
  if not w or not vim.api.nvim_win_is_valid(w) then
    return false
  end
  local cfg = vim.api.nvim_win_get_config(w)
  if cfg.relative ~= "" then
    return false
  end
  if vim.wo[w].diff then
    return false
  end
  local b = vim.api.nvim_win_get_buf(w)
  if not b or not vim.api.nvim_buf_is_valid(b) then
    return false
  end
  local bt = vim.bo[b].buftype
  local ft = vim.bo[b].filetype
  if bt ~= "" or ft == "NvimTree" or ft == "minimal_home" or ft == "color-picker" then
    return false
  end
  if vim.b[b].is_picker or vim.b[b].is_homescreen then
    return false
  end
  return true
end

local function _focus_apply_quiet(w)
  if not _focus_is_editor_win(w) then
    return
  end
  if not _focus._saved_wins[w] then
    _focus._saved_wins[w] = {
      list = vim.wo[w].list,
      foldcolumn = vim.wo[w].foldcolumn,
      cursorline = vim.wo[w].cursorline,
      signcolumn = vim.wo[w].signcolumn,
    }
  end
  local b = vim.api.nvim_win_get_buf(w)
  if b and vim.api.nvim_buf_is_valid(b) and _focus._saved_bufs[b] == nil then
    _focus._saved_bufs[b] = { ibl = vim.b[b].ibl_disable }
  end
  pcall(function()
    vim.wo[w].list = false
    vim.wo[w].foldcolumn = "0"
    vim.wo[w].cursorline = false
    vim.wo[w].signcolumn = "no"
  end)
  if b and vim.api.nvim_buf_is_valid(b) then
    pcall(function()
      vim.b[b].ibl_disable = true
    end)
  end
end

local function _focus_apply_quiet_all()
  for _, w in ipairs(vim.api.nvim_list_wins()) do
    _focus_apply_quiet(w)
  end
end

local function _focus_restore_quiet()
  for w, saved in pairs(_focus._saved_wins) do
    if vim.api.nvim_win_is_valid(w) then
      pcall(function()
        vim.wo[w].list = saved.list
        vim.wo[w].foldcolumn = saved.foldcolumn
        vim.wo[w].cursorline = saved.cursorline
        vim.wo[w].signcolumn = saved.signcolumn
      end)
    end
  end
  for b, saved in pairs(_focus._saved_bufs) do
    if vim.api.nvim_buf_is_valid(b) then
      pcall(function()
        vim.b[b].ibl_disable = saved.ibl
      end)
    end
  end
  _focus._saved_wins = {}
  _focus._saved_bufs = {}
end

local function _focus_tick()
  local st = _focus.pomo
  if not (_focus.active and st.running) then
    if _focus._timer_on and _focus._timer then
      pcall(function()
        _focus._timer:stop()
      end)
      _focus._timer_on = false
    end
    return
  end
  local now = os.time()
  if st.phase == "work" then
    _focus.coded_sec = (_focus.coded_sec or 0) + 1
    local ok_f, feat = pcall(require, "minimal_features")
    if ok_f and feat and feat.add_daily_seconds then
      pcall(feat.add_daily_seconds, 1)
    end
    if (_focus.coded_sec % 30) == 0 then
      _focus_save_state()
    end
  end
  if st.ends_at > 0 and now >= st.ends_at then
    if st.phase == "work" then
      _focus.completed = _focus.completed + 1
      st.phase = "break"
      local long = _focus_is_long_break()
      st.total = long and _focus_long_break_sec() or _focus_break_sec()
      st.remaining = st.total
      st.ends_at = now + st.total
      st.running = true
      _focus_save_state()
      local kind = long and "long break" or "break"
      vim.notify(
        string.format(
          "Session %d done. Take a %s: %s. Coded: %s",
          _focus.completed,
          kind,
          _focus_fmt(st.total),
          _focus_elapsed_str(_focus.coded_sec)
        ),
        vim.log.levels.INFO
      )
    elseif st.phase == "break" then
      st.phase = "done"
      st.running = false
      st.total = _focus_work_sec()
      st.remaining = st.total
      st.ends_at = 0
      _focus_save_state()
      vim.notify(
        string.format(
          "Break over. Press Alt+Shift+T to start session %d (%s).",
          _focus.completed + 1,
          _focus_fmt(st.total)
        ),
        vim.log.levels.INFO
      )
    end
  else
    st.remaining = math.max(0, st.ends_at - now)
  end
  pcall(vim.cmd, "redrawstatus")
end

local function _focus_ensure_tick()
  if _focus._timer_on then
    return
  end
  if not _focus._timer then
    local uv = vim.uv or vim.loop
    if uv then
      _focus._timer = uv.new_timer()
    end
  end
  if _focus._timer then
    _focus._timer:start(0, 1000, vim.schedule_wrap(_focus_tick))
    _focus._timer_on = true
  end
end

_focus_ensure_tick_fwd = _focus_ensure_tick

-- Hide sidebar for Focus Mode; restore it on exit. No clutter in Focus.
local function _focus_hide_sidebar()
  local ok_t, api = pcall(require, "nvim-tree.api")
  if not ok_t or not api.tree then
    return
  end
  local vis = false
  pcall(function()
    vis = api.tree.is_visible()
  end)
  if _focus._saved_tree_open == nil then
    _focus._saved_tree_open = vis
  end
  if vis then
    pcall(api.tree.close)
    -- If focus was in the tree, move to the editor window.
    local ed = find_editor_win()
    if ed and vim.api.nvim_win_is_valid(ed) then
      pcall(vim.api.nvim_set_current_win, ed)
    end
  end
end

local function _focus_restore_sidebar()
  local was = _focus._saved_tree_open
  _focus._saved_tree_open = nil
  if was ~= true then
    return
  end
  local ok_t, api = pcall(require, "nvim-tree.api")
  if not ok_t or not api.tree then
    return
  end
  local vis = false
  pcall(function()
    vis = api.tree.is_visible()
  end)
  if not vis then
    pcall(api.tree.open, { focus = false })
  end
end

-- Idempotent: apply_minimal_prefs calls this on every Settings save.
-- Re-applying while already on only re-asserts bars + quiet view; it
-- never resets the session clock, task, or timer.
M.apply_focus_mode = function(enabled)
  local p = _focus_prefs()
  if enabled == true then
    local fresh = not _focus.active
    _focus.active = true
    if fresh then
      _focus.started_at = os.time()
      _focus_restore_state()
      if (_focus.task == nil or _focus.task == "") and type(p.focusTask) == "string" then
        _focus.task = p.focusTask
      end
      if _focus.pomo.phase == "idle" or _focus.pomo.phase == "done" then
        _focus.pomo.total = _focus_work_sec()
        _focus.pomo.remaining = _focus.pomo.total
      end
      pcall(vim.api.nvim_del_augroup_by_name, "MinimalFocusQuiet")
      local grp = vim.api.nvim_create_augroup("MinimalFocusQuiet", { clear = true })
      vim.api.nvim_create_autocmd({ "BufWinEnter", "WinEnter", "BufEnter" }, {
        group = grp,
        callback = function()
          if not _focus.active then
            return
          end
          local w = vim.api.nvim_get_current_win()
          if _focus_is_editor_win(w) then
            _focus_apply_quiet(w)
          end
        end,
      })
    end
    vim.opt_global.showtabline = 0
    do
      local tw2 = nil
      pcall(function()
        tw2 = _G.get_term_win and _G.get_term_win()
      end)
      vim.opt_global.laststatus = (tw2 and vim.api.nvim_win_is_valid(tw2)) and 0 or 2
    end
    _focus_hide_sidebar()
    _focus_apply_quiet_all()
    _focus_ensure_tick()
    pcall(vim.cmd, "redrawstatus")
  else
    local was = _focus.active
    local elapsed = 0
    if _focus.started_at then
      elapsed = math.max(0, os.time() - _focus.started_at)
    end
    _focus.active = false
    if _focus.pomo.running then
      _focus.pomo.remaining = math.max(0, _focus.pomo.ends_at - os.time())
      _focus.pomo.running = false
    end
    _focus_restore_quiet()
    _focus_restore_sidebar()
    _focus_save_state()
    pcall(vim.api.nvim_del_augroup_by_name, "MinimalFocusQuiet")
    if _G.sync_top_tabline then
      pcall(_G.sync_top_tabline)
    else
      vim.opt_global.showtabline = (p.showTopTabBar == false) and 0 or 2
    end
    vim.opt_global.laststatus = (p.showStatusBar == false) and 0 or 2
    pcall(vim.cmd, "redrawstatus")
    if was then
      local task = _focus.task or ""
      if #task > 48 then
        task = task:sub(1, 48)
      end
      local msg =
        string.format("Focus off. %d sessions. %s coded.", _focus.completed, _focus_elapsed_str(_focus.coded_sec or 0))
      if task ~= "" then
        msg = msg .. " " .. task
      end
      vim.notify(msg, vim.log.levels.INFO)
    end
    _focus.started_at = nil
  end
end

-- Set the one focus task. With text: set it now (used by probes / API).
-- Without text: open a small input box (Alt+T, :FocusTask).
M.set_focus_task = function(text)
  if type(text) == "string" then
    _focus.task = text
    local p = minimal_prefs.prefs
    if p then
      p.focusTask = text
      _focus_save_state()
    end
    pcall(vim.cmd, "redrawstatus")
    return
  end
  vim.ui.input({ prompt = "Focus task: ", default = _focus.task or "" }, function(input)
    if input == nil then
      return
    end
    input = vim.trim(input)
    M.set_focus_task(input)
    vim.notify(input ~= "" and ("Task: " .. input) or "Task cleared", vim.log.levels.INFO)
  end)
end

-- Mark the task done: clear it from the bar, note it, keep Focus Mode on.
M.complete_focus_task = function()
  local task = (_focus.task or ""):gsub("^%s+", ""):gsub("%s+$", "")
  _focus.last_done = task
  _focus.task = ""
  local p = minimal_prefs.prefs
  if p then
    p.focusTask = ""
    _focus_save_state()
  end
  pcall(vim.cmd, "redrawstatus")
  vim.notify(task ~= "" and ("Done: " .. task) or "Task cleared", vim.log.levels.INFO)
end

-- Delete the task with no done note.
M.clear_focus_task = function()
  _focus.last_done = ""
  _focus.task = ""
  local p = minimal_prefs.prefs
  if p then
    p.focusTask = ""
    _focus_save_state()
  end
  pcall(vim.cmd, "redrawstatus")
  vim.notify("Task deleted", vim.log.levels.INFO)
end

-- Start / pause the Pomodoro. Idle or done starts a work round with the
-- Settings length. Work end auto-starts the break (Settings length).
M.toggle_focus_timer = function()
  if not _focus.active then
    vim.notify("Turn Focus Mode on first", vim.log.levels.WARN)
    return
  end
  local st = _focus.pomo
  local now = os.time()
  if st.phase == "idle" or st.phase == "done" then
    st.phase = "work"
    st.total = _focus_work_sec()
    st.remaining = st.total
    st.ends_at = now + st.total
    st.running = true
    _focus_ensure_tick()
  elseif st.running then
    st.remaining = math.max(0, st.ends_at - now)
    st.running = false
  else
    if st.remaining <= 0 then
      st.remaining = st.total > 0 and st.total or _focus_work_sec()
    end
    st.ends_at = now + st.remaining
    st.running = true
    _focus_ensure_tick()
  end
  _focus_save_state()
  pcall(vim.cmd, "redrawstatus")
end

M.reset_focus_timer = function()
  local st = _focus.pomo
  st.phase = "idle"
  st.running = false
  st.ends_at = 0
  st.total = _focus_work_sec()
  st.remaining = st.total
  _focus_save_state()
  pcall(vim.cmd, "redrawstatus")
  vim.notify("Timer reset: " .. _focus_fmt(st.total), vim.log.levels.INFO)
end

-- Plain text for the status bar. Empty unless Focus Mode is on.
-- The timer part carries a highlight name so the statusline can colour it:
--   %#FocusTimerGood# / Mid / Low / Break#  (chosen by time left, see below)
--   then %#StatusLineFocus# to restore the normal focus colour.
-- Session N = current work round. Coded = total work time this Focus run.
M.focus_status_segment = function()
  if not _focus.active then
    return ""
  end
  local st = _focus.pomo
  local task = (_focus.task or ""):gsub("^%s+", ""):gsub("%s+$", "")
  if #task > 40 then
    task = task:sub(1, 40)
  end
  local icon = "\u{e003} "
  local pomo
  local bar_seg = ""
  if st.phase == "work" then
    local rem = st.running and math.max(0, st.ends_at - os.time()) or st.remaining
    local total = st.total and st.total > 0 and st.total or _focus_work_sec()
    local ratio = total > 0 and (rem / total) or 1
    local hl = "FocusTimerGood"
    if ratio <= 0.15 then
      hl = "FocusTimerLow"
    elseif ratio <= 0.5 then
      hl = "FocusTimerMid"
    end
    if not st.running then
      hl = "FocusTimerMid"
    end
    -- Tapered 4-cell gradient progress bar for remaining work ratio
    local done_ratio = math.max(0, math.min(1, 1 - ratio))
    local filled = math.min(4, math.max((done_ratio > 0) and 1 or 0, math.floor(done_ratio * 4 + 0.5)))
    local bar_chunks = {}
    for bi = 1, 4 do
      if bi <= filled then
        local g_ch = (bi == filled and filled < 4) and "╸" or "━"
        table.insert(bar_chunks, "%#FocusBarGrad" .. bi .. "#" .. g_ch)
      else
        table.insert(bar_chunks, "%#StatusLineMuted#─")
      end
    end
    bar_seg = " " .. table.concat(bar_chunks) .. "%#StatusLineFocus#"
    pomo = "%#"
      .. hl
      .. "#"
      .. icon
      .. _focus_fmt(rem)
      .. (st.running and "" or " PAUSED")
      .. "%#StatusLineFocus#"
      .. bar_seg
  elseif st.phase == "break" then
    local rem = st.running and math.max(0, st.ends_at - os.time()) or st.remaining
    pomo = "%#FocusTimerBreak#" .. icon .. _focus_fmt(rem) .. (st.running and "" or " PAUSED") .. "%#StatusLineFocus#"
  else
    pomo = "%#FocusTimerGood#" .. icon .. _focus_fmt(_focus_work_sec()) .. "%#StatusLineFocus#"
  end
  -- Click tomato+time: left toggles start/pause, right resets.
  pomo = "%@v:lua._G.focus_timer_click@" .. pomo .. "%X"
  return "FOCUS" .. (task ~= "" and (" · " .. task) or "") .. " · " .. pomo
end
_G.focus_timer_click = function(_minwid, _clicks, button, _mods)
  local ok, c = pcall(require, "minimal_chrome")
  if not ok or not c then
    return
  end
  if button == "r" then
    c.reset_focus_timer()
  else
    c.toggle_focus_timer()
  end
end
_G.minimal_focus_status_segment = M.focus_status_segment

M.toggle_focus_mode = function()
  local p = minimal_prefs.prefs or {}
  p.focusMode = not (p.focusMode == true)
  if minimal_prefs.save then
    minimal_prefs.save()
  end
  if get_core().apply_minimal_prefs then
    pcall(get_core().apply_minimal_prefs)
  end
  M.apply_focus_mode(p.focusMode == true)
  if p.focusMode then
    vim.notify("Focus on", vim.log.levels.INFO)
  end
end
vim.api.nvim_create_user_command("FocusMode", function()
  M.toggle_focus_mode()
end, {})
vim.api.nvim_create_user_command("FocusTask", function()
  M.set_focus_task()
end, {})
vim.api.nvim_create_user_command("FocusTimer", function()
  M.toggle_focus_timer()
end, {})
vim.api.nvim_create_user_command("FocusTimerReset", function()
  M.reset_focus_timer()
end, {})
vim.api.nvim_create_user_command("FocusTaskDone", function()
  M.complete_focus_task()
end, {})
vim.api.nvim_create_user_command("FocusTaskClear", function()
  M.clear_focus_task()
end, {})
safe_autocmd({ "QuitPre", "VimLeavePre" }, {
  group = vim.api.nvim_create_augroup("MinimalTimerPersist", { clear = true }),
  callback = function()
    _focus_save_state()
    _sw_save_state()
  end,
})
M.save_focus_state = function()
  _focus_save_state()
end
M.restore_focus_state = function()
  _focus_restore_state()
end

-- Zen Dim: dim inactive editor windows.
M.apply_zen_dim = function(enabled)
  enabled = (enabled == true)
  local is_light = (vim.o.background == "light")
  if enabled then
    local norm = vim.api.nvim_get_hl(0, { name = "Normal", link = false })
    local bg = norm.bg
    local fg = norm.fg
    local function mixhex(h, t, toward)
      if not h then
        return nil
      end
      local r = math.floor(h / 65536) % 256
      local g = math.floor(h / 256) % 256
      local b = h % 256
      local tr, tg, tb = toward, toward, toward
      return (math.floor(r * (1 - t) + tr * t) * 65536)
        + (math.floor(g * (1 - t) + tg * t) * 256)
        + math.floor(b * (1 - t) + tb * t)
    end
    local toward = is_light and 255 or 0
    local dimbg = bg and mixhex(bg, 0.18, toward) or nil
    local dimfg = fg and mixhex(fg, 0.25, toward) or nil
    local ok = pcall(vim.api.nvim_set_hl, 0, "NormalNC", { bg = dimbg, fg = dimfg })
    if not ok then
      pcall(vim.api.nvim_set_hl, 0, "NormalNC", { link = "Normal" })
    end
  else
    pcall(vim.api.nvim_set_hl, 0, "NormalNC", { link = "Normal" })
  end
end

-- B. In-Editor Live Markdown Preview (Ctrl+K Ctrl+V / Alt+P) - lazy-loaded via minimal_markdown

function M.init()
  -- Session restoration triggers if startup happened without argc()
  local session = require("minimal_session")
  if not session.is_restored() and vim.v.vim_did_enter == 1 then
    vim.g.startup_done = true
    if #startup_argv() == 0 then
      session.restore()
    else
      session.mark_restored()
    end
  end
  if M.apply_rainbow_hls then
    pcall(M.apply_rainbow_hls)
  end
end

-- Compatibility exports: callers across the modular split expect these on
-- minimal_chrome (main bundle had them as globals). Delegate to real owners.
M.style_minimal_float_win = function(win, opts)
  if _G.style_minimal_float_win then
    return _G.style_minimal_float_win(win, opts)
  end
  if win and vim.api.nvim_win_is_valid(win) then
    pcall(function()
      local wb = ((_G.minimal_float_winblend and _G.minimal_float_winblend()) or 6)
      vim.wo[win].winblend = (opts and opts.winblend ~= nil) and opts.winblend or wb
    end)
  end
end
M.update_window_winbar = function(win)
  if _G.update_window_winbar then
    _G.update_window_winbar(win)
  end
end
M.refresh_floating_window_border = function(win)
  M.style_minimal_float_win(win)
end
M.find_editor_win = function()
  return require("minimal_core_utils").find_editor_win()
end
M.toggle_tree = function()
  local k = require("minimal_keys")
  if k.toggle_tree then
    k.toggle_tree()
  end
end
M.open_font_picker = function()
  local pp = require("minimal_panels")
  if pp.open_font_family_picker then
    pp.open_font_family_picker()
  end
end
M.enforce_buffer_mode = function()
  if _G.enforce_buffer_mode then
    pcall(_G.enforce_buffer_mode)
  end
end
M.minimal_confirm = function(opts, cb)
  local pp = require("minimal_pickers")
  if pp.minimal_confirm then
    return pp.minimal_confirm(opts, cb)
  end
end
M.save_file_as = function(bufnr)
  local cu = require("minimal_core_utils")
  if cu.save_file_as then
    return cu.save_file_as(bufnr)
  end
end

M.sync_window_editor_options = function(w, opts)
  if _G.sync_window_editor_options then
    return _G.sync_window_editor_options(w, opts)
  end
  local ok_f, folding = pcall(require, "minimal_folding")
  if ok_f and folding and folding.sync_window_editor_options then
    return folding.sync_window_editor_options(w, opts)
  end
end

local _last_sb_focus_state = nil
M.update_sidebar_focus_visuals = function(focused, force)
  focused = (focused == true)
  if not force and _last_sb_focus_state == focused then
    return
  end
  _last_sb_focus_state = focused
  local sel_bg = focused and _G._sidebar_sel_bg_focused or _G._sidebar_sel_bg_unfocused
  local norm_fg = _G._sidebar_norm_fg
  local accent_fg = _G._sidebar_accent_fg
  local sep_fg = _G._sidebar_sep_fg
  local hdr_fg = _G._sidebar_header_fg
  if sel_bg then
    pcall(vim.api.nvim_set_hl, 0, "NvimTreeCursorLine", { bg = sel_bg })
    pcall(vim.api.nvim_set_hl, 0, "NvimTreeCursorLineNr", { bg = sel_bg })
    pcall(vim.api.nvim_set_hl, 0, "NvimTreeCursor", { bg = sel_bg, fg = sel_bg, blend = 100, nocombine = true })
    pcall(vim.api.nvim_set_hl, 0, "SidebarCursorHidden", { blend = 100, nocombine = true, fg = sel_bg, bg = sel_bg })
    pcall(vim.api.nvim_set_hl, 0, "CursorHidden", { blend = 100, nocombine = true, fg = sel_bg, bg = sel_bg })
    if norm_fg then
      pcall(
        vim.api.nvim_set_hl,
        0,
        "NvimTreeSelectedFile",
        { bg = sel_bg, fg = focused and (accent_fg or norm_fg) or norm_fg, bold = focused }
      )
      pcall(
        vim.api.nvim_set_hl,
        0,
        "NvimTreeSelectedFileHL",
        { bg = sel_bg, fg = focused and (accent_fg or norm_fg) or norm_fg, bold = focused }
      )
    end
  end
  if focused and accent_fg then
    pcall(vim.api.nvim_set_hl, 0, "NvimTreeWinSeparator", { fg = sep_fg or accent_fg, bg = "NONE", bold = false })
    pcall(vim.api.nvim_set_hl, 0, "sidebar_header", { fg = accent_fg, bold = false })
  elseif sep_fg then
    pcall(vim.api.nvim_set_hl, 0, "NvimTreeWinSeparator", { fg = sep_fg, bg = "NONE", bold = false })
    if hdr_fg then
      pcall(vim.api.nvim_set_hl, 0, "sidebar_header", { fg = hdr_fg, bold = false })
    end
  end
  pcall(vim.cmd, "redrawtabline")
end
_G.update_sidebar_focus_visuals = M.update_sidebar_focus_visuals

-- Main parity global
_G.apply_rainbow_hls = M.apply_rainbow_hls

return M
