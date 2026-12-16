-- =============================================================================
-- MINIMAL - Homescreen Pet (vscode-pets style companion)
-- =============================================================================
-- A small animated pet that lives along the bottom of the homescreen.
-- Float window anchored to the homescreen window, state machine (walk / sit /
-- sleep / happy), click to pet it. Lives only while the homescreen is open;
-- the animation tick self-terminates the moment the homescreen disappears.
-- Toggle: Settings -> Appearance -> "Homescreen Pet" (default on).
-- =============================================================================

local M = {}

local uv = vim.uv or vim.loop
local api = vim.api

local timer, win, buf = nil, nil, nil

-- sprite frames: 3 lines each, all frames padded to the same width
local W = 12
local function frame(lines)
  local out = {}
  for _, l in ipairs(lines) do
    out[#out + 1] = l .. string.rep(" ", W - #l)
  end
  while #out < 3 do
    out[#out + 1] = string.rep(" ", W)
  end
  return out
end

local SPRITES = {
  walk_a = frame({ "/\\_/\\", "( o.o )", " > ^ <" }),
  walk_b = frame({ "/\\_/\\", "( o.o )", "/   \\" }),
  sit = frame({ "/\\_/\\", "( -.- )", "  w  " }),
  sleep = frame({ "/\\_/\\", "( -.- ) z", "  w  z" }),
  happy = frame({ "/\\_/\\", "( ^.^ )", " <3 <3" }),
}

local COLORS = {
  body = "#f5a742",
  face = "#ffb86b",
  heart = "#ff5ea0",
  zz = "#8a93a6",
}

local pet = {
  x = 4, -- left column inside the homescreen window
  dir = 1,
  state = "walk", -- walk | sit | sleep | happy
  ticks = 0, -- ticks remaining in current state
  frame = 0,
  hearts = 0, -- ticks the heart overlay stays
}

local function homescreen_win()
  local hbuf = rawget(require("minimal_homescreen").Homescreen or {}, "buf")
  if not hbuf or not api.nvim_buf_is_valid(hbuf) then return nil end
  for _, w in ipairs(api.nvim_list_wins()) do
    if api.nvim_win_is_valid(w) and api.nvim_win_get_buf(w) == hbuf then
      return w, hbuf
    end
  end
  return nil
end

local function apply_highlights()
  local norm = api.nvim_get_hl(0, { name = "Normal", link = false })
  local bg = norm and norm.bg or nil
  api.nvim_set_hl(0, "MinimalPet", { fg = COLORS.body, bg = bg, default = true })
  api.nvim_set_hl(0, "MinimalPetFace", { fg = COLORS.face, bg = bg, default = true })
  api.nvim_set_hl(0, "MinimalPetHeart", { fg = COLORS.heart, bg = bg, default = true })
  api.nvim_set_hl(0, "MinimalPetZz", { fg = COLORS.zz, bg = bg, default = true })
end

local function render()
  if not buf or not api.nvim_buf_is_valid(buf) then return end
  local sprite
  if pet.state == "sleep" then
    sprite = SPRITES.sleep
  elseif pet.state == "happy" or pet.hearts > 0 then
    sprite = SPRITES.happy
  elseif pet.state == "sit" then
    sprite = SPRITES.sit
  else
    sprite = (pet.frame % 2 == 0) and SPRITES.walk_a or SPRITES.walk_b
  end
  -- face line gets its own highlight
  local lines = { sprite[1], sprite[2], sprite[3] }
  vim.bo[buf].modifiable = true
  api.nvim_buf_set_lines(buf, 0, -1, false, lines)
  vim.bo[buf].modifiable = false

  pcall(api.nvim_buf_clear_namespace, buf, -1, 0, -1)
  local ns = api.nvim_create_namespace("minimal_pet")
  api.nvim_buf_set_extmark(buf, ns, 0, 0, { end_col = W, hl_group = "MinimalPet", priority = 50 })
  api.nvim_buf_set_extmark(buf, ns, 1, 0, { end_col = W, hl_group = "MinimalPetFace", priority = 50 })
  api.nvim_buf_set_extmark(buf, ns, 2, 0, { end_col = W, hl_group = "MinimalPet", priority = 50 })
  if pet.hearts > 0 then
    api.nvim_buf_set_extmark(buf, ns, 0, 0, {
      virt_text = { { " <3", "MinimalPetHeart" } },
      virt_text_pos = "eol",
      priority = 60,
    })
  end
  if pet.state == "sleep" then
    api.nvim_buf_set_extmark(buf, ns, 0, 0, {
      virt_text = { { " z z", "MinimalPetZz" } },
      virt_text_pos = "eol",
      priority = 60,
    })
  end
end

local function place()
  if not win or not api.nvim_win_is_valid(win) then return end
  local hw = homescreen_win()
  if not hw then return end
  local ok, cfg = pcall(api.nvim_win_get_config, win)
  if not ok then return end
  cfg.relative = "win"
  cfg.win = hw
  cfg.anchor = "SW"
  cfg.row = -1 -- sit on the bottom edge of the homescreen window
  cfg.col = pet.x
  pcall(api.nvim_win_set_config, win, cfg)
end

local function pick_state()
  local r = math.random()
  if r < 0.55 then
    pet.state = "walk"
    pet.dir = (math.random() < 0.5) and -1 or 1
    pet.ticks = 6 + math.random(0, 10)
  elseif r < 0.75 then
    pet.state = "sit"
    pet.ticks = 4 + math.random(0, 6)
  else
    pet.state = "sleep"
    pet.ticks = 8 + math.random(0, 10)
  end
end

local function tick()
  local hw = homescreen_win()
  if not hw then
    M.stop()
    return
  end
  local prefs = (require("minimal_prefs").prefs) or {}
  if prefs.homescreenPet == false then
    M.stop()
    return
  end
  if pet.hearts > 0 then pet.hearts = pet.hearts - 1 end

  local width = math.max(20, vim.wo[hw].width or 80)
  pet.ticks = pet.ticks - 1
  if pet.ticks <= 0 and pet.state ~= "happy" then
    pick_state()
  end
  if pet.state == "walk" then
    pet.frame = pet.frame + 1
    pet.x = pet.x + pet.dir * 2
    if pet.x < 2 then pet.x, pet.dir = 2, 1 end
    if pet.x > width - W - 2 then pet.x, pet.dir = width - W - 2, -1 end
  end

  apply_highlights()
  render()
  place()
end

local function feedkeys_pet()
  -- any interaction pets the cat
  pet.state = "happy"
  pet.hearts = 3
  pet.ticks = 3
end

function M.start()
  if buf and api.nvim_buf_is_valid(buf) and win and api.nvim_win_is_valid(win) then
    return -- already running
  end
  local prefs = (require("minimal_prefs").prefs) or {}
  if prefs.homescreenPet == false then return end
  local hw = homescreen_win()
  if not hw then return end

  apply_highlights()
  buf = api.nvim_create_buf(false, true)
  vim.bo[buf].buftype = "nofile"
  vim.bo[buf].bufhidden = "wipe"
  vim.bo[buf].modifiable = true
  vim.b[buf].is_pet = true
  api.nvim_buf_set_lines(buf, 0, -1, false, SPRITES.walk_a)

  win = api.nvim_open_win(buf, false, {
    relative = "win",
    win = hw,
    anchor = "SW",
    row = -1,
    col = pet.x,
    width = W,
    height = 3,
    style = "minimal",
    border = "none",
    focusable = false,
    zindex = 30,
  })
  if not win or not api.nvim_win_is_valid(win) then
    buf = nil
    return
  end
  vim.wo[win].winhighlight = "Normal:MinimalPet"
  vim.wo[win].winblend = 0
  vim.wo[win].foldenable = false

  -- clicking / pressing any key on the pet pets it
  local function pet_map(lhs)
    vim.keymap.set({ "n", "i", "v" }, lhs, function()
      feedkeys_pet()
      return "" -- consume without inserting
    end, { buffer = buf, nowait = true, expr = true, desc = "Pet the cat" })
  end
  pet_map("<LeftMouse>")
  pet_map("<CR>")
  pet_map("<Space>")

  if timer then pcall(function() timer:stop() end) end
  timer = uv.new_timer()
  timer:start(300, 280, vim.schedule_wrap(function()
    pcall(tick)
  end))
  tick()
end

function M.stop()
  if timer then
    pcall(function() timer:stop() end)
    pcall(function() timer:close() end)
    timer = nil
  end
  if win and api.nvim_win_is_valid(win) then
    pcall(api.nvim_win_close, win, true)
  end
  win = nil
  if buf and api.nvim_buf_is_valid(buf) then
    pcall(api.nvim_buf_delete, buf, { force = true })
  end
  buf = nil
end

function M.pet_now()
  feedkeys_pet()
end

-- stop when the homescreen buffer goes away (opening a file wipes it)
api.nvim_create_autocmd("BufWipeout", {
  pattern = "*",
  callback = function(args)
    if buf and args.buf == buf then
      -- our own float buffer was wiped (e.g. by a full wipe); just stop
      M.stop()
      return
    end
    local h = require("minimal_homescreen").Homescreen
    if h and h.buf and args.buf == h.buf then
      M.stop()
    end
  end,
})

api.nvim_create_autocmd("VimLeavePre", { callback = function() M.stop() end })

return M
