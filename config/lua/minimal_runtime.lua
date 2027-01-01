-- =============================================================================
-- MINIMAL CODE EDITOR - POST-PAINT RUNTIME ORCHESTRATOR
-- =============================================================================
local M = {}

-- NOTE: do NOT eagerly require minimal_keys at top level here. This module
-- is required from minimal_core's VimEnter boot, and keys/panels/chrome
-- load in a circle; an eager top-level require can re-enter and abort
-- with "loop or previous error". Resolve lazily inside the schedule
-- (mirrors the working main bundle runtime).
-- Reload (Ctrl+Shift+R) registered at boot entry, before optional
-- minimal_keys load finishes, so the key frees the app even if the
-- keys module hits a circular-require retry. Guarded to run once.
local function register_early_reload_key()
  if _G._minimal_reload_key_registered then return end
  _G._minimal_reload_key_registered = true
  local function do_reload()
    if _G._minimal_reload_app then
      pcall(_G._minimal_reload_app)
    else
      local ok_ch, ch = pcall(require, "minimal_chrome")
      if ok_ch and ch.save_focus_state then pcall(ch.save_focus_state) end
      if ok_ch and ch.save_stopwatch_state then pcall(ch.save_stopwatch_state) end
      local ok_s, sess = pcall(require, "minimal_session")
      if ok_s and sess then
        if sess.save_session then pcall(sess.save_session) end
        if sess.mark_reload_pending then pcall(sess.mark_reload_pending) end
      end
      vim.cmd("restart")
    end
  end
  vim.keymap.set({ "n", "i", "v", "s", "t" }, "<C-S-r>", do_reload, { desc = "Reload App" })
  if vim.fn.exists(":MinimalReload") == 0 then
    vim.api.nvim_create_user_command("MinimalReload", do_reload, { desc = "Reload App" })
  end
end

-- Register now too: core requires this module before VimEnter, and
-- headless -c probes run before VimEnter fires. In the GUI this is
-- still before user input matters.
register_early_reload_key()
M.register_early_reload_key = register_early_reload_key

function M.boot_after_paint()
  register_early_reload_key()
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
  local function ensure_keys_loaded()
    if package.loaded["minimal_keys"] then return true end
    local ok_k, keys = pcall(require, "minimal_keys")
    if ok_k and type(keys) == "table" then
      if keys.apply_keybind_overrides then pcall(keys.apply_keybind_overrides) end
      return true
    end
    -- A circular require can fail once during early boot; retry on next tick.
    vim.schedule(function()
      local ok2, k2 = pcall(require, "minimal_keys")
      if ok2 and type(k2) == "table" and k2.apply_keybind_overrides then
        pcall(k2.apply_keybind_overrides)
      end
    end)
    return false
  end
  ensure_keys_loaded()
  -- Load the six new feature keys with the rest, so live key lists see them.
  local ok_f0, feats0 = pcall(require, "minimal_features")
  if ok_f0 and feats0 and feats0.setup then pcall(feats0.setup) end
  -- Headless/GUI can reach here before VimEnter (did_enter=0); the once
  -- VimEnter net below would never fire. Also retry without depending on it.
  vim.defer_fn(function()
    if not package.loaded["minimal_keys"] then ensure_keys_loaded() end
  end, 120)
  vim.defer_fn(function()
    if not package.loaded["minimal_keys"] then
      -- pcall returned the partial M earlier via the _minimal_keys_loaded
      -- guard; clear it so the full file re-runs and registers all maps.
      _G._minimal_keys_loaded = nil
      package.loaded["minimal_keys"] = nil
      ensure_keys_loaded()
    end
  end, 600)
  -- Safety net: if a plugin/LSP overwrote buffer-local maps, global maps
  -- (set by minimal_keys) remain the fallback; but if keys never loaded at
  -- all (early cycle), force one more attempt once UI is settled.
  vim.api.nvim_create_autocmd("VimEnter", {
    once = true,
    callback = function()
      vim.schedule(function()
        if not package.loaded["minimal_keys"] then ensure_keys_loaded() end
      end)
    end,
  })

  -- Load UI chrome (NvimTree, bufferline, rainbow indent blocks, session)
  local chrome = require("minimal_chrome")
  pcall(chrome.init)

  -- Install floating vim.ui.input / vim.ui.select / bottom-right toast overrides
  pcall(function()
    require("minimal_ui").install_vim_ui()
  end)

  -- Ambient visual polish (jump shimmer, scope glow, edge scrollbar ticks, save pulse)
  pcall(function()
    require("minimal_polish").init()
  end)

  -- Docs-parity layer: every :Command and keybinding printed in the docs must
  -- exist and do what the docs say. Runs after keys/chrome so parity maps win,
  -- and re-applies once more shortly after for anything registered late.
  vim.schedule(function()
    pcall(function() require("minimal_parity").apply() end)
  end)
  vim.defer_fn(function()
    pcall(function() require("minimal_parity").apply() end)
  end, 400)
end

return M
