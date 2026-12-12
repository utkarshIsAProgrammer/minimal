-- =============================================================================
-- MINIMAL CODE EDITOR - POST-PAINT RUNTIME ORCHESTRATOR
-- =============================================================================
local M = {}

local keys = require("minimal_keys")

function M.boot_after_paint()
  if M._booted then return end
  M._booted = true

  -- Themes/fonts are applied pre-paint in minimal_core (first frame is
  -- final). Only fall back to applying here if that did not happen.
  if not _G._minimal_boot_theme_applied then
    local themes = require("minimal_themes")
    local active_id = themes.ThemeEngine.get_active_theme()
    themes.ThemeEngine.apply_theme(active_id, { skip_redraw = true })
    pcall(themes.FontEngine.apply_config, themes.FontEngine.get_config(), { skip_redraw = true })
  end

  -- Register keymaps before the heavy chrome (NvimTree/bufferline/session) so
  -- the editor accepts shortcuts immediately instead of after tree setup.
  vim.schedule(function()
    pcall(require, "minimal_keys")
    if keys.apply_keybind_overrides then
      pcall(keys.apply_keybind_overrides)
    end
  end)

  -- Load UI chrome (NvimTree, bufferline, rainbow indent blocks, session)
  local chrome = require("minimal_chrome")
  pcall(chrome.init)

  -- Install floating vim.ui.input / vim.ui.select overrides (deferred)
  vim.schedule(function()
    pcall(function()
      require("minimal_ui").install_vim_ui()
    end)
  end)
end

return M
