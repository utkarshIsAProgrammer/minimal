-- =============================================================================
-- MINIMAL CODE EDITOR - POST-PAINT RUNTIME ORCHESTRATOR
-- =============================================================================
local M = {}

function M.boot_after_paint()
  if M._booted then return end
  M._booted = true

  -- Ensure themes & fonts apply cleanly (preserving saved colorscheme & guifont)
  local themes = require("minimal_themes")
  local active_id = themes.ThemeEngine.get_active_theme()
  themes.ThemeEngine.apply_theme(active_id)
  pcall(themes.FontEngine.apply_config, themes.FontEngine.get_config())

  -- Register keymaps before the heavy chrome (NvimTree/bufferline/session) so
  -- the editor accepts shortcuts immediately instead of after tree setup.
  vim.schedule(function()
    pcall(require, "minimal_keys")
    if _G.apply_keybind_overrides then
      pcall(_G.apply_keybind_overrides)
    end
  end)

  -- Load UI chrome (NvimTree, bufferline, rainbow indent blocks, session)
  local chrome = require("minimal_chrome")
  pcall(chrome.init)

  -- Reapply persisted user prefs after modules are ready
  if _G.apply_minimal_prefs then
    pcall(_G.apply_minimal_prefs)
  end

  -- Install floating vim.ui.input / vim.ui.select overrides (deferred)
  vim.schedule(function()
    pcall(function()
      require("minimal_ui").install_vim_ui()
    end)
  end)

  if _G.reapply_all_icon_colors then
    vim.schedule(_G.reapply_all_icon_colors)
  end
end

return M
