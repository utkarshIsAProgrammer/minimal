-- Minimal CI smoke probe (headless). Run after config/init.lua loads.
-- Polls briefly for post-startup commands (features load after paint),
-- then checks shared utils, module loading, and that every theme applies.
-- Writes result lines to $SMOKE_OUT (default /tmp/minimal_smoke.txt).
-- Final line is SMOKE_PASS or SMOKE_FAIL. CI greps for SMOKE_PASS.

local out_path = vim.env.SMOKE_OUT or "/tmp/minimal_smoke.txt"
local lines = {}
local failures = {}
local function log(s) lines[#lines + 1] = s end
local function fail(s) failures[#failures + 1] = s end

local tries = 0
local function finish()
  local fo = io.open(out_path, "w")
  if fo then
    fo:write(table.concat(lines, "\n") .. "\n")
    fo:write(#failures == 0 and "SMOKE_PASS\n" or ("SMOKE_FAIL: " .. table.concat(failures, "; ") .. "\n"))
    fo:close()
  end
  vim.cmd("qa!")
end

local function check()
  tries = tries + 1
  local run_file = vim.fn.exists(":RunFile")
  local run_tests = vim.fn.exists(":RunTests")
  if (run_file ~= 2 or run_tests ~= 2) and tries < 100 then
    vim.defer_fn(check, 100)
    return
  end
  log("tries=" .. tries .. " RunFile=" .. run_file .. " RunTests=" .. run_tests)
  if run_file ~= 2 then fail("RunFile missing") end
  if run_tests ~= 2 then fail("RunTests missing") end
  if vim.fn.exists(":MinimalLogs") ~= 2 then fail("MinimalLogs missing") end

  local ok, cu = pcall(require, "minimal_core_utils")
  log("core_utils=" .. tostring(ok))
  if not ok then
    fail("core_utils require failed: " .. tostring(cu))
  else
    log("TODO_PATTERNS=" .. tostring(cu.TODO_PATTERNS and #cu.TODO_PATTERNS))
    if not (cu.TODO_PATTERNS and #cu.TODO_PATTERNS == 12) then fail("TODO_PATTERNS count ~= 12") end
    if type(cu.set_buf_lines_diff) ~= "function" then fail("set_buf_lines_diff missing") end
  end

  for _, m in ipairs({ "minimal_panels", "minimal_pickers", "minimal_themes", "minimal_statusline" }) do
    local o, e = pcall(require, m)
    log(m .. "=" .. tostring(o))
    if not o then fail(m .. " require failed: " .. tostring(e):sub(1, 160)) end
  end

  local thok, th = pcall(require, "minimal_themes")
  if thok and th.ThemeEngine and th.ThemeEngine.apply_theme and th.ThemeEngine.themes then
    local ok_count, fail_count = 0, {}
    for _, t in ipairs(th.ThemeEngine.themes) do
      local o, e = pcall(th.ThemeEngine.apply_theme, t.id)
      if o then ok_count = ok_count + 1 else fail_count[#fail_count + 1] = t.id .. ": " .. tostring(e):sub(1, 160) end
    end
    log("themes_ok=" .. ok_count .. " themes_fail=" .. #fail_count)
    for _, f in ipairs(fail_count) do log("theme_fail " .. f) end
    if ok_count == 0 then fail("no themes applied") end
    if #fail_count > 0 then
      local all_plugin = true
      for _, f in ipairs(fail_count) do
        if not f:find("nvim%-tree") then all_plugin = false end
      end
      if not all_plugin then fail(#fail_count .. " theme(s) failed (non-plugin)") end
    end
  else
    fail("ThemeEngine unavailable")
  end

  finish()
end

check()
