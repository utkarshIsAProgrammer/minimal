-- =============================================================================
-- MINIMAL - Homescreen Night Owl (ascii-magic "owl-blink" piece)
-- =============================================================================
-- A horned owl on a moonlit branch that blinks and turns its head, rendered
-- live in the homescreen buffer. Faithful Lua port of the ascii-magic kit.js
-- + owl-blink piece (https://www.ascii-magic.com/ascii/owl-blink, used with
-- attribution). No precomputed data: frames are drawn procedurally at 8 fps.
-- =============================================================================

local M = {}

local api = vim.api
local _band, _bxor, _bor, _rshift = bit.band, bit.bxor, bit.bor, bit.rshift
local floor = math.floor
-- LuaJIT bit ops return signed 32-bit; everything here needs unsigned math.
local function u32(x)
  x = _band(x, 0xffffffff)
  if x < 0 then x = x + 4294967296 end
  return x
end
local function band(a, b) return u32(_band(a, b)) end
local function bxor(a, b) return u32(_bxor(a, b)) end
local function bor(a, b) return u32(_bor(a, b)) end
local function rshift(a, b) return _rshift(a, b) end

local function imul(a, b)
  -- band(a, 0xffff0000) is the ALREADY-SHIFTED high half, so:
  -- (a*b) mod 2^32 = (ah*bh)[drops] + ah*bl + al*bh + al*bl, all mod 2^32
  local ah = band(a, 0xffff0000)
  local al = band(a, 0x0000ffff)
  local bh = band(b, 0xffff0000)
  local bl = band(b, 0x0000ffff)
  return band(ah * bl + al * bh + al * bl, 0xffffffff)
end

local function clamp(v, a, b)
  a = a or 0; b = b or 1
  if v < a then return a end
  if v > b then return b end
  return v
end
local function lerp(a, b, t) return a + (b - a) * t end
local function smooth(t) return t * t * (3 - 2 * t) end
local TAU = math.pi * 2

-- mulberry32 PRNG (matches kit.js exactly)
local function rng(seed)
  local a = band(seed, 0xffffffff)
  return function()
    a = band(a + 0x6d2b79f5, 0xffffffff)
    local t = a
    t = imul(bxor(t, rshift(t, 15)), bor(t, 1))
    t = bxor(t, band(t + imul(bxor(t, rshift(t, 7)), bor(t, 61)), 0xffffffff))
    return band(bxor(t, rshift(t, 14)), 0xffffffff) / 4294967296
  end
end

local function hash2(x, y, s)
  local h = x * 374761393 + y * 668265263 + s * 2147483647
  h = band(h, 0xffffffff)
  h = imul(bxor(h, rshift(h, 13)), 1274126177)
  return band(bxor(h, rshift(h, 16)), 0xffffffff) / 4294967296
end

local function noise2(x, y, seed)
  local xi, yi = floor(x), floor(y)
  local xf, yf = smooth(x - xi), smooth(y - yi)
  local a = hash2(xi, yi, seed)
  local b = hash2(xi + 1, yi, seed)
  local c = hash2(xi, yi + 1, seed)
  local d = hash2(xi + 1, yi + 1, seed)
  return lerp(lerp(a, b, xf), lerp(c, d, xf), yf)
end

local function fbm(x, y, octaves, seed)
  local v, amp, f, norm = 0, 0.5, 1, 0
  for i = 0, octaves - 1 do
    v = v + amp * noise2(x * f, y * f, seed + i * 17)
    norm = norm + amp; amp = amp * 0.5; f = f * 2
  end
  return v / norm
end

local function gradient(stops, n)
  local rgb = {}
  for _, h in ipairs(stops) do
    rgb[#rgb + 1] = { tonumber(h:sub(2, 3), 16), tonumber(h:sub(4, 5), 16), tonumber(h:sub(6, 7), 16) }
  end
  local out = {}
  for i = 0, n - 1 do
    local t = (i / (n - 1)) * (#rgb - 1)
    local j = math.min(#rgb - 2, floor(t))
    local f = t - j
    local c = {}
    for k = 1, 3 do c[k] = math.floor(lerp(rgb[j + 1][k], rgb[j + 2][k], f) + 0.5) end
    out[#out + 1] = string.format("#%02x%02x%02x", c[1], c[2], c[3])
  end
  return out
end

local KEYS = "0123456789abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ"
local function kkey(i) return KEYS:sub(i + 1, i + 1) end

-- ── owl-blink palette (piece.mjs) ───────────────────────────────────────────
local P = {}
local function add(colors)
  local o = #P
  for _, c in ipairs(colors) do P[#P + 1] = c end
  return o
end
local SKY = add(gradient({ "#050818", "#0c1430", "#182850", "#2a4070" }, 10))
local MOON = add(gradient({ "#c8c6a8", "#e8e4c4", "#fffbe6" }, 4))
local BRANCH = add(gradient({ "#1a0e06", "#33200e", "#4e341a", "#6a4a26" }, 4))
local LEAF = add({ "#14301a", "#22502a" })
local FEATH = add(gradient({ "#2a1a0e", "#4a2e16", "#6e4622", "#946232", "#b88446", "#d8aa6a" }, 12))
local FACE = add(gradient({ "#a8885a", "#c8a676", "#e4caa0" }, 4))
local EYE = add({ "#f4b81a", "#ffd84a", "#d86a0a" })
local PUPIL = add({ "#080402" })
local BEAK = add({ "#5a4a3a", "#8a7a64" })
local CLAW = add({ "#c8a040" })
local STAR = add({ "#d8e0ff" })

M.palette = P
M.cols, M.rows, M.fps = 76, 38, 8

local SH = { " ", "░", "▒", "▓", "█" }
local function sh_at(i) return SH[i + 1] end

local KEYF = { { 0, 0 }, { 3, 0 }, { 3.6, -1 }, { 5.4, -1 }, { 6, 0 }, { 8, 0 }, { 8.6, 1 }, { 10.4, 1 }, { 11, 0 }, { 13, 0 } }

local function turnAt(t)
  local p = t % 13
  for i = 1, #KEYF - 1 do
    local a, va = KEYF[i][1], KEYF[i][2]
    local b, vb = KEYF[i + 1][1], KEYF[i + 1][2]
    if p >= a and p < b then return va + (vb - va) * smooth((p - a) / (b - a)) end
  end
  return 0
end

local function blinkAt(t)
  local p = t % 4.3
  local function one(c)
    local d = math.abs(p - c)
    if d < 0.12 then return 1 - d / 0.12 end
    return 0
  end
  local second = 0
  if math.floor(t / 4.3) % 3 == 1 then second = one(1.55) end
  return math.max(one(1.2), second)
end

local grid_ch, grid_co = {}, {}

local function g_clear()
  local n = M.cols * M.rows
  for i = 0, n - 1 do grid_ch[i] = " "; grid_co[i] = " " end
end

local function g_set(x, y, ch, co)
  x, y = floor(x), floor(y)
  if x < 0 or y < 0 or x >= M.cols or y >= M.rows then return end
  local i = x + y * M.cols
  grid_ch[i] = ch
  if co ~= nil then grid_co[i] = co end
end

local function utf8_chars(s)
  local out = {}
  local i = 1
  while i <= #s do
    local b = s:byte(i)
    local len = 1
    if b >= 0xF0 then len = 4 elseif b >= 0xE0 then len = 3 elseif b >= 0xC0 then len = 2 end
    out[#out + 1] = s:sub(i, i + len - 1)
    i = i + len
  end
  return out
end

local function g_text(x, y, s, co)
  for i, ch in ipairs(utf8_chars(s)) do
    g_set(x + i - 1, y, ch, co)
  end
end

local function g_hline(x0, x1, y, ch, co)
  for x = math.min(x0, x1), math.max(x0, x1) do g_set(x, y, ch, co) end
end

-- ── homescreen float lifecycle ──────────────────────────────────────────────
local uv = vim.uv or vim.loop
local timer, win, buf = nil, nil, nil
local t_anim = 0
local active = false
local OWL_W, OWL_H = 76, 38
local MIN_W, MIN_H = 158, 42 -- owl needs its own right-hand zone

local function homescreen_win()
  -- the cached Homescreen.buf can go stale (buffer recreated); scan windows
  -- for the live homescreen buffer instead
  for _, w in ipairs(api.nvim_list_wins()) do
    if api.nvim_win_is_valid(w) then
      local b = api.nvim_win_get_buf(w)
      if vim.b[b].is_homescreen or vim.bo[b].filetype == "minimal_home" then
        return w
      end
    end
  end
  return nil
end

local function room(hw)
  return api.nvim_win_get_width(hw) >= MIN_W and api.nvim_win_get_height(hw) >= MIN_H
end

local function ensure_highlights()
  local norm = api.nvim_get_hl(0, { name = "Normal", link = false })
  local bg = (norm and norm.bg) and string.format("#%06x", norm.bg) or nil
  for i, hex in ipairs(P) do
    local name = "MinimalOwl" .. (i - 1)
    local cur = api.nvim_get_hl(0, { name = name, link = false })
    if not cur or not cur.fg or cur.fg ~= nil then
      -- refresh each start so theme switches keep the owl readable
      api.nvim_set_hl(0, name, { fg = hex, bg = bg, default = true })
    end
  end
end

-- draw one frame into the float buffer as color runs
local function draw()
  if not buf or not api.nvim_buf_is_valid(buf) then return end
  local lines, clines = M.frame(t_anim)
  vim.bo[buf].modifiable = true
  api.nvim_buf_set_lines(buf, 0, -1, false, lines)
  vim.bo[buf].modifiable = false
  pcall(api.nvim_buf_clear_namespace, buf, -1, 0, -1)
  local ns = api.nvim_create_namespace("minimal_owl")
  for r = 1, OWL_H do
    local row = clines[r]
    local run_start, run_key = nil, nil
    for c = 1, OWL_W + 1 do
      local k = row:sub(c, c)
      if k ~= run_key then
        if run_key and run_key ~= " " and run_start and c - 1 >= run_start then
          local name = "MinimalOwl" .. tostring(KEYS:find(run_key, 1, true) - 1)
          pcall(api.nvim_buf_set_extmark, buf, ns, r - 1, run_start - 1, {
            end_col = c - 1,
            hl_group = name,
            priority = 50,
          })
        end
        run_start, run_key = c, k
      end
    end
  end
end

local function place(hw)
  if not win or not api.nvim_win_is_valid(win) then return end
  local w = api.nvim_win_get_width(hw)
  pcall(api.nvim_win_set_config, win, {
    relative = "win",
    win = hw,
    anchor = "NW",
    row = 1,
    col = w - OWL_W - 2,
    width = OWL_W,
    height = OWL_H,
  })
end

local function tick()
  local hw = homescreen_win()
  if not hw then
    M.stop()
    return
  end
  local prefs = (require("minimal_prefs").prefs) or {}
  if prefs.homescreenOwl == false or not room(hw) then
    M.stop()
    return
  end
  t_anim = (t_anim + 0.125) % 13
  ensure_highlights()
  draw()
  place(hw)
end

--- Called from the homescreen render: shows/hides the owl to match the
--- current window, returns true when the dashboard should reserve the
--- right-hand owl zone.
function M.sync()
  local prefs = (require("minimal_prefs").prefs) or {}
  if prefs.homescreenOwl == false then
    M.stop()
    return false
  end
  local hw = homescreen_win()
  if not hw or not room(hw) then
    M.stop()
    return false
  end
  if not (win and api.nvim_win_is_valid(win) and buf and api.nvim_buf_is_valid(buf)) then
    ensure_highlights()
    buf = api.nvim_create_buf(false, true)
    vim.bo[buf].buftype = "nofile"
    vim.bo[buf].bufhidden = "wipe"
    vim.bo[buf].modifiable = true
    vim.b[buf].is_owl = true
    api.nvim_buf_set_lines(buf, 0, -1, false, { string.rep(" ", OWL_W) })
    local w = api.nvim_win_get_width(hw)
    local ok, wv = pcall(api.nvim_open_win, buf, false, {
      relative = "win",
      win = hw,
      anchor = "NW",
      row = 1,
      col = w - OWL_W - 2,
      width = OWL_W,
      height = OWL_H,
      style = "minimal",
      border = "none",
      focusable = false,
      mouse = false,
      zindex = 25,
    })
    if not ok or not wv or not api.nvim_win_is_valid(wv) then
      buf = nil
      return false
    end
    win = wv
    vim.wo[win].foldenable = false
    t_anim = 0
    if timer then pcall(function() timer:stop() end) end
    timer = uv.new_timer()
    timer:start(120, 125, vim.schedule_wrap(function() pcall(tick) end))
  end
  place(hw)
  if not active then
    draw() -- first paint; further frames come from the animation tick
    active = true
  end
  return true
end

function M.stop()
  active = false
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

function M.is_active() return active end

api.nvim_create_autocmd("BufWipeout", {
  pattern = "*",
  callback = function(args)
    local h = require("minimal_homescreen").Homescreen
    if h and h.buf and args.buf == h.buf then M.stop() end
  end,
})
api.nvim_create_autocmd("VimLeavePre", { callback = function() M.stop() end })

local stars
local function init_stars()
  stars = {}
  local r = rng(13)
  for _ = 1, 45 do
    stars[#stars + 1] = { floor(r() * M.cols), floor(r() * 26), r() * TAU }
  end
end
init_stars()

-- one animation frame at time t (seconds); returns rows of {text, color} strings
function M.frame(t)
  g_clear()
  local turn = turnAt(t)
  local blink = blinkAt(t)
  local cx = 38
  local function ell(ex, ey, rx, ry, fn)
    for y = floor(ey - ry), ey + ry do
      for x = floor(ex - rx), ex + rx do
        local dx = (x - ex) / rx
        local dy = (y - ey) / ry
        local d = dx * dx + dy * dy
        if d <= 1 then fn(x, y, dx, dy, d) end
      end
    end
  end

  for y = 0, M.rows - 1 do
    for x = 0, M.cols - 1 do
      local md = math.sqrt(((x - 58) / 2) ^ 2 + (y - 9) ^ 2)
      local v = clamp(0.15 + (y / M.rows) * 0.35 + math.exp(-md / 8) * 0.55 + (fbm(x * 0.05 + t * 0.02, y * 0.15, 3, 2) - 0.5) * 0.25)
      g_set(x, y, sh_at(1 + math.min(3, floor(v * 3.5))), kkey(SKY + math.min(9, floor(v * 10))))
    end
  end
  for _, s in ipairs(stars) do
    if math.sin(t * 1.2 + s[3]) > 0 then g_set(s[1], s[2], "·", kkey(STAR)) end
  end
  ell(58, 9, 14, 7, function(x, y, dx, dy, d)
    g_set(x, y, noise2(x * 0.3, y * 0.5, 4) > 0.65 and "▓" or "█", kkey(MOON + math.min(3, floor((1 - d) * 3 + 0.8 - dx * 0.4))))
  end)
  for x = 0, M.cols - 1 do
    local y0 = 31 + math.floor(math.sin(x * 0.06) * 0.8 + (x - cx) * 0.03 + 0.5)
    for k = 0, 2 do
      g_set(x, y0 + k, (k == 0 and "▄") or (noise2(x * 0.4, k, 5) > 0.6 and "▓" or "█"), kkey(BRANCH + (k == 0 and 3 or (2 - k + 1))))
    end
    if x % 13 == 4 then
      g_text(x - 1, y0 - 1, "▄█▄", kkey(LEAF + 1))
      g_text(x - 2, y0 - 2, "▄▀ ▀", kkey(LEAF))
    end
  end
  for y = 34, M.rows - 1 do
    for x = 0, M.cols - 1 do
      g_set(x, y, noise2(x * 0.3, y, 3) > 0.5 and "▓" or "█", kkey(LEAF))
    end
  end
  local bcy = 23 + math.sin(t * 1.1) * 0.15
  ell(cx, bcy, 13, 8, function(x, y, dx, dy, d)
    local wing = math.abs(dx) > 0.62
    local lit = clamp(0.55 - dy * 0.2 - dx * 0.2 + (1 - d) * 0.25)
    if wing then
      local xs = (dx > 0) and x or -x
      g_set(x, y, ((y + xs) % 3 == 0) and "▓" or "█", kkey(FEATH + math.min(11, floor(lit * 8))))
    else
      local chest = math.sqrt((dx / 0.62) ^ 2 + ((dy - 0.15) / 0.95) ^ 2) < 1
      local chev = chest and ((floor(y + 0.5) + floor(math.abs(x - cx) * 0.5 + 0.5)) % 2 == 0)
      if chest then
        g_set(x, y, chev and "v" or "█", kkey(FEATH + (chev and 6 or 10)))
      else
        g_set(x, y, "█", kkey(FEATH + math.min(11, floor(lit * 10))))
      end
    end
  end)
  for _, fx in ipairs({ cx - 5, cx + 3 }) do g_text(fx, 30, "▼▼▼", kkey(CLAW)) end
  local hcx = cx + turn * 1.5
  local hcy = 11.5
  local ftx = cx + turn * 5.5
  for _, e in ipairs({ { hcx - 9, -1 }, { hcx + 9, 1 } }) do
    local ex, dir = e[1], e[2]
    for k = 0, 3 do
      local w = 1 + floor(k * 0.8)
      for dx = 0, w - 1 do
        g_set(ex + dir * (3 - k) * 0.6 - dir * dx, hcy - 7 + k, "█", kkey(FEATH + 3 + k))
      end
    end
  end
  ell(hcx, hcy, 14, 6.6, function(x, y, dx, dy, d)
    local lit = clamp(0.6 - dy * 0.3 + (1 - d) * 0.25 + noise2(x * 0.6, y, 8) * 0.15)
    g_set(x, y, noise2(x * 0.8, y * 1.2, 9) > 0.75 and "▓" or "█", kkey(FEATH + math.min(11, floor(lit * 10))))
  end)
  local eyes = { { ftx - 5.8, -1 }, { ftx + 5.8, 1 } }
  for _, ey in ipairs(eyes) do
    local ex, side = ey[1], ey[2]
    local far = clamp(side * -turn)
    local rx = 5.2 * (1 - far * 0.4)
    ell(ex, hcy + 0.3, rx, 3.6, function(x, y, dx, dy, d)
      g_set(x, y, d > 0.7 and "▓" or "█", kkey(FACE + math.min(3, floor((1 - d) * 3) + 1)))
    end)
  end
  for _, ey in ipairs(eyes) do
    local ex, side = ey[1], ey[2]
    local far = clamp(side * -turn)
    local rx = 3.6 * (1 - far * 0.45)
    local ry = 2.1 * (1 - blink)
    if ry < 0.45 then
      g_hline(floor(ex - rx + 0.5), floor(ex + rx + 0.5), floor(hcy + 0.3 + 0.5), "▀", kkey(FEATH + 2))
    else
      ell(ex, hcy + 0.3, rx, ry, function(x, y, dx, dy, d)
        g_set(x, y, "█", kkey(EYE + (d > 0.7 and 2 or (dy < -0.3 and 1 or 0))))
      end)
      local px = ex + turn * 1.2
      ell(px, hcy + 0.3, 1.5 * (1 - far * 0.4), math.max(0.5, 1.0 * (1 - blink)), function(x, y)
        g_set(x, y, "█", kkey(PUPIL))
      end)
      g_set(px - 0.6, hcy - 0.4, "▪", kkey(MOON + 3))
      if blink > 0.2 then
        g_hline(floor(ex - rx + 0.5), floor(ex + rx + 0.5), floor(hcy + 0.3 - ry + 0.5), "▄", kkey(FEATH + 3))
      end
    end
  end
  g_set(ftx, hcy + 2.6, "█", kkey(BEAK + 1))
  g_set(ftx, hcy + 3.6, "▼", kkey(BEAK))
  g_set(ftx - 1, hcy - 2.6, "\\", kkey(FEATH + 1))
  g_set(ftx + 1, hcy - 2.6, "/", kkey(FEATH + 1))

  local lines, clines = {}, {}
  for y = 0, M.rows - 1 do
    local rowc = {}
    for x = 0, M.cols - 1 do rowc[x + 1] = grid_ch[x + y * M.cols] end
    lines[y + 1] = table.concat(rowc)
    local rowk = {}
    for x = 0, M.cols - 1 do rowk[x + 1] = grid_co[x + y * M.cols] end
    clines[y + 1] = table.concat(rowk)
  end
  return lines, clines
end

return M
