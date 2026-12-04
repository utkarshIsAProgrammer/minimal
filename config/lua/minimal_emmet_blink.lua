-- =============================================================================
-- MINIMAL CODE EDITOR - BLINK.CMP EMMET PROVIDER
-- =============================================================================
local M = {}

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

function M.new()
  return setmetatable({}, { __index = M })
end

function M:enabled()
  return emmet_fts[vim.bo.filetype] == true and vim.g.loaded_emmet_vim == 1
end

function M:get_trigger_characters()
  return { ".", "#", ">", "*", "+", "!", ":" }
end

function M:get_completions(ctx, callback)
  local empty = function()
    callback({
      context = ctx,
      is_incomplete_forward = false,
      is_incomplete_backward = false,
      items = {},
    })
  end

  local row = (ctx.cursor[1] or 1) - 1
  local col = ctx.cursor[2] or 0
  local before = string.sub(ctx.line or "", 1, col)
  local abbr = before:match("[%w%.#_:%*>%+%[%]=!-]+$")
  if not abbr or abbr == "" then
    return empty()
  end

  local is_compound = abbr:find("[%.#>%*%+!:]") ~= nil
  if not is_compound and not emmet_common_tags[abbr] then
    return empty()
  end

  local ok_exp, exp = pcall(vim.fn["emmet#isExpandable"])
  if not ok_exp or exp ~= 1 then
    return empty()
  end

  callback({
    context = ctx,
    is_incomplete_forward = true,
    is_incomplete_backward = false,
    items = {
      {
        label = abbr,
        kind = vim.lsp.protocol.CompletionItemKind.Snippet,
        detail = "Emmet Abbreviation",
        documentation = {
          kind = vim.lsp.protocol.MarkupKind.Markdown,
          value = "**Emmet Abbreviation**\n\nAccept with `Enter` or `Tab` to expand `" .. abbr .. "`",
        },
        textEdit = {
          newText = abbr,
          range = {
            start = { line = row, character = col - #abbr },
            ["end"] = { line = row, character = col },
          },
        },
        data = { is_emmet = true, abbr = abbr },
      },
    },
  })
end

function M:execute(_, _, callback, default_implementation)
  default_implementation()
  vim.schedule(function()
    pcall(vim.fn["emmet#expandAbbr"], 0, "")
    if _G.move_cursor_inside_empty_quotes then
      _G.move_cursor_inside_empty_quotes(true)
    end
  end)
  callback()
end

return M
