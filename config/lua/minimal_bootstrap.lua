local M = {}
local state_file = vim.fn.stdpath("data") .. "/minimal_bootstrap.json"

local function load_state()
  local f = io.open(state_file, "r")
  if not f then return {} end
  local ok, data = pcall(vim.fn.json_decode, f:read("*a"))
  f:close()
  return (ok and type(data) == "table") and data or {}
end

local function save_state(s)
  local f = io.open(state_file, "w")
  if f then f:write(vim.fn.json_encode(s)); f:close() end
end

local recipes = {
  go = { bins = { "gopls", "goimports" }, cmd = "go install golang.org/x/tools/gopls@latest && go install golang.org/x/tools/cmd/goimports@latest" },
  rust = { bins = { "rust-analyzer", "rustfmt" }, cmd = "rustup component add rust-analyzer rustfmt" },
  python = { bins = { "pyright", "ruff" }, cmd = "pipx install pyright ruff" },
  javascript = { bins = { "typescript-language-server" }, cmd = "npm i -g typescript-language-server typescript" },
  typescript = { bins = { "typescript-language-server" }, cmd = "npm i -g typescript-language-server typescript" },
  c = { bins = { "clangd", "clang-format" }, cmd = "sudo apt-get install -y clangd clang-format" },
  cpp = { bins = { "clangd", "clang-format" }, cmd = "sudo apt-get install -y clangd clang-format" },
  java = { bins = { "jdtls" }, cmd = "brew install jdtls" },
  php = { bins = { "intelephense" }, cmd = "npm i -g intelephense" },
  ruby = { bins = { "solargraph" }, cmd = "gem install solargraph" },
}

local function ensure(ft)
  local r = recipes[ft]
  if not r then return end
  local st = load_state()
  if st[ft] then return end
  for _, b in ipairs(r.bins) do
    if vim.fn.executable(b) == 0 then
      vim.notify("Minimal: installing " .. ft .. " tools...", vim.log.levels.INFO, { timeout = 10000 })
      vim.fn.system(r.cmd)
      break
    end
  end
  st[ft] = true
  save_state(st)
end

vim.api.nvim_create_autocmd("FileType", {
  callback = function(args)
    ensure(vim.bo[args.buf].filetype)
  end,
})

M.ensure = ensure
return M
