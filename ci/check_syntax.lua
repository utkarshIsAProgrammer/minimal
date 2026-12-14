-- Lua syntax check for CI. Run inside Neovim so the real LuaJIT
-- dialect of the editor is used (plain luac can reject valid code).
-- Prints SYNTAX_PASS on success, SYNTAX_FAIL <file>: <err> per failure.

local files = {}
local function add(pattern)
  for _, f in ipairs(vim.fn.glob(pattern, false, true)) do
    files[#files + 1] = f
  end
end

add("config/init.lua")
add("config/lua/*.lua")
add("ci/*.lua")

table.sort(files)

local fails = 0
for _, f in ipairs(files) do
  local fn, err = loadfile(f)
  if not fn then
    fails = fails + 1
    print("SYNTAX_FAIL " .. f .. ": " .. tostring(err))
  end
end

if fails == 0 then
  print("SYNTAX_PASS files=" .. #files)
else
  print("SYNTAX_FAIL total=" .. fails)
end
