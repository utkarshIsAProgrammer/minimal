-- =============================================================================
-- MINIMAL CODE EDITOR - WELCOME HOMESCREEN
-- =============================================================================
local M = {}
if _G._minimal_homescreen_loaded then return M end
_G._minimal_homescreen_loaded = true

local find_editor_win = _G.find_editor_win

_G.Homescreen = {}
local Homescreen = _G.Homescreen
Homescreen.buf = nil
Homescreen.active_idx = 1
Homescreen.recent_files = {}
Homescreen.row_action_map = {}
Homescreen.row_recent_map = {}

-- =============================================================================
-- REAL-TIME GITHUB GREEN STREAK GRAPH (+ Local Git/Save Fallback)
-- =============================================================================
local streak_state_file = vim.fn.stdpath("state") .. "/activity_streak.json"
local streak_data = nil
local streak_scanning = false
local gh_fetching = false
local cached_gh_user = nil

local function ensure_streak_highlights()
  local check_hl = vim.api.nvim_get_hl(0, { name = "MinimalHomeStreak4", link = false })
  if check_hl and check_hl.fg then return end
  local is_light = (vim.o.background == "light")
  vim.api.nvim_set_hl(0, "MinimalHomeStreakMeta", { fg = is_light and "#1f6a45" or "#39d353", bold = true })
  if is_light then
    vim.api.nvim_set_hl(0, "MinimalHomeStreak0", { fg = "#dfe3e8" })
    vim.api.nvim_set_hl(0, "MinimalHomeStreak1", { fg = "#9be9a8" })
    vim.api.nvim_set_hl(0, "MinimalHomeStreak2", { fg = "#40c463" })
    vim.api.nvim_set_hl(0, "MinimalHomeStreak3", { fg = "#30a14e" })
    vim.api.nvim_set_hl(0, "MinimalHomeStreak4", { fg = "#216e39" })
  else
    vim.api.nvim_set_hl(0, "MinimalHomeStreak0", { fg = "#2a303c" })
    vim.api.nvim_set_hl(0, "MinimalHomeStreak1", { fg = "#0e4429" })
    vim.api.nvim_set_hl(0, "MinimalHomeStreak2", { fg = "#006d32" })
    vim.api.nvim_set_hl(0, "MinimalHomeStreak3", { fg = "#26a641" })
    vim.api.nvim_set_hl(0, "MinimalHomeStreak4", { fg = "#39d353" })
  end
end

local function load_streak_data()
  if streak_data then return streak_data end
  streak_data = {
    saves = {},
    git = {},
    last_git_scan = 0,
    gh_user = "",
    gh_total = 0,
    gh_levels = {},
    gh_counts = {},
    last_gh_fetch = 0,
  }
  if vim.fn.filereadable(streak_state_file) == 1 then
    local ok_r, raw = pcall(vim.fn.readfile, streak_state_file)
    if ok_r and raw and #raw > 0 then
      local ok_d, decoded = pcall(vim.fn.json_decode, table.concat(raw, "\n"))
      if ok_d and type(decoded) == "table" then
        streak_data.saves = type(decoded.saves) == "table" and decoded.saves or {}
        streak_data.git = type(decoded.git) == "table" and decoded.git or {}
        streak_data.last_git_scan = tonumber(decoded.last_git_scan) or 0
        streak_data.gh_user = type(decoded.gh_user) == "string" and decoded.gh_user or ""
        streak_data.gh_total = tonumber(decoded.gh_total) or 0
        streak_data.gh_levels = type(decoded.gh_levels) == "table" and decoded.gh_levels or {}
        streak_data.gh_counts = type(decoded.gh_counts) == "table" and decoded.gh_counts or {}
        streak_data.last_gh_fetch = tonumber(decoded.last_gh_fetch) or 0
      end
    end
  end
  return streak_data
end

local function save_streak_data()
  if not streak_data then return end
  pcall(vim.fn.mkdir, vim.fn.fnamemodify(streak_state_file, ":p:h"), "p")
  local ok_e, encoded = pcall(vim.fn.json_encode, streak_data)
  if ok_e and type(encoded) == "string" then
    pcall(vim.fn.writefile, { encoded }, streak_state_file)
  end
end

local function find_git_root_for(path)
  if not path or path == "" then return nil end
  local dir = (vim.fn.isdirectory(path) == 1) and path or vim.fn.fnamemodify(path, ":h")
  local hops = 0
  while dir and dir ~= "" and hops < 10 do
    if vim.fn.isdirectory(dir .. "/.git") == 1 or vim.fn.filereadable(dir .. "/.git") == 1 then
      return dir
    end
    local parent = vim.fn.fnamemodify(dir, ":h")
    if parent == dir then break end
    dir = parent
    hops = hops + 1
  end
  return nil
end

local function collect_candidate_repos()
  local repos = {}
  local seen = {}
  local function add_dir(p)
    if #repos >= 8 then return end
    local root = find_git_root_for(p)
    if root and not seen[root] then
      seen[root] = true
      table.insert(repos, root)
    end
  end
  local cwd = (_G.safe_getcwd and _G.safe_getcwd()) or vim.fn.getcwd()
  add_dir(cwd)
  local data_repo = vim.fn.expand("~/.local/share/minimal/repo")
  if vim.fn.isdirectory(data_repo) == 1 then add_dir(data_repo) end
  for idx, f in ipairs(vim.v.oldfiles or {}) do
    if idx > 25 or #repos >= 8 then break end
    if f and f ~= "" and not f:match("^/tmp") and vim.fn.filereadable(f) == 1 then
      add_dir(f)
    end
  end
  return repos
end

local function rerender_if_homescreen_open()
  if Homescreen.buf and vim.api.nvim_buf_is_valid(Homescreen.buf) then
    for _, w in ipairs(vim.api.nvim_list_wins()) do
      if vim.api.nvim_win_is_valid(w) and vim.api.nvim_win_get_buf(w) == Homescreen.buf then
        Homescreen.render()
        break
      end
    end
  end
end

local function parse_github_contributions_html(html)
  if type(html) ~= "string" or html == "" then return nil end
  local tot_raw = html:match("([%d,]+)%s+contributions?%s+in%s+the%s+last%s+year")
  local total = tot_raw and tonumber((tot_raw:gsub(",", ""))) or 0
  local levels, counts, id_to_date = {}, {}, {}
  local parsed_days = 0
  for tag in html:gmatch("<td[^>]+ContributionCalendar%-day[^>]*>") do
    local date = tag:match('data%-date="(%d%d%d%d%-%d%d%-%d%d)"')
    local lvl = tag:match('data%-level="(%d)"')
    local cid = tag:match('id="([^"]+)"')
    if date and lvl then
      levels[date] = tonumber(lvl) or 0
      parsed_days = parsed_days + 1
      if cid then id_to_date[cid] = date end
    end
  end
  if parsed_days == 0 then return nil end
  for cid, tip in html:gmatch('<tool%-tip[^>]+for="([^"]+)"[^>]*>([^<]+)</tool%-tip>') do
    local d = id_to_date[cid]
    if d then
      local c = tip:match("^(%d+)%s+contribution")
      counts[d] = tonumber(c) or 0
    end
  end
  return {
    total = total,
    levels = levels,
    counts = counts,
    parsed_days = parsed_days,
  }
end

local function resolve_github_username_async(cb)
  local p = _G.minimal_prefs or _G.minimal_default_prefs or {}
  local pref_user = type(p.githubUsername) == "string" and vim.trim(p.githubUsername) or ""
  if pref_user ~= "" then
    cached_gh_user = pref_user
    cb(pref_user)
    return
  end
  if cached_gh_user and cached_gh_user ~= "" then
    cb(cached_gh_user)
    return
  end
  local data = load_streak_data()
  if data.gh_user and data.gh_user ~= "" then
    cached_gh_user = data.gh_user
    cb(data.gh_user)
    return
  end
  if vim.fn.executable("git") ~= 1 then cb("") return end

  -- 1) Check global git github.user, then 2) inspect GitHub origin remotes
  vim.system({ "git", "config", "--global", "--get", "github.user" }, { text = true }, vim.schedule_wrap(function(gres)
    local gu = (gres and gres.code == 0 and gres.stdout) and vim.trim(gres.stdout) or ""
    if gu ~= "" then
      cached_gh_user = gu
      cb(gu)
      return
    end
    local repos = collect_candidate_repos()
    local function try_repo(idx)
      if idx > #repos then
        cb("")
        return
      end
      vim.system({ "git", "-C", repos[idx], "remote", "get-url", "origin" }, { text = true }, vim.schedule_wrap(function(rres)
        local url = (rres and rres.code == 0 and rres.stdout) and vim.trim(rres.stdout) or ""
        local owner = url:match("github%.com[:/]([%w%-_%.]+)/")
        if owner and owner ~= "" then
          cached_gh_user = owner
          cb(owner)
        else
          try_repo(idx + 1)
        end
      end))
    end
    try_repo(1)
  end))
end

local function refresh_github_streak_async(force)
  if gh_fetching then return end
  local data = load_streak_data()
  local now = os.time()
  if not force and (now - (data.last_gh_fetch or 0)) < 45 and next(data.gh_levels or {}) ~= nil then
    return
  end
  gh_fetching = true
  resolve_github_username_async(function(username)
    if not username or username == "" then
      gh_fetching = false
      return
    end
    local url = "https://github.com/users/" .. username .. "/contributions"
    local cmd
    if vim.fn.executable("curl") == 1 then
      cmd = { "curl", "-fsSL", "--max-time", "6", "-A", "MinimalEditor/1.0", url }
    elseif vim.fn.has("win32") == 1 then
      cmd = { "powershell", "-NoProfile", "-Command", "(Invoke-WebRequest -UseBasicParsing -TimeoutSec 6 '" .. url .. "').Content" }
    else
      gh_fetching = false
      return
    end
    vim.system(cmd, { text = true }, function(res)
      vim.schedule(function()
        gh_fetching = false
        if res and res.code == 0 and res.stdout then
          local parsed = parse_github_contributions_html(res.stdout)
          if parsed then
            local d = load_streak_data()
            d.gh_user = username
            d.gh_total = parsed.total
            d.gh_levels = parsed.levels
            d.gh_counts = parsed.counts
            d.last_gh_fetch = os.time()
            save_streak_data()
            rerender_if_homescreen_open()
          end
        end
      end)
    end)
  end)
end

local function refresh_git_streak_async(force)
  if streak_scanning or vim.fn.executable("git") ~= 1 then return end
  local data = load_streak_data()
  local now = os.time()
  if not force and (now - (data.last_git_scan or 0)) < 120 and next(data.git) ~= nil then
    return
  end
  local repos = collect_candidate_repos()
  if #repos == 0 then return end

  streak_scanning = true
  local function scan_repos(author_email)
    local git_counts = {}
    local seen_hashes = {}
    local pending = #repos
    for _, repo_dir in ipairs(repos) do
      local cmd = { "git", "-C", repo_dir, "log", "--since=370 days ago", "--format=%cs:%h" }
      if author_email and author_email ~= "" then
        table.insert(cmd, "--author=" .. author_email)
      end
      vim.system(cmd, { text = true }, function(res)
        if res and res.code == 0 and res.stdout then
          for line in res.stdout:gmatch("[^\r\n]+") do
            local d_str, h_str = line:match("^(%d%d%d%d%-%d%d%-%d%d):(.+)$")
            if d_str and h_str and not seen_hashes[h_str] then
              seen_hashes[h_str] = true
              git_counts[d_str] = (git_counts[d_str] or 0) + 1
            end
          end
        end
        pending = pending - 1
        if pending <= 0 then
          vim.schedule(function()
            streak_scanning = false
            local d = load_streak_data()
            d.git = git_counts
            d.last_git_scan = os.time()
            save_streak_data()
            rerender_if_homescreen_open()
          end)
        end
      end)
    end
  end

  vim.system({ "git", "config", "--get", "user.email" }, { text = true }, function(eres)
    local email = (eres and eres.code == 0 and eres.stdout) and vim.trim(eres.stdout) or ""
    scan_repos(email)
  end)
end

local function local_day_count(date_str)
  local data = load_streak_data()
  local g = tonumber((data.git or {})[date_str]) or 0
  local s = tonumber((data.saves or {})[date_str]) or 0
  if g > 0 then
    return g + math.floor(s / 5)
  end
  return s > 0 and 1 or 0
end

local function local_level(cnt)
  if cnt <= 0 then return 0 end
  if cnt <= 2 then return 1 end
  if cnt <= 6 then return 2 end
  if cnt <= 14 then return 3 end
  return 4
end

local function build_streak_stats_and_grid(win_w)
  local data = load_streak_data()
  local has_gh = (next(data.gh_levels or {}) ~= nil)
  local show_day_labels = (win_w >= 64)
  local label_w = show_day_labels and 4 or 0
  local visible_weeks = math.min(53, math.max(24, math.floor((win_w - label_w - 4) / 2)))

  local today_epoch = os.time()
  local today_tbl = os.date("*t", today_epoch)
  local today_wday = today_tbl.wday - 1 -- 0 = Sunday .. 6 = Saturday
  local today_str = os.date("%Y-%m-%d", today_epoch)

  local function get_day_level(ds)
    if has_gh then
      return tonumber(data.gh_levels[ds]) or 0
    end
    return local_level(local_day_count(ds))
  end

  local function get_day_count(ds)
    if has_gh then
      local c = tonumber((data.gh_counts or {})[ds])
      if c ~= nil then return c end
      local lv = get_day_level(ds)
      return lv > 0 and lv or 0
    end
    return local_day_count(ds)
  end

  -- Active current streak & longest streak across last 366 days
  local cur_streak = 0
  local start_offset = (get_day_level(today_str) > 0) and 0 or 1
  for d = start_offset, 366 do
    local ds = os.date("%Y-%m-%d", today_epoch - d * 86400)
    if get_day_level(ds) > 0 then
      cur_streak = cur_streak + 1
    else
      break
    end
  end

  local best_streak = cur_streak
  local run = 0
  for d = 365, 0, -1 do
    local ds = os.date("%Y-%m-%d", today_epoch - d * 86400)
    if get_day_level(ds) > 0 then
      run = run + 1
      if run > best_streak then best_streak = run end
    else
      run = 0
    end
  end

  local days_span = (visible_weeks - 1) * 7 + today_wday + 1
  local first_sunday_epoch = today_epoch - (days_span - 1) * 86400

  local grid = {}
  for r = 1, 7 do grid[r] = {} end
  local week_months = {}
  local local_total = 0

  for w = 0, visible_weeks - 1 do
    local ws_epoch = first_sunday_epoch + w * 7 * 86400
    week_months[w + 1] = os.date("%b", ws_epoch)
    for d = 0, 6 do
      local offset = w * 7 + d
      if offset < days_span then
        local ds = os.date("%Y-%m-%d", first_sunday_epoch + offset * 86400)
        grid[d + 1][w + 1] = get_day_level(ds)
        if not has_gh then
          local_total = local_total + get_day_count(ds)
        end
      else
        grid[d + 1][w + 1] = -1
      end
    end
  end

  local recent_bar = {}
  for i = visible_weeks - 1, 0, -1 do
    local ds = os.date("%Y-%m-%d", today_epoch - i * 86400)
    table.insert(recent_bar, get_day_level(ds))
  end

  return {
    has_gh = has_gh,
    gh_user = data.gh_user or "",
    streak = cur_streak,
    best = best_streak,
    total = has_gh and (data.gh_total or 0) or local_total,
    today = get_day_count(today_str),
    weeks = visible_weeks,
    show_day_labels = show_day_labels,
    week_months = week_months,
    grid = grid,
    recent_bar = recent_bar,
  }
end

vim.api.nvim_create_autocmd("BufWritePost", {
  pattern = "*",
  callback = function(args)
    local buf = args and args.buf
    if not buf or not vim.api.nvim_buf_is_valid(buf) or vim.bo[buf].buftype ~= "" then return end
    local d = load_streak_data()
    local today = os.date("%Y-%m-%d")
    d.saves[today] = (tonumber(d.saves[today]) or 0) + 1
    if args.event == "BufWritePost" then
      d.last_git_scan = 0 -- Let next homescreen view pick up fresh commits if user commits
    end
    save_streak_data()
  end,
})

local banner_lines = {
  "███╗   ███╗██╗███╗   ██╗██╗███╗   ███╗ █████╗ ██╗     ",
  "████╗ ████║██║████╗  ██║██║████╗ ████║██╔══██╗██║     ",
  "██╔████╔██║██║██╔██╗ ██║██║██╔████╔██║███████║██║     ",
  "██║╚██╔╝██║██║██║╚██╗██║██║██║╚██╔╝██║██╔══██║██║     ",
  "██║ ╚═╝ ██║██║██║ ╚████║██║██║ ╚═╝ ██║██║  ██║███████╗",
  "╚═╝     ╚═╝╚═╝╚═╝  ╚═══╝╚═╝╚═╝     ╚═╝╚═╝  ╚═╝╚══════╝",
}

local home_actions = {
  { key = "n", label = "New File", hint = "Ctrl+N", action = function() _G.homescreen_new_file() end },
  { key = "e", label = "Open File / Path", hint = "Ctrl+O", action = function() _G.open_file_finder("", { title = " Open File or Exact Path " }) end },
  { key = "p", label = "Command Palette", hint = "Ctrl+Shift+P", action = function() _G.open_file_finder() end },
  { key = "o", label = "Open Folder", hint = "Ctrl+K Ctrl+O", action = function() _G.open_folder_picker() end },
  { key = "s", label = "Search Project", hint = "Ctrl+Shift+F", action = function() _G.open_project_search() end },
  { key = "b", label = "Toggle Explorer", hint = "Ctrl+B", action = function() _G.toggle_tree() end },
  { key = "j", label = "Toggle Terminal", hint = "Ctrl+`", action = function() _G.toggle_terminal() end },
  { key = "t", label = "Themes & Display", hint = "Ctrl+K Ctrl+T", action = function() _G.open_theme_picker() end },
  { key = "k", label = "Keyboard Shortcuts", hint = "Ctrl+P", action = function() if _G.open_keybindings_panel then _G.open_keybindings_panel() end end },
  { key = ",", label = "Settings", hint = "Ctrl+,", action = function() _G.open_settings_menu() end },
  { key = "q", label = "Quit Editor", hint = "Ctrl+Q", action = function() _G.quit_minimal() end },
}

_G.homescreen_new_file = function(initial_char)
  local ed = find_editor_win()
  if ed and vim.api.nvim_win_is_valid(ed) then
    vim.api.nvim_set_current_win(ed)
  end
  local old_hbuf = Homescreen.buf
  vim.cmd("enew")
  if old_hbuf and vim.api.nvim_buf_is_valid(old_hbuf) then
    pcall(vim.api.nvim_buf_delete, old_hbuf, { force = true })
    Homescreen.buf = nil
  end
  if initial_char and initial_char ~= "" then
    vim.api.nvim_set_current_line(initial_char)
    vim.api.nvim_win_set_cursor(0, { 1, #initial_char })
  end
  vim.cmd("startinsert")
end

function Homescreen.get_recent_files()
  local recent = {}
  local seen = {}
  for _, f in ipairs(vim.v.oldfiles or {}) do
    if #recent >= 5 then break end
    if f and f ~= "" and vim.fn.filereadable(f) == 1 and not seen[f] then
      if not f:match("COMMIT_EDITMSG") and not f:match("^/tmp") and not f:match("%.git/") then
        seen[f] = true
        table.insert(recent, f)
      end
    end
  end
  return recent
end

function Homescreen.activate_selection()
  if Homescreen.active_idx <= #home_actions then
    local a = home_actions[Homescreen.active_idx]
    if a and a.action then a.action() end
  else
    local rf_idx = Homescreen.active_idx - #home_actions
    local rf = Homescreen.recent_files and Homescreen.recent_files[rf_idx]
    if rf and vim.fn.filereadable(rf) == 1 then
      local old_hbuf = Homescreen.buf
      vim.cmd("silent! edit " .. vim.fn.fnameescape(rf))
      if old_hbuf and vim.api.nvim_buf_is_valid(old_hbuf) then
        pcall(vim.api.nvim_buf_delete, old_hbuf, { force = true })
        Homescreen.buf = nil
      end
      vim.cmd("startinsert")
    end
  end
end

function Homescreen.on_click()
  local mouse = vim.fn.getmousepos()
  if mouse and mouse.winid and mouse.winid > 0 and mouse.winid ~= vim.api.nvim_get_current_win() then
    return false
  end
  if mouse and mouse.line then
    local act = Homescreen.row_action_map and Homescreen.row_action_map[mouse.line]
    if act and act.action then
      act.action()
      return true
    end
    local rf = Homescreen.row_recent_map and Homescreen.row_recent_map[mouse.line]
    if rf and vim.fn.filereadable(rf) == 1 then
      local old_hbuf = Homescreen.buf
      vim.cmd("silent! edit " .. vim.fn.fnameescape(rf))
      if old_hbuf and vim.api.nvim_buf_is_valid(old_hbuf) then
        pcall(vim.api.nvim_buf_delete, old_hbuf, { force = true })
        Homescreen.buf = nil
      end
      vim.cmd("startinsert")
      return true
    end
  end
  return true
end

local function lock_homescreen_view(win)
  if not win or not vim.api.nvim_win_is_valid(win) then return end
  vim.wo[win].scrolloff = 0
  vim.wo[win].sidescrolloff = 0
  vim.wo[win].foldenable = false
  vim.wo[win].foldcolumn = "0"
  if vim.wo[win].foldmethod ~= "manual" then
    vim.wo[win].foldmethod = "manual"
  end
  vim.wo[win].list = false
  pcall(vim.api.nvim_win_call, win, function()
    local view = vim.fn.winsaveview()
    if view.topline ~= 1 or view.leftcol ~= 0 or view.lnum ~= 1 or view.col ~= 0 then
      vim.fn.winrestview({ topline = 1, leftcol = 0, lnum = 1, col = 0 })
    end
  end)
end

function Homescreen.render()
  local ed = find_editor_win()
  if not ed or not vim.api.nvim_win_is_valid(ed) then return end
  if not Homescreen.buf or not vim.api.nvim_buf_is_valid(Homescreen.buf) then return end

  local win_w = vim.api.nvim_win_get_width(ed)
  local win_h = vim.api.nvim_win_get_height(ed)

  ensure_streak_highlights()
  local all_recent = Homescreen.get_recent_files()

  local content_lines = {}
  local hl_spans = {}
  local action_row_map = {}
  local recent_row_map = {}

  -- Banner (omit only on ultra-short windows so actions never overflow/scroll)
  local banner_width = 54
  local banner_pad = math.max(0, math.floor((win_w - banner_width) / 2))
  if win_h >= 19 then
    local b_pad_str = string.rep(" ", banner_pad)

    for _, bl in ipairs(banner_lines) do
      table.insert(content_lines, b_pad_str .. bl)
      table.insert(hl_spans, { #content_lines, banner_pad, -1, "MinimalHomeBanner" })
    end

    -- Tagline at the right bottom of the app logo
    local tagline = "crafted by indiedev"
    local tagline_pad = math.max(0, banner_pad + banner_width - #tagline)
    local tagline_str = string.rep(" ", tagline_pad) .. tagline
    table.insert(content_lines, tagline_str)
    table.insert(hl_spans, { #content_lines, tagline_pad, -1, "MinimalHomeTagline" })
    table.insert(content_lines, "")
  end

  -- Real-time GitHub Contribution Streak Bar
  local streak_info = build_streak_stats_and_grid(win_w)
  local show_full_grid = (win_h >= 34 and win_w >= 54)
  local show_compact_bar = (not show_full_grid and win_h >= 24 and win_w >= 54)
  if show_full_grid or show_compact_bar then
    local cell = "■ "
    local label_w = (show_full_grid and streak_info.show_day_labels) and 4 or 0
    local graph_cols = streak_info.weeks * 2 - 1
    local block_w = label_w + graph_cols
    local graph_pad = math.max(1, math.floor((win_w - block_w) / 2))
    local g_pad_str = string.rep(" ", graph_pad)
    local cells_pad_str = string.rep(" ", graph_pad + label_w)

    local source_tag = streak_info.has_gh and (" · @" .. streak_info.gh_user) or " · local"
    local left_meta = string.format(
      "%dd streak · Best %dd · %d contributions%s",
      streak_info.streak, streak_info.best, streak_info.total,
      (block_w >= 76) and source_tag or ""
    )
    local legend_prefix = "Less "
    local legend_cells = "■ ■ ■ ■ ■ "
    local legend_suffix = "More"
    local legend_vis = #legend_prefix + 10 + #legend_suffix
    local left_vis = vim.fn.strdisplaywidth(left_meta)
    if left_vis + legend_vis + 2 > block_w then
      left_meta = string.format("%dd streak · %d contribs%s", streak_info.streak, streak_info.total, (block_w >= 62 and streak_info.has_gh) and (" · @" .. streak_info.gh_user) or "")
      left_vis = vim.fn.strdisplaywidth(left_meta)
    end
    local gap_w = math.max(2, block_w - left_vis - legend_vis)
    local head_line = g_pad_str .. left_meta .. string.rep(" ", gap_w) .. legend_prefix .. legend_cells .. legend_suffix
    table.insert(content_lines, head_line)
    local hl_row = #content_lines
    table.insert(hl_spans, { hl_row, graph_pad, graph_pad + #left_meta, "MinimalHomeStreakMeta" })
    local lx = graph_pad + #left_meta + gap_w
    table.insert(hl_spans, { hl_row, lx, lx + #legend_prefix, "MinimalHomeHint" })
    local cell_byte = lx + #legend_prefix
    for lv = 0, 4 do
      table.insert(hl_spans, { hl_row, cell_byte, cell_byte + 3, "MinimalHomeStreak" .. lv })
      cell_byte = cell_byte + 4
    end
    table.insert(hl_spans, { hl_row, cell_byte, #head_line, "MinimalHomeHint" })

    if show_full_grid then
      -- Month header row aligned over week columns
      local mchars = {}
      for c = 1, graph_cols do mchars[c] = " " end
      local prev_m = nil
      local last_placed = -4
      for w = 1, streak_info.weeks do
        local m = streak_info.week_months[w]
        if m ~= prev_m then
          prev_m = m
          local col_pos = (w - 1) * 2 + 1
          if (w - last_placed) >= 3 and (col_pos + 2) <= graph_cols then
            mchars[col_pos] = m:sub(1, 1)
            mchars[col_pos + 1] = m:sub(2, 2)
            mchars[col_pos + 2] = m:sub(3, 3)
            last_placed = w
          end
        end
      end
      table.insert(content_lines, cells_pad_str .. table.concat(mchars))
      table.insert(hl_spans, { #content_lines, graph_pad + label_w, -1, "MinimalHomeHint" })

      local day_labels = { [2] = "Mon ", [4] = "Wed ", [6] = "Fri " }
      for r = 1, 7 do
        local dlab = streak_info.show_day_labels and (day_labels[r] or "    ") or ""
        local parts = { g_pad_str .. dlab }
        local row_levels = streak_info.grid[r]
        for w = 1, streak_info.weeks do
          local lv = row_levels[w]
          table.insert(parts, (lv >= 0) and cell or "  ")
        end
        local line_str = table.concat(parts)
        table.insert(content_lines, line_str)
        local row_idx = #content_lines
        if dlab ~= "" and dlab ~= "    " then
          table.insert(hl_spans, { row_idx, graph_pad, graph_pad + label_w, "MinimalHomeHint" })
        end
        local bpos = graph_pad + label_w
        for w = 1, streak_info.weeks do
          local lv = row_levels[w]
          if lv >= 0 then
            table.insert(hl_spans, { row_idx, bpos, bpos + 3, "MinimalHomeStreak" .. lv })
            bpos = bpos + 4
          else
            bpos = bpos + 2
          end
        end
      end
    else
      local parts = { cells_pad_str }
      for _, lv in ipairs(streak_info.recent_bar) do
        table.insert(parts, cell)
      end
      table.insert(content_lines, table.concat(parts))
      local row_idx = #content_lines
      local bpos = graph_pad + label_w
      for _, lv in ipairs(streak_info.recent_bar) do
        table.insert(hl_spans, { row_idx, bpos, bpos + 3, "MinimalHomeStreak" .. lv })
        bpos = bpos + 4
      end
    end
    table.insert(content_lines, "")
  end

  -- Fit recent files cleanly inside available height so homescreen never overflows
  local shown_recent = {}
  local remaining_for_recent = win_h - (#content_lines + #home_actions)
  if #all_recent > 0 and remaining_for_recent >= 3 then
    local max_recent = math.min(#all_recent, remaining_for_recent - 2)
    for i = 1, max_recent do
      table.insert(shown_recent, all_recent[i])
    end
  end
  Homescreen.recent_files = shown_recent

  local total_selectable = #home_actions + #shown_recent
  if Homescreen.active_idx > total_selectable then Homescreen.active_idx = total_selectable end
  if Homescreen.active_idx < 1 then Homescreen.active_idx = 1 end

  -- Actions block
  local box_width = 50
  local box_pad = math.max(1, math.floor((win_w - box_width) / 2))
  local box_pad_str = string.rep(" ", box_pad)

  for i, a in ipairs(home_actions) do
    local is_sel = (Homescreen.active_idx == i)
    local pointer = is_sel and " ❯ " or "   "
    local key_part = "[" .. a.key .. "] "
    local label_part = a.label
    local hint_part = a.hint ~= "" and (" (" .. a.hint .. ")") or ""
    local row_str = box_pad_str .. pointer .. key_part .. label_part .. hint_part

    table.insert(content_lines, row_str)
    local l_idx = #content_lines
    action_row_map[l_idx] = a

    local cur_col = box_pad
    if is_sel then
      table.insert(hl_spans, { l_idx, cur_col, cur_col + 3, "MinimalHomeArrow" })
    end
    cur_col = cur_col + 3
    table.insert(hl_spans, { l_idx, cur_col, cur_col + #key_part, "MinimalHomeKey" })
    cur_col = cur_col + #key_part
    table.insert(hl_spans, { l_idx, cur_col, cur_col + #label_part, "MinimalHomeDesc" })
    if hint_part ~= "" then
      table.insert(hl_spans, { l_idx, cur_col + #label_part, #row_str, "MinimalHomeHint" })
    end
  end

  -- Recent Files block
  if #shown_recent > 0 then
    table.insert(content_lines, "")
    local header_text = box_pad_str .. "  Recent Files:"
    table.insert(content_lines, header_text)
    table.insert(hl_spans, { #content_lines, box_pad + 2, #header_text, "MinimalHomeHeader" })

    local dev_ok, dev = pcall(require, "nvim-web-devicons")
    for idx, fpath in ipairs(shown_recent) do
      local item_idx = #home_actions + idx
      local is_sel = (Homescreen.active_idx == item_idx)
      local pointer = is_sel and " ❯ " or "   "
      local num_str = "[" .. idx .. "] "
      local fname = vim.fn.fnamemodify(fpath, ":t")
      local fdir = vim.fn.fnamemodify(fpath, ":~:.:h")
      if fdir == "." then fdir = "" else fdir = " (" .. fdir .. ")" end
      local ext = vim.fn.fnamemodify(fname, ":e")
      local icon = (dev_ok and dev.get_icon(fname, ext, { default = true })) or ""
      local display_name = icon .. "  " .. fname .. fdir
      if #display_name > 42 then
        display_name = display_name:sub(1, 39) .. "..."
      end
      local row_str = box_pad_str .. pointer .. num_str .. display_name

      table.insert(content_lines, row_str)
      local l_idx = #content_lines
      recent_row_map[l_idx] = fpath

      local cur_col = box_pad
      if is_sel then
        table.insert(hl_spans, { l_idx, cur_col, cur_col + 3, "MinimalHomeArrow" })
      end
      cur_col = cur_col + 3
      table.insert(hl_spans, { l_idx, cur_col, cur_col + #num_str, "MinimalHomeKey" })
      cur_col = cur_col + #num_str
      table.insert(hl_spans, { l_idx, cur_col, #row_str, "MinimalHomeRecent" })
    end
  end

  -- Vertical centering (never exceed win_h so the buffer never needs to scroll)
  local total_lines = #content_lines
  local top_padding = math.max(0, math.floor((win_h - total_lines) / 2))
  local final_lines = {}
  for _ = 1, top_padding do
    table.insert(final_lines, "")
  end
  for _, l in ipairs(content_lines) do
    table.insert(final_lines, l)
  end

  Homescreen.row_action_map = {}
  Homescreen.row_recent_map = {}
  for r, act in pairs(action_row_map) do
    Homescreen.row_action_map[r + top_padding] = act
  end
  for r, rf in pairs(recent_row_map) do
    Homescreen.row_recent_map[r + top_padding] = rf
  end

  vim.bo[Homescreen.buf].modifiable = true
  vim.api.nvim_buf_set_lines(Homescreen.buf, 0, -1, false, final_lines)
  vim.bo[Homescreen.buf].modifiable = false

  local ns_id = vim.api.nvim_create_namespace("minimal_homescreen_hl")
  vim.api.nvim_buf_clear_namespace(Homescreen.buf, ns_id, 0, -1)

  for _, sp in ipairs(hl_spans) do
    local line_idx = sp[1] + top_padding - 1
    pcall(vim.api.nvim_buf_add_highlight, Homescreen.buf, ns_id, sp[4], line_idx, sp[2], sp[3])
  end

  lock_homescreen_view(ed)
end

function Homescreen.setup_keymaps(buf)
  local function move_up()
    local total_items = #home_actions + #(Homescreen.recent_files or {})
    Homescreen.active_idx = Homescreen.active_idx - 1
    if Homescreen.active_idx < 1 then Homescreen.active_idx = total_items end
    Homescreen.render()
  end

  local function move_down()
    local total_items = #home_actions + #(Homescreen.recent_files or {})
    Homescreen.active_idx = Homescreen.active_idx + 1
    if Homescreen.active_idx > total_items then Homescreen.active_idx = 1 end
    Homescreen.render()
  end

  -- Disable all scrolling & drag-scrolling on Homescreen
  local no_scroll_keys = {
    "<ScrollWheelUp>", "<ScrollWheelDown>", "<ScrollWheelLeft>", "<ScrollWheelRight>",
    "<S-ScrollWheelUp>", "<S-ScrollWheelDown>", "<C-ScrollWheelUp>", "<C-ScrollWheelDown>",
    "<M-ScrollWheelUp>", "<M-ScrollWheelDown>",
    "<LeftDrag>", "<RightDrag>", "<MiddleDrag>", "<MiddleMouse>", "<RightMouse>",
    "<PageUp>", "<PageDown>", "<kPageUp>", "<kPageDown>",
    "<C-Up>", "<C-Down>", "<C-y>", "<C-e>", "<C-u>", "<C-d>", "<C-f>",
    "<S-Up>", "<S-Down>", "<S-Left>", "<S-Right>",
    "<C-Home>", "<C-End>", "<Home>", "<End>", "<Left>", "<Right>",
  }
  for _, k in ipairs(no_scroll_keys) do
    vim.keymap.set({ "n", "i", "s", "v", "x" }, k, "<nop>", { buffer = buf, nowait = true, silent = true })
  end

  vim.keymap.set({ "n", "i", "s", "v" }, "<Up>", move_up, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "<C-p>", move_up, { buffer = buf, nowait = true })

  vim.keymap.set({ "n", "i", "s", "v" }, "<Down>", move_down, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "<C-n>", move_down, { buffer = buf, nowait = true })

  vim.keymap.set({ "n", "i", "s", "v" }, "<CR>", function()
    Homescreen.activate_selection()
  end, { buffer = buf, nowait = true })

  vim.keymap.set({ "n", "i", "s", "v" }, "<LeftMouse>", function()
    if Homescreen.on_click() == false then
      return "<LeftMouse>"
    end
    return ""
  end, { buffer = buf, expr = true, nowait = true })

  vim.keymap.set({ "n", "i", "s", "v" }, "<2-LeftMouse>", function()
    if Homescreen.on_click() == false then
      return "<2-LeftMouse>"
    end
    return ""
  end, { buffer = buf, expr = true, nowait = true })

  -- Action hotkeys
  vim.keymap.set({ "n", "i", "s", "v" }, "n", function() _G.homescreen_new_file() end, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "e", function() _G.open_file_finder("", { title = " Open File or Exact Path " }) end, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "o", function() _G.open_folder_picker() end, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "p", function() _G.open_file_finder() end, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "s", function() _G.open_project_search() end, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "b", function() _G.toggle_tree() end, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "t", function() _G.open_theme_picker() end, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "f", function() _G.open_font_picker() end, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "k", function() if _G.open_keybindings_panel then _G.open_keybindings_panel() end end, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "j", function() _G.toggle_terminal() end, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, ",", function() _G.open_settings_menu() end, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "r", function()
    refresh_github_streak_async(true)
    refresh_git_streak_async(true)
    vim.notify("Refreshing GitHub streak...", vim.log.levels.INFO)
  end, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "q", function() _G.quit_minimal() end, { buffer = buf, nowait = true })

  for i = 1, 5 do
    vim.keymap.set({ "n", "i", "s", "v" }, tostring(i), function()
      local rf = Homescreen.recent_files and Homescreen.recent_files[i]
      if rf and vim.fn.filereadable(rf) == 1 then
        local old_hbuf = Homescreen.buf
        vim.cmd("silent! edit " .. vim.fn.fnameescape(rf))
        if old_hbuf and vim.api.nvim_buf_is_valid(old_hbuf) then
          pcall(vim.api.nvim_buf_delete, old_hbuf, { force = true })
          Homescreen.buf = nil
        end
        vim.cmd("startinsert")
      end
    end, { buffer = buf, nowait = true })
  end

  -- Fallback: any other printable key starts editing in a new file
  for c = 32, 126 do
    local ch = string.char(c)
    if not ch:match("[nopstfkjqr12345,]") then
      vim.keymap.set({ "n", "i", "s", "v" }, ch, function()
        _G.homescreen_new_file(ch)
      end, { buffer = buf, nowait = true })
    end
  end
end

_G.open_homescreen = function()
  if not Homescreen.buf or not vim.api.nvim_buf_is_valid(Homescreen.buf) then
    Homescreen.buf = vim.api.nvim_create_buf(false, true)
    vim.b[Homescreen.buf].is_homescreen = true
    vim.bo[Homescreen.buf].filetype = "minimal_home"
    vim.bo[Homescreen.buf].buftype = "nofile"
    vim.bo[Homescreen.buf].bufhidden = "wipe"
    vim.bo[Homescreen.buf].swapfile = false
    vim.bo[Homescreen.buf].undolevels = -1
    vim.bo[Homescreen.buf].buflisted = false
    pcall(vim.api.nvim_buf_set_name, Homescreen.buf, "minimal")
    Homescreen.setup_keymaps(Homescreen.buf)
  else
    vim.b[Homescreen.buf].is_homescreen = true
    vim.bo[Homescreen.buf].filetype = "minimal_home"
    vim.bo[Homescreen.buf].buftype = "nofile"
    vim.bo[Homescreen.buf].buflisted = false
  end

  local ed = find_editor_win()
  if not ed or not vim.api.nvim_win_is_valid(ed) then
    vim.cmd("aboveleft split")
    ed = vim.api.nvim_get_current_win()
  end

  vim.api.nvim_win_set_buf(ed, Homescreen.buf)
  if vim.api.nvim_get_current_win() ~= ed and vim.api.nvim_win_is_valid(ed) then
    vim.api.nvim_set_current_win(ed)
  end

  -- Clean up any empty unnamed scratch/orphan buffers left over
  for _, b in ipairs(vim.api.nvim_list_bufs()) do
    if vim.api.nvim_buf_is_valid(b) and b ~= Homescreen.buf then
      local bname = vim.api.nvim_buf_get_name(b)
      local bft = vim.bo[b].filetype
      local bbt = vim.bo[b].buftype
      if bname == "" and (bbt == "" or bbt == "nofile") and (bft == "" or bft == "minimal_home") then
        local line_count = vim.api.nvim_buf_line_count(b)
        if line_count <= 1 then
          local lines = vim.api.nvim_buf_get_lines(b, 0, 1, false)
          if not lines[1] or lines[1] == "" then
            vim.bo[b].buflisted = false
            pcall(vim.api.nvim_buf_delete, b, { force = true })
          end
        end
      end
    end
  end

  vim.wo[ed].number = false
  vim.wo[ed].relativenumber = false
  vim.wo[ed].cursorline = false
  vim.wo[ed].signcolumn = "no"
  vim.wo[ed].wrap = false
  vim.wo[ed].spell = false
  vim.wo[ed].list = false
  vim.wo[ed].foldenable = false
  vim.wo[ed].foldcolumn = "0"
  vim.wo[ed].foldmethod = "manual"
  vim.wo[ed].scrolloff = 0
  vim.wo[ed].sidescrolloff = 0

  vim.cmd("stopinsert")
  if _G.set_picker_cursor then _G.set_picker_cursor("HomescreenCursorHidden") end
  Homescreen.render()
  refresh_github_streak_async(false)
  refresh_git_streak_async(false)
end

vim.api.nvim_create_user_command("GitHubStreakRefresh", function()
  refresh_github_streak_async(true)
  refresh_git_streak_async(true)
end, { desc = "Refresh live GitHub contribution streak" })

vim.api.nvim_create_user_command("GitHubStreakUser", function(opts)
  local u = vim.trim((opts and opts.args) or "")
  if u == "" then
    vim.notify("GitHub Streak User: @" .. tostring(cached_gh_user or load_streak_data().gh_user or "(auto)"), vim.log.levels.INFO)
    return
  end
  cached_gh_user = u
  _G.minimal_prefs = _G.minimal_prefs or {}
  _G.minimal_prefs.githubUsername = u
  if _G.save_minimal_prefs then _G.save_minimal_prefs() end
  local d = load_streak_data()
  d.gh_user = u
  d.last_gh_fetch = 0
  save_streak_data()
  refresh_github_streak_async(true)
end, { nargs = "?", desc = "Set or view GitHub username for Homescreen streak graph" })

vim.api.nvim_create_user_command("Minimal", function() _G.open_homescreen() end, {})
vim.api.nvim_create_user_command("Home", function() _G.open_homescreen() end, {})
vim.keymap.set({ "n", "i", "v", "s" }, "<C-M-h>", function() _G.open_homescreen() end, { desc = "Go to Minimal Homescreen" })

local last_home_w, last_home_h = 0, 0
vim.api.nvim_create_autocmd({ "VimResized", "WinResized" }, {
  callback = function()
    if Homescreen.buf and vim.api.nvim_buf_is_valid(Homescreen.buf) then
      for _, w in ipairs(vim.api.nvim_list_wins()) do
        if vim.api.nvim_win_is_valid(w) and vim.api.nvim_win_get_buf(w) == Homescreen.buf then
          local cw = vim.api.nvim_win_get_width(w)
          local ch = vim.api.nvim_win_get_height(w)
          if cw ~= last_home_w or ch ~= last_home_h then
            last_home_w, last_home_h = cw, ch
            Homescreen.render()
          end
          break
        end
      end
    end
  end,
})

vim.api.nvim_create_autocmd("WinScrolled", {
  callback = function()
    if Homescreen.buf and vim.api.nvim_buf_is_valid(Homescreen.buf) then
      for _, w in ipairs(vim.api.nvim_list_wins()) do
        if vim.api.nvim_win_is_valid(w) and vim.api.nvim_win_get_buf(w) == Homescreen.buf then
          lock_homescreen_view(w)
        end
      end
    end
  end,
})

vim.api.nvim_create_autocmd("BufEnter", {
  callback = function(args)
    local buf = args.buf
    if not buf or not vim.api.nvim_buf_is_valid(buf) then return end
    local ft = vim.bo[buf].filetype
    local bt = vim.bo[buf].buftype
    if ft == "minimal_home" or vim.b[buf].is_homescreen then
      lock_homescreen_view(vim.api.nvim_get_current_win())
    elseif bt == "" and ft ~= "NvimTree" and ft ~= "color-picker" and not vim.b[buf].is_picker then
      local win = vim.api.nvim_get_current_win()
      if win and vim.api.nvim_win_is_valid(win) and vim.api.nvim_win_get_config(win).relative == "" then
        if _G.sync_window_editor_options then
          _G.sync_window_editor_options(win)
        else
          local p = _G.minimal_prefs or {}
          vim.wo[win].number = (p.lineNumbers ~= "off")
          vim.wo[win].relativenumber = (p.lineNumbers == "relative")
          vim.wo[win].cursorline = (p.cursorLineHighlight ~= false)
          vim.wo[win].signcolumn = p.signColumn or "yes:1"
          vim.wo[win].scrolloff = tonumber(p.scrollOff) or 2
          vim.wo[win].wrap = (not vim.b[buf].minimal_large_file) and (p.wrap ~= false)
          vim.bo[buf].fixeol = (p.insertFinalNewline ~= false)
        end
      end
    end
  end,
})


M.open = _G.open_homescreen
return M
