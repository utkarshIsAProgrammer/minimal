-- =============================================================================
-- MINIMAL CODE EDITOR - BLINK.CMP CROSS-FILE HTML/JSX/CSS CLASS PROVIDER
-- =============================================================================
local M = {}

local web_class_fts = {
  html = true, css = true, scss = true, less = true,
  javascript = true, javascriptreact = true,
  typescript = true, typescriptreact = true,
  svelte = true, vue = true, astro = true,
  php = true, htmldjango = true,
  eruby = true, blade = true, heex = true, templ = true, razor = true,
}

local disk_class_cache = { cwd = "", ts = 0, items = {} }

function M.new()
  return setmetatable({}, { __index = M })
end

function M:enabled()
  return web_class_fts[vim.bo.filetype] == true
end

function M:get_trigger_characters()
  return { ".", "-", "_", '"', "'", " " }
end

function M:get_completions(ctx, callback)
  local items = {}
  local seen = {}
  local kind_cls = vim.lsp.protocol.CompletionItemKind.Class

  local function scan_text(text, source_type, target_list)
    if not text or text == "" then return end
    for cls in text:gmatch('class%s*=%s*["\']([^"\']+)["\']') do
      for word in cls:gmatch("[%w%-_]+") do
        if not seen[word] and #word > 1 then
          seen[word] = true
          table.insert(target_list, { label = word, kind = kind_cls, detail = source_type or "HTML Class" })
        end
      end
    end
    for cls in text:gmatch('className%s*=%s*["\']([^"\']+)["\']') do
      for word in cls:gmatch("[%w%-_]+") do
        if not seen[word] and #word > 1 then
          seen[word] = true
          table.insert(target_list, { label = word, kind = kind_cls, detail = "React/JSX Class" })
        end
      end
    end
    for cls in text:gmatch('%.([%a_][%w%-_]*)') do
      if not seen[cls] and #cls > 1 then
        seen[cls] = true
        table.insert(target_list, { label = cls, kind = kind_cls, detail = "CSS Class" })
      end
    end
  end

  for _, buf in ipairs(vim.api.nvim_list_bufs()) do
    if vim.api.nvim_buf_is_loaded(buf) and web_class_fts[vim.bo[buf].filetype] then
      local lines = vim.api.nvim_buf_get_lines(buf, 0, -1, false)
      scan_text(table.concat(lines, "\n"), "Buffer Class", items)
    end
  end

  local cwd = vim.fn.getcwd()
  local now = vim.uv.now()
  if disk_class_cache.cwd ~= cwd or (now - disk_class_cache.ts) > 5000 then
    local cached_items = {}
    pcall(function()
      local files = vim.fs.find(function(name, path)
        if path:match("[/\\]node_modules[/\\]") or path:match("[/\\]%.git[/\\]") or path:match("[/\\]dist[/\\]") or path:match("[/\\]build[/\\]") then
          return false
        end
        return name:match("%.html$") or name:match("%.css$") or name:match("%.jsx$") or name:match("%.tsx$") or name:match("%.svelte$") or name:match("%.vue$")
      end, { path = cwd, limit = 50, type = "file" })

      for _, file_path in ipairs(files) do
        local f = io.open(file_path, "r")
        if f then
          local content = f:read(32768)
          f:close()
          if content then
            local ext = file_path:match("%.([^.]+)$") or ""
            scan_text(content, ext:upper() .. " Class", cached_items)
          end
        end
      end
    end)
    disk_class_cache = { cwd = cwd, ts = now, items = cached_items }
  end

  for _, it in ipairs(disk_class_cache.items) do
    if not seen[it.label] then
      seen[it.label] = true
      table.insert(items, it)
    end
  end

  callback({
    context = ctx,
    is_incomplete_forward = false,
    is_incomplete_backward = false,
    items = items,
  })
end

return M
