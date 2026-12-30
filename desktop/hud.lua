-- Floating neon HUD for Conky. Colors come from the active Omarchy theme.
require 'cairo'

local HOME = os.getenv("HOME")
local FONT = "JetBrainsMono Nerd Font"
local GPU_FILE = (os.getenv("XDG_RUNTIME_DIR") or "/tmp") .. "/conky-gpu"
local CX, CY, W = 200, 195, 400
local SAMPLES = 50

local C, tick = {}, 0
local cores, last_cpu = {}, {}
local net = { down = {}, up = {} }
local ext

---------------------------------------------------------------- data
local function read(path)
  local f = io.open(path)
  if not f then return "" end
  local s = f:read("*a") or ""
  f:close()
  return s
end

local function load_theme()
  local t = {}
  for line in read(HOME .. "/.local/state/omarchy/current/theme/colors.toml"):gmatch("[^\n]+") do
    local k, r, g, b = line:match('^%s*([%w_]+)%s*=%s*"#(%x%x)(%x%x)(%x%x)')
    if k then t[k] = { tonumber(r, 16) / 255, tonumber(g, 16) / 255, tonumber(b, 16) / 255 } end
  end
  C.bg     = t.background or { 0.03, 0.08, 0.11 }
  C.fg     = t.foreground or { 0.83, 0.92, 0.94 }
  C.bright = t.bright_foreground or t.bright_fg or t.color15 or C.fg
  C.dim    = t.dark_foreground or t.dark_fg or t.color8 or { 0.45, 0.6, 0.65 }
  C.a      = t.accent or { 1, 0.24, 0.65 }
  C.b      = t.cyan or t.color6 or { 0.12, 0.88, 0.9 }
  C.c      = t.blue or t.color4 or C.b
  C.d      = t.yellow or t.color3 or C.a
end

local function sample_cpu()
  for id, rest in read("/proc/stat"):gmatch("cpu(%d*) +([^\n]+)") do
    local total, idle, i = 0, 0, 0
    for v in rest:gmatch("%d+") do
      i = i + 1
      if i <= 8 then total = total + v end
      if i == 4 or i == 5 then idle = idle + v end
    end
    local key = id == "" and 0 or tonumber(id) + 1
    local prev = last_cpu[key]
    if prev and total > prev[1] then
      cores[key] = 1 - (idle - prev[2]) / (total - prev[1])
    end
    last_cpu[key] = { total, idle }
  end
end

local function sample_net()
  local iface = read("/proc/net/route"):match("\n(%S+)\t00000000\t")
  local now = { 0, 0 }
  if iface then
    local base = "/sys/class/net/" .. iface .. "/statistics/"
    local rx, tx = tonumber(read(base .. "rx_bytes")) or 0, tonumber(read(base .. "tx_bytes")) or 0
    local t = os.time()
    if net.iface == iface and t > net.t then
      now = { math.max(0, rx - net.rx) / (t - net.t), math.max(0, tx - net.tx) / (t - net.t) }
    end
    net.iface, net.rx, net.tx, net.t = iface, rx, tx, t
  end
  for i, k in ipairs({ "down", "up" }) do
    table.insert(net[k], now[i])
    if #net[k] > SAMPLES then table.remove(net[k], 1) end
  end
end

local function mem()
  local s = read("/proc/meminfo")
  local total, avail = s:match("MemTotal:%s+(%d+)"), s:match("MemAvailable:%s+(%d+)")
  return total and 1 - avail / total or 0
end

local function num(text) return tonumber(conky_parse(text)) or 0 end

local function human(v)
  if v >= 1048576 then return string.format("%.1f MB/s", v / 1048576) end
  return string.format("%.0f KB/s", v / 1024)
end

---------------------------------------------------------------- drawing
local function rgba(cr, c, a) cairo_set_source_rgba(cr, c[1], c[2], c[3], a or 1) end

local function mix(x, y, t)
  return { x[1] + (y[1] - x[1]) * t, x[2] + (y[2] - x[2]) * t, x[3] + (y[3] - x[3]) * t }
end

-- align: 0 left, 0.5 center, 1 right
local function text(cr, s, x, y, size, c, align, bold, alpha)
  cairo_select_font_face(cr, FONT, CAIRO_FONT_SLANT_NORMAL,
    bold and CAIRO_FONT_WEIGHT_BOLD or CAIRO_FONT_WEIGHT_NORMAL)
  cairo_set_font_size(cr, size)
  cairo_text_extents(cr, s, ext)
  x = x - ext.x_advance * (align or 0)
  rgba(cr, C.bg, 0.8)
  cairo_move_to(cr, x + 1, y + 1)
  cairo_show_text(cr, s)
  rgba(cr, c, alpha)
  cairo_move_to(cr, x, y)
  cairo_show_text(cr, s)
end

local function halo(cr, x, y, r, sy, alpha)
  cairo_save(cr)
  cairo_translate(cr, x, y)
  cairo_scale(cr, 1, sy)
  local p = cairo_pattern_create_radial(0, 0, 0, 0, 0, r)
  cairo_pattern_add_color_stop_rgba(p, 0, C.bg[1], C.bg[2], C.bg[3], alpha)
  cairo_pattern_add_color_stop_rgba(p, 0.6, C.bg[1], C.bg[2], C.bg[3], alpha * 0.75)
  cairo_pattern_add_color_stop_rgba(p, 1, C.bg[1], C.bg[2], C.bg[3], 0)
  cairo_set_source(cr, p)
  cairo_arc(cr, 0, 0, r, 0, 2 * math.pi)
  cairo_fill(cr)
  cairo_pattern_destroy(p)
  cairo_restore(cr)
end

local function ring(cr, r, v, c, label)
  local a0, sweep = -math.pi / 2, 1.5 * math.pi
  v = math.max(0.004, math.min(1, v))
  local a1 = a0 + sweep * v
  cairo_set_line_cap(cr, CAIRO_LINE_CAP_ROUND)
  cairo_set_line_width(cr, 5)
  rgba(cr, c, 0.13)
  cairo_arc(cr, CX, CY, r, a0, a0 + sweep)
  cairo_stroke(cr)
  for _, g in ipairs({ { 15, 0.10 }, { 10, 0.18 }, { 5, 1 } }) do
    cairo_set_line_width(cr, g[1])
    rgba(cr, c, g[2])
    cairo_arc(cr, CX, CY, r, a0, a1)
    cairo_stroke(cr)
  end
  rgba(cr, C.bright)
  cairo_arc(cr, CX + r * math.cos(a1), CY + r * math.sin(a1), 2.6, 0, 2 * math.pi)
  cairo_fill(cr)
  text(cr, label, CX - 12, CY - r + 4, 10.5, c, 1, true)
end

local function dial(cr, now)
  halo(cr, CX, CY, 195, 1, 0.85)
  cairo_set_line_cap(cr, CAIRO_LINE_CAP_ROUND)
  local sec = now.sec % 60
  for i = 0, 59 do
    local a = i / 60 * 2 * math.pi - math.pi / 2
    local r0 = i % 5 == 0 and 168 or 172
    cairo_set_line_width(cr, i == sec and 3 or 1.6)
    if i == sec then rgba(cr, C.bright)
    elseif i < sec then rgba(cr, C.a, 0.35 + 0.6 * i / math.max(sec, 1))
    else rgba(cr, C.dim, 0.35) end
    cairo_move_to(cr, CX + r0 * math.cos(a), CY + r0 * math.sin(a))
    cairo_line_to(cr, CX + 178 * math.cos(a), CY + 178 * math.sin(a))
    cairo_stroke(cr)
  end

  local gpu, gpu_temp = read(GPU_FILE):match("(%d+), (%d+)")
  gpu = (tonumber(gpu) or 0) / 100
  local cpu, ram, disk = cores[0] or 0, mem(), num("${fs_used_perc /}") / 100
  local function pct(name, v) return string.format("%s %2.0f%%", name, v * 100) end
  ring(cr, 152, cpu, C.a, pct("CPU", cpu))
  ring(cr, 137, gpu, C.b, pct("GPU", gpu))
  ring(cr, 122, ram, C.c, pct("RAM", ram))
  ring(cr, 107, disk, C.d, pct("DISK", disk))

  text(cr, os.date("%H:%M"), CX, CY + 16, 54, C.bright, 0.5, true)
  text(cr, os.date("%a %d %b"):upper(), CX, CY + 40, 14, C.a, 0.5, true)
  text(cr, string.format("CPU %d°  GPU %s°", num("${hwmon k10temp temp 1}"), gpu_temp or "--"),
    CX, CY + 62, 10.5, C.dim, 0.5)
end

local function core_bars(cr, y, h)
  local n = #cores
  if n == 0 then return end
  local step = 320 / n
  local w = math.min(step * 0.5, 10)
  cairo_set_line_cap(cr, CAIRO_LINE_CAP_ROUND)
  for i = 1, n do
    local v = math.max(0, math.min(1, cores[i] or 0))
    local x = (W - 320) / 2 + step * (i - 0.5)
    local c = mix(C.b, C.a, (i - 1) / math.max(n - 1, 1))
    local len = 1 + v * (h / 2 - 1)
    for _, g in ipairs({ { w + 6, 0.12 }, { w, 0.95 } }) do
      cairo_set_line_width(cr, g[1])
      rgba(cr, c, g[2])
      cairo_move_to(cr, x, y - len)
      cairo_line_to(cr, x, y + len)
      cairo_stroke(cr)
    end
  end
end

-- One side of the network wave; dir is -1 (above the line) or 1 (below).
local function wave(cr, data, y, h, dir, c, peak)
  local x0, dx = 40, 320 / (SAMPLES - 1)
  local off = SAMPLES - #data
  local function px(i) return x0 + (off + i - 1) * dx end
  local function py(i) return y + dir * (2 + (h - 2) * math.sqrt(data[i] / peak)) end
  local function trace()
    cairo_move_to(cr, px(1), py(1))
    for i = 2, #data do
      local mx = (px(i - 1) + px(i)) / 2
      cairo_curve_to(cr, mx, py(i - 1), mx, py(i), px(i), py(i))
    end
  end
  local function paint(alpha)
    local p = cairo_pattern_create_linear(x0, 0, x0 + 320, 0)
    cairo_pattern_add_color_stop_rgba(p, 0, c[1], c[2], c[3], 0)
    cairo_pattern_add_color_stop_rgba(p, 0.5, c[1], c[2], c[3], alpha * 0.8)
    cairo_pattern_add_color_stop_rgba(p, 1, c[1], c[2], c[3], alpha)
    cairo_set_source(cr, p)
    return p
  end
  if #data < 2 then return end
  trace()
  cairo_line_to(cr, px(#data), y)
  cairo_line_to(cr, px(1), y)
  cairo_close_path(cr)
  local p = paint(0.22)
  cairo_fill(cr)
  cairo_pattern_destroy(p)
  for _, g in ipairs({ { 6, 0.15 }, { 1.8, 1 } }) do
    trace()
    cairo_set_line_width(cr, g[1])
    p = paint(g[2])
    cairo_stroke(cr)
    cairo_pattern_destroy(p)
  end
end

local function draw(cr)
  local now = os.date("*t")
  halo(cr, CX, 500, 198, 0.62, 0.7)
  dial(cr, now)

  core_bars(cr, 430, 50)

  local peak = 50 * 1024 -- quiet traffic stays small instead of filling the graph
  for _, k in ipairs({ "down", "up" }) do
    for _, v in ipairs(net[k]) do peak = math.max(peak, v) end
  end
  wave(cr, net.down, 522, 34, -1, C.b, peak)
  wave(cr, net.up, 522, 34, 1, C.a, peak)
  text(cr, "↓ " .. human(net.down[#net.down] or 0), 40, 580, 11.5, C.b, 0, true)
  text(cr, "↑ " .. human(net.up[#net.up] or 0), 360, 580, 11.5, C.a, 1, true)
  text(cr, "up " .. conky_parse("${uptime_short}"), CX, 604, 10.5, C.dim, 0.5)
end

function conky_hud()
  if not conky_window then return end
  if tick % 5 == 0 then
    load_theme()
    -- In the background, so a slow nvidia-smi never stalls the display.
    os.execute("(nvidia-smi --query-gpu=utilization.gpu,temperature.gpu --format=csv,noheader,nounits > '"
      .. GPU_FILE .. ".new' 2>/dev/null && mv '" .. GPU_FILE .. ".new' '" .. GPU_FILE .. "') &")
  end
  tick = tick + 1
  sample_cpu()
  sample_net()

  ext = ext or cairo_text_extents_t:create()
  local cr = cairo_create(conky_surface())
  local ok, err = pcall(draw, cr)
  cairo_destroy(cr)
  if not ok then io.stderr:write("hud: " .. tostring(err) .. "\n") end
end
