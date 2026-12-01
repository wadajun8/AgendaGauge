-- agendagauge.lua (Ubuntu / Conky version)
-- Data: docs/json-spec.md (v3)
-- Same data and display rules as the Windows (Rainmeter) version in ../Skin/.
-- Keep this file ASCII-only. Non-ASCII characters are written as byte escapes.

pcall(require, 'cairo')
pcall(require, 'cairo_xlib')

-- ------------------------------------------------------------------
-- Embedded library: rxi/json.lua v0.1.2 (MIT License, Copyright (c) 2020 rxi)
-- Embedded instead of dofile() so that non-ASCII Windows user paths do not break loading.
-- ------------------------------------------------------------------
local JSON_LIB = (function()
--
-- json.lua
--
-- Copyright (c) 2020 rxi
--
-- Permission is hereby granted, free of charge, to any person obtaining a copy of
-- this software and associated documentation files (the "Software"), to deal in
-- the Software without restriction, including without limitation the rights to
-- use, copy, modify, merge, publish, distribute, sublicense, and/or sell copies
-- of the Software, and to permit persons to whom the Software is furnished to do
-- so, subject to the following conditions:
--
-- The above copyright notice and this permission notice shall be included in all
-- copies or substantial portions of the Software.
--
-- THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
-- IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
-- FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
-- AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
-- LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
-- OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
-- SOFTWARE.
--

local json = { _version = "0.1.2" }

-------------------------------------------------------------------------------
-- Encode
-------------------------------------------------------------------------------

local encode

local escape_char_map = {
  [ "\\" ] = "\\",
  [ "\"" ] = "\"",
  [ "\b" ] = "b",
  [ "\f" ] = "f",
  [ "\n" ] = "n",
  [ "\r" ] = "r",
  [ "\t" ] = "t",
}

local escape_char_map_inv = { [ "/" ] = "/" }
for k, v in pairs(escape_char_map) do
  escape_char_map_inv[v] = k
end


local function escape_char(c)
  return "\\" .. (escape_char_map[c] or string.format("u%04x", c:byte()))
end


local function encode_nil(val)
  return "null"
end


local function encode_table(val, stack)
  local res = {}
  stack = stack or {}

  -- Circular reference?
  if stack[val] then error("circular reference") end

  stack[val] = true

  if rawget(val, 1) ~= nil or next(val) == nil then
    -- Treat as array -- check keys are valid and it is not sparse
    local n = 0
    for k in pairs(val) do
      if type(k) ~= "number" then
        error("invalid table: mixed or invalid key types")
      end
      n = n + 1
    end
    if n ~= #val then
      error("invalid table: sparse array")
    end
    -- Encode
    for i, v in ipairs(val) do
      table.insert(res, encode(v, stack))
    end
    stack[val] = nil
    return "[" .. table.concat(res, ",") .. "]"

  else
    -- Treat as an object
    for k, v in pairs(val) do
      if type(k) ~= "string" then
        error("invalid table: mixed or invalid key types")
      end
      table.insert(res, encode(k, stack) .. ":" .. encode(v, stack))
    end
    stack[val] = nil
    return "{" .. table.concat(res, ",") .. "}"
  end
end


local function encode_string(val)
  return '"' .. val:gsub('[%z\1-\31\\"]', escape_char) .. '"'
end


local function encode_number(val)
  -- Check for NaN, -inf and inf
  if val ~= val or val <= -math.huge or val >= math.huge then
    error("unexpected number value '" .. tostring(val) .. "'")
  end
  return string.format("%.14g", val)
end


local type_func_map = {
  [ "nil"     ] = encode_nil,
  [ "table"   ] = encode_table,
  [ "string"  ] = encode_string,
  [ "number"  ] = encode_number,
  [ "boolean" ] = tostring,
}


encode = function(val, stack)
  local t = type(val)
  local f = type_func_map[t]
  if f then
    return f(val, stack)
  end
  error("unexpected type '" .. t .. "'")
end


function json.encode(val)
  return ( encode(val) )
end


-------------------------------------------------------------------------------
-- Decode
-------------------------------------------------------------------------------

local parse

local function create_set(...)
  local res = {}
  for i = 1, select("#", ...) do
    res[ select(i, ...) ] = true
  end
  return res
end

local space_chars   = create_set(" ", "\t", "\r", "\n")
local delim_chars   = create_set(" ", "\t", "\r", "\n", "]", "}", ",")
local escape_chars  = create_set("\\", "/", '"', "b", "f", "n", "r", "t", "u")
local literals      = create_set("true", "false", "null")

local literal_map = {
  [ "true"  ] = true,
  [ "false" ] = false,
  [ "null"  ] = nil,
}


local function next_char(str, idx, set, negate)
  for i = idx, #str do
    if set[str:sub(i, i)] ~= negate then
      return i
    end
  end
  return #str + 1
end


local function decode_error(str, idx, msg)
  local line_count = 1
  local col_count = 1
  for i = 1, idx - 1 do
    col_count = col_count + 1
    if str:sub(i, i) == "\n" then
      line_count = line_count + 1
      col_count = 1
    end
  end
  error( string.format("%s at line %d col %d", msg, line_count, col_count) )
end


local function codepoint_to_utf8(n)
  -- http://scripts.sil.org/cms/scripts/page.php?site_id=nrsi&id=iws-appendixa
  local f = math.floor
  if n <= 0x7f then
    return string.char(n)
  elseif n <= 0x7ff then
    return string.char(f(n / 64) + 192, n % 64 + 128)
  elseif n <= 0xffff then
    return string.char(f(n / 4096) + 224, f(n % 4096 / 64) + 128, n % 64 + 128)
  elseif n <= 0x10ffff then
    return string.char(f(n / 262144) + 240, f(n % 262144 / 4096) + 128,
                       f(n % 4096 / 64) + 128, n % 64 + 128)
  end
  error( string.format("invalid unicode codepoint '%x'", n) )
end


local function parse_unicode_escape(s)
  local n1 = tonumber( s:sub(1, 4),  16 )
  local n2 = tonumber( s:sub(7, 10), 16 )
   -- Surrogate pair?
  if n2 then
    return codepoint_to_utf8((n1 - 0xd800) * 0x400 + (n2 - 0xdc00) + 0x10000)
  else
    return codepoint_to_utf8(n1)
  end
end


local function parse_string(str, i)
  local res = ""
  local j = i + 1
  local k = j

  while j <= #str do
    local x = str:byte(j)

    if x < 32 then
      decode_error(str, j, "control character in string")

    elseif x == 92 then -- `\`: Escape
      res = res .. str:sub(k, j - 1)
      j = j + 1
      local c = str:sub(j, j)
      if c == "u" then
        local hex = str:match("^[dD][89aAbB]%x%x\\u%x%x%x%x", j + 1)
                 or str:match("^%x%x%x%x", j + 1)
                 or decode_error(str, j - 1, "invalid unicode escape in string")
        res = res .. parse_unicode_escape(hex)
        j = j + #hex
      else
        if not escape_chars[c] then
          decode_error(str, j - 1, "invalid escape char '" .. c .. "' in string")
        end
        res = res .. escape_char_map_inv[c]
      end
      k = j + 1

    elseif x == 34 then -- `"`: End of string
      res = res .. str:sub(k, j - 1)
      return res, j + 1
    end

    j = j + 1
  end

  decode_error(str, i, "expected closing quote for string")
end


local function parse_number(str, i)
  local x = next_char(str, i, delim_chars)
  local s = str:sub(i, x - 1)
  local n = tonumber(s)
  if not n then
    decode_error(str, i, "invalid number '" .. s .. "'")
  end
  return n, x
end


local function parse_literal(str, i)
  local x = next_char(str, i, delim_chars)
  local word = str:sub(i, x - 1)
  if not literals[word] then
    decode_error(str, i, "invalid literal '" .. word .. "'")
  end
  return literal_map[word], x
end


local function parse_array(str, i)
  local res = {}
  local n = 1
  i = i + 1
  while 1 do
    local x
    i = next_char(str, i, space_chars, true)
    -- Empty / end of array?
    if str:sub(i, i) == "]" then
      i = i + 1
      break
    end
    -- Read token
    x, i = parse(str, i)
    res[n] = x
    n = n + 1
    -- Next token
    i = next_char(str, i, space_chars, true)
    local chr = str:sub(i, i)
    i = i + 1
    if chr == "]" then break end
    if chr ~= "," then decode_error(str, i, "expected ']' or ','") end
  end
  return res, i
end


local function parse_object(str, i)
  local res = {}
  i = i + 1
  while 1 do
    local key, val
    i = next_char(str, i, space_chars, true)
    -- Empty / end of object?
    if str:sub(i, i) == "}" then
      i = i + 1
      break
    end
    -- Read key
    if str:sub(i, i) ~= '"' then
      decode_error(str, i, "expected string for key")
    end
    key, i = parse(str, i)
    -- Read ':' delimiter
    i = next_char(str, i, space_chars, true)
    if str:sub(i, i) ~= ":" then
      decode_error(str, i, "expected ':' after key")
    end
    i = next_char(str, i + 1, space_chars, true)
    -- Read value
    val, i = parse(str, i)
    -- Set
    res[key] = val
    -- Next token
    i = next_char(str, i, space_chars, true)
    local chr = str:sub(i, i)
    i = i + 1
    if chr == "}" then break end
    if chr ~= "," then decode_error(str, i, "expected '}' or ','") end
  end
  return res, i
end


local char_func_map = {
  [ '"' ] = parse_string,
  [ "0" ] = parse_number,
  [ "1" ] = parse_number,
  [ "2" ] = parse_number,
  [ "3" ] = parse_number,
  [ "4" ] = parse_number,
  [ "5" ] = parse_number,
  [ "6" ] = parse_number,
  [ "7" ] = parse_number,
  [ "8" ] = parse_number,
  [ "9" ] = parse_number,
  [ "-" ] = parse_number,
  [ "t" ] = parse_literal,
  [ "f" ] = parse_literal,
  [ "n" ] = parse_literal,
  [ "[" ] = parse_array,
  [ "{" ] = parse_object,
}


parse = function(str, idx)
  local chr = str:sub(idx, idx)
  local f = char_func_map[chr]
  if f then
    return f(str, idx)
  end
  decode_error(str, idx, "unexpected character '" .. chr .. "'")
end


function json.decode(str)
  if type(str) ~= "string" then
    error("expected argument of type string, got " .. type(str))
  end
  local res, idx = parse(str, next_char(str, 1, space_chars, true))
  idx = next_char(str, idx, space_chars, true)
  if idx <= #str then
    decode_error(str, idx, "trailing garbage")
  end
  return res
end


return json
end)()

-- ------------------------------------------------------------------
-- Settings: change only the values in agendagauge.conf (AG table)
-- ------------------------------------------------------------------
local HOME = os.getenv('HOME') or ''
local V = {}
local function cfg(name, default)
  local v = AG and AG[name]
  if v == nil then return default end
  return v
end

local CONF_PATH = HOME .. '/.config/conky/agendagauge/agendagauge.conf'
local SECRET_PATH = HOME .. '/.config/agendagauge/secret.conf'
local CACHE_DIR = HOME .. '/.cache/agendagauge'
local CACHE_PATH = CACHE_DIR .. '/cache.json'
local PART_PATH = CACHE_DIR .. '/fetch.part'
local NEW_PATH = CACHE_DIR .. '/fetch.new'
local REFRESH_FLAG = CACHE_DIR .. '/refresh'

local json = JSON_LIB
local feed, feedError = nil, nil
local feedURL = ''
local lastFetch, fetching = -1e9, nil
local initialized = false

-- Characters (UTF-8 byte escapes)
local DOT = ' \194\183 '    -- middle dot
local DASH = '\226\128\147' -- en dash

-- Colors "r,g,b" or "r,g,b,a" (0-255)
local COL = {
  title = '244,244,244', sub = '189,189,189', list = '214,214,214', time = '154,154,154',
  label = '168,168,168', head = '208,208,208', rule = '255,255,255,36', white = '232,232,232', grey = '140,140,140',
  green = '108,192,74', yellow = '242,194,48', red = '229,83,75', blue = '127,200,248',
  track = '255,255,255,38', bg = '12,12,14',
}

-- ------------------------------------------------------------------
-- Time helpers (same as the Windows version)
-- ------------------------------------------------------------------
local function dateKey(t) return os.date('%Y-%m-%d', t) end

local function noonOf(key)
  local y, m, d = key:match('^(%d+)-(%d+)-(%d+)$')
  if not y then return nil end
  return os.time({ year = tonumber(y), month = tonumber(m), day = tonumber(d), hour = 12 })
end

local function dayDiff(fromKey, toKey)
  local a, b = noonOf(fromKey), noonOf(toKey)
  if not a or not b then return nil end
  return math.floor((b - a) / 86400 + 0.5)
end

local WEEK = { 'SUN', 'MON', 'TUE', 'WED', 'THU', 'FRI', 'SAT' }
local function dayLabel(t)
  return os.date('%m.%d ', t) .. WEEK[tonumber(os.date('%w', t)) + 1]
end

local function minutesCeil(secs) return math.ceil(secs / 60) end

local function durationParts(mins)
  if mins < 60 then return tostring(mins), 'min' end
  local h, m = math.floor(mins / 60), mins % 60
  if m == 0 then return h .. 'h', '' end
  return h .. 'h ' .. m .. 'm', ''
end

local function durationText(mins)
  local n, u = durationParts(mins)
  if u ~= '' then return n .. ' ' .. u end
  return n
end

local function countdownColor(mins)
  if mins > V.WindowMin then return COL.white, false end
  if mins > V.WarnMin then return COL.green, true end
  if mins > V.UrgentMin then return COL.yellow, true end
  return COL.red, true
end

local function clamp01(x) if x < 0 then return 0 elseif x > 1 then return 1 end return x end

-- ------------------------------------------------------------------
-- Files and fetching (wget or curl in the background; never blocks Conky)
-- ------------------------------------------------------------------
local function readFile(path)
  local f = io.open(path, 'rb')
  if not f then return nil end
  local s = f:read('*a')
  f:close()
  return s
end

local function exists(path)
  local f = io.open(path, 'rb')
  if f then f:close() return true end
  return false
end

local function shq(s) return "'" .. tostring(s):gsub("'", "'\\''") .. "'" end

local function stripBOM(s)
  if s and s:sub(1, 3) == '\239\187\191' then return s:sub(4) end
  return s
end

local function accept(text)
  text = stripBOM(text or '')
  if text == '' then return false, 'connect' end
  local ok, obj = pcall(json.decode, text)
  if not ok or type(obj) ~= 'table' then return false, 'parse' end
  if obj.error then return false, tostring(obj.error) end
  if obj.version ~= 3 or type(obj.days) ~= 'table' then return false, 'parse' end
  feed = obj
  return true
end

local function loadSecret()
  local s = readFile(SECRET_PATH) or ''
  feedURL = s:match('FEED_URL%s*=%s*(%S+)') or ''
end

local function startFetch(now)
  if feedURL == '' then return end
  if fetching and now - fetching < 90 then return end
  fetching, lastFetch = now, now
  local cmd = string.format(
    "( { curl -fsSL --max-time 30 -o %s %s || wget -q -T 30 -O %s %s; } && mv -f %s %s || rm -f %s ) >/dev/null 2>&1 &",
    shq(PART_PATH), shq(feedURL), shq(PART_PATH), shq(feedURL), shq(PART_PATH), shq(NEW_PATH), shq(PART_PATH))
  os.execute(cmd)
end

local function collectFetch(now)
  if fetching and now - fetching >= 90 then
    fetching = nil
    feedError = 'connect'
  end
  if not exists(NEW_PATH) then return end
  local text = readFile(NEW_PATH)
  os.remove(NEW_PATH)
  fetching = nil
  local ok, err = accept(text)
  if ok then
    feedError = nil
    local f = io.open(CACHE_PATH, 'wb')       -- only a valid feed replaces the cache
    if f then f:write(stripBOM(text)) f:close() end
  else
    feedError = err
  end
end

-- Conky runs the config file and this script in separate Lua states, so read the AG table
-- from agendagauge.conf ourselves (in a sandbox, so the real conky table is not touched).
local function loadSettings()
  local env = setmetatable({ conky = {} }, { __index = _G })
  local chunk
  if setfenv then
    chunk = loadfile(CONF_PATH)
    if chunk then setfenv(chunk, env) end
  else
    chunk = loadfile(CONF_PATH, 't', env)
  end
  if chunk and pcall(chunk) and type(env.AG) == 'table' then AG = env.AG end
end

local function init()
  loadSettings()
  V.Scale = cfg('Scale', 1)
  V.Opacity = cfg('Opacity', 60)
  V.MaxToday = cfg('MaxToday', 4)
  V.MaxTomorrow = cfg('MaxTomorrow', 3)
  V.MaxTasks = cfg('MaxTasks', 5)
  V.MaxAllDay = cfg('MaxAllDay', 2)
  V.TaskDays = math.max(1, cfg('TaskDays', 7))
  V.WindowMin = cfg('WindowMin', 60)
  V.WarnMin = cfg('WarnMin', 30)
  V.UrgentMin = cfg('UrgentMin', 10)
  V.OfflineMin = cfg('OfflineMin', 15)
  V.FetchSeconds = cfg('FetchSeconds', 300)
  V.FontLatin = cfg('FontLatin', 'Ubuntu')
  V.FontJP = cfg('FontJP', 'Noto Sans CJK JP')
  os.execute('mkdir -p ' .. shq(CACHE_DIR))
  loadSecret()
  accept(readFile(CACHE_PATH))
  initialized = true
end

-- ------------------------------------------------------------------
-- Model (same rules as the Windows version)
-- ------------------------------------------------------------------
local function findDay(key)
  if not feed then return nil end
  for _, d in ipairs(feed.days) do
    if d.date == key then return d end
  end
  return nil
end

local function joinAllDay(list)
  if not list or #list == 0 then return nil end
  local names = {}
  for i = 1, math.min(#list, V.MaxAllDay) do names[#names + 1] = list[i].title end
  local s = table.concat(names, DOT)
  if #list > V.MaxAllDay then s = s .. '  +' .. (#list - V.MaxAllDay) end
  return s
end

local function eventTime(ev)
  if ev.continued then return '~' .. (ev['end'] or '') end
  return ev.start or ''
end

local function subLine(ev)
  local s = (ev.start or '') .. DASH .. (ev['end'] or '')
  if ev.location and ev.location ~= '' then s = s .. DOT .. ev.location end
  return s
end

function BuildModel(now)
  local m = { now = now, todayKey = dateKey(now) }
  local tomorrowT = noonOf(m.todayKey) + 86400
  m.tomorrowKey = dateKey(tomorrowT)
  m.todayLabel = 'TODAY  ' .. dayLabel(now)
  m.tomorrowLabel = 'TOMORROW  ' .. dayLabel(tomorrowT)
  local today, tomorrow = findDay(m.todayKey), findDay(m.tomorrowKey)

  m.setup = feedURL == ''
  m.noData = feed == nil
  if feed and feed.generated_epoch and (now - feed.generated_epoch) >= V.OfflineMin * 60 then
    m.offline = 'OFFLINE' .. DOT .. os.date('%H:%M', feed.generated_epoch)
  end

  local ongoing, upcoming = {}, {}
  for i, ev in ipairs(today and today.events or {}) do
    local s, e = tonumber(ev.start_epoch), tonumber(ev.end_epoch)
    if s and e then
      if s <= now and now < e then
        ongoing[#ongoing + 1] = { ev = ev, i = i }
      elseif s > now then
        upcoming[#upcoming + 1] = ev
      end
    end
  end
  table.sort(ongoing, function(a, b)
    local ea, eb = tonumber(a.ev.end_epoch), tonumber(b.ev.end_epoch)
    if ea ~= eb then return ea < eb end
    return a.i < b.i
  end)

  local hero
  if ongoing[1] then
    local ev = ongoing[1].ev
    local s, e = tonumber(ev.start_epoch), tonumber(ev.end_epoch)
    local secs = e - now
    local n, u = durationParts(minutesCeil(secs))
    hero = { kind = 'now', prefix = 'ENDS IN', num = n, unit = u, color = COL.blue,
      title = ev.title, sub = subLine(ev), remain = clamp01(secs / math.max(1, e - s)) }
  elseif upcoming[1] then
    local ev = upcoming[1]
    local secs = tonumber(ev.start_epoch) - now
    local mins = minutesCeil(secs)
    local color, active = countdownColor(mins)
    hero = { kind = 'next', title = ev.title, sub = subLine(ev), color = color,
      bold = mins <= V.UrgentMin, fill = active and clamp01(1 - secs / (V.WindowMin * 60)) or 0 }
    if secs <= 60 then
      hero.prefix, hero.num, hero.unit = '', 'STARTING', ''
    else
      hero.prefix = 'IN'
      hero.num, hero.unit = durationParts(mins)
    end
  else
    hero = { kind = 'clear' }
  end
  m.hero = hero
  m.status = (hero.kind == 'clear') and nil or hero.color

  local rows = {}
  for k = 2, #ongoing do
    local ev = ongoing[k].ev
    local s, e = tonumber(ev.start_epoch), tonumber(ev.end_epoch)
    local secs = e - now
    rows[#rows + 1] = { kind = 'overlap', tag = 'NOW', left = ev.title, right = durationText(minutesCeil(secs)),
      rightColor = COL.blue, sub = subLine(ev), bar = { from = 1 - clamp01(secs / math.max(1, e - s)), to = 1, color = COL.blue } }
  end
  local firstUpcoming = (hero.kind == 'next') and 2 or 1
  for k = firstUpcoming, #upcoming do
    local ev = upcoming[k]
    local row = { kind = 'event', time = eventTime(ev), left = ev.title }
    if hero.kind == 'now' and k == firstUpcoming then
      local secs = tonumber(ev.start_epoch) - now
      local mins = minutesCeil(secs)
      local color, active = countdownColor(mins)
      row.kind = 'next'
      row.right = (secs <= 60) and 'STARTING' or ('IN ' .. durationText(mins))
      row.rightColor = active and color or COL.label
      row.bar = { from = 0, to = active and clamp01(1 - secs / (V.WindowMin * 60)) or 0, color = color }
    end
    rows[#rows + 1] = row
  end
  m.todayRows, m.todayMore = {}, 0
  for k, r in ipairs(rows) do
    if k <= V.MaxToday then m.todayRows[#m.todayRows + 1] = r else m.todayMore = m.todayMore + 1 end
  end
  m.todayAllDay = joinAllDay(today and today.all_day)

  m.tomorrowAllDay = joinAllDay(tomorrow and tomorrow.all_day)
  m.tomorrowRows, m.tomorrowMore = {}, 0
  for k, ev in ipairs(tomorrow and tomorrow.events or {}) do
    if k <= V.MaxTomorrow then
      m.tomorrowRows[#m.tomorrowRows + 1] = { kind = 'event', time = eventTime(ev), left = ev.title }
    else
      m.tomorrowMore = m.tomorrowMore + 1
    end
  end

  local picked, others = {}, 0
  for i, t in ipairs(feed and feed.tasks or {}) do
    local diff = (t.due and t.due ~= '') and dayDiff(t.due, m.todayKey) or nil
    if diff and diff > -V.TaskDays then
      picked[#picked + 1] = { t = t, diff = diff, i = i }
    else
      others = others + 1
    end
  end
  table.sort(picked, function(a, b)
    if a.diff ~= b.diff then return a.diff > b.diff end
    return a.i < b.i
  end)
  m.taskRows, m.taskMore = {}, others
  for k, p in ipairs(picked) do
    if k <= V.MaxTasks then
      local label, color
      if p.diff > 0 then label, color = p.diff .. 'D OVERDUE', COL.red
      elseif p.diff == 0 then label, color = 'TODAY', COL.label
      elseif p.diff == -1 then label, color = 'TOMORROW', COL.label
      else label, color = WEEK[tonumber(os.date('%w', noonOf(p.t.due))) + 1], COL.label end
      m.taskRows[#m.taskRows + 1] = { kind = 'task', left = p.t.title, right = label, rightColor = color }
    else
      m.taskMore = m.taskMore + 1
    end
  end
  return m
end

-- ------------------------------------------------------------------
-- Drawing with Cairo
-- ------------------------------------------------------------------
local cr
local function px(v) return v * V.Scale end

local function rgba(spec)
  local r, g, b, a = spec:match('^(%d+),(%d+),(%d+),?(%d*)$')
  a = (a ~= '' and tonumber(a) or 255)
  return tonumber(r) / 255, tonumber(g) / 255, tonumber(b) / 255, a / 255
end

local function setColor(spec, alphaOverride)
  local r, g, b, a = rgba(spec)
  cairo_set_source_rgba(cr, r, g, b, alphaOverride or a)
end

local UTF8CHAR = '[%z\1-\127\194-\244][\128-\191]*'
local function isAscii(s) return not s:find('[\128-\255]') end

local function setFont(s, size, bold)
  local face = isAscii(s) and V.FontLatin or V.FontJP
  cairo_select_font_face(cr, face, CAIRO_FONT_SLANT_NORMAL, bold and CAIRO_FONT_WEIGHT_BOLD or CAIRO_FONT_WEIGHT_NORMAL)
  cairo_set_font_size(cr, px(size))
end

local extents
local function advance(s)
  if not extents then
    extents = cairo_text_extents_t:create()
    if tolua and tolua.takeownership then tolua.takeownership(extents) end
  end
  cairo_text_extents(cr, s, extents)
  return extents.x_advance
end

-- UTF-8 aware: remove the last character
local function dropLast(s)
  local i = #s
  while i > 1 and s:byte(i) >= 128 and s:byte(i) < 192 do i = i - 1 end
  return s:sub(1, i - 1)
end

-- Draw text with its top-left at (x, y). spacing = extra px between letters (ASCII labels only).
-- maxW: shorten with an ellipsis to fit. align 'right': x is the right edge. Returns drawn width.
local function draw(s, x, y, size, color, opts)
  opts = opts or {}
  if s == nil then return 0 end
  s = tostring(s)
  if s == '' then return 0 end
  setFont(s, size, opts.bold)
  local spacing = opts.spacing and px(opts.spacing) or 0
  local function width(str)
    if spacing == 0 then return advance(str) end
    local w = 0
    for ch in str:gmatch(UTF8CHAR) do w = w + advance(ch) + spacing end
    return w - spacing
  end
  if opts.maxW and width(s) > opts.maxW then
    local ell = '\226\128\166'
    local t = s
    while #t > 0 and width(t .. ell) > opts.maxW do t = dropLast(t) end
    s = t .. ell
    if spacing ~= 0 then spacing = 0 end
    setFont(s, size, opts.bold)
  end
  local w = width(s)
  if opts.align == 'right' then x = x - w end
  local base = y + px(size) * 0.92
  setColor(color)
  if spacing == 0 then
    cairo_move_to(cr, x, base)
    cairo_show_text(cr, s)
  else
    local cx = x
    for ch in s:gmatch(UTF8CHAR) do
      cairo_move_to(cr, cx, base)
      cairo_show_text(cr, ch)
      cx = cx + advance(ch) + spacing
    end
  end
  return w
end

local function caps(s, x, y, size, color, opts)
  opts = opts or {}
  opts.spacing = 1.5
  return draw(s, x, y, size, color, opts)
end

local function roundRect(x, y, w, h, r)
  cairo_new_path(cr)
  cairo_arc(cr, x + w - r, y + r, r, -math.pi / 2, 0)
  cairo_arc(cr, x + w - r, y + h - r, r, 0, math.pi / 2)
  cairo_arc(cr, x + r, y + h - r, r, math.pi / 2, math.pi)
  cairo_arc(cr, x + r, y + r, r, math.pi, 3 * math.pi / 2)
  cairo_close_path(cr)
end

local function bar(x, y, w, h, from, to, color)
  roundRect(x, y, w, h, h / 2)
  setColor(COL.track)
  cairo_fill(cr)
  local fx, fw = w * from, w * (to - from)
  if fw >= 1 then
    roundRect(x + fx, y, fw, h, math.min(h / 2, fw / 2))
    setColor(color)
    cairo_fill(cr)
  end
end

local function rule(x, y, w)
  cairo_rectangle(cr, x, y, w, 1)
  setColor(COL.rule)
  cairo_fill(cr)
end

-- layout (in px; same numbers as the Windows version)
local L = {}
local function layout()
  L.W = px(240); L.padL = px(21); L.padR = px(18); L.padT = px(16); L.padB = px(16)
  L.CW = L.W - L.padL - L.padR
  L.right = L.padL + L.CW
  L.hdrH = px(19); L.rowH = px(20); L.subH = px(16); L.thin = math.max(1, px(2))
  L.heroNumH = px(50); L.heroTitleH = px(22); L.heroSubH = px(18); L.heroBar = px(6)
  L.radius = px(10); L.status = math.max(2, px(3))
end

local function drawRow(row, y)
  local rightW = 0
  if row.right then
    rightW = caps(row.right, L.right, y + px(3), 11, row.rightColor or COL.label, { align = 'right' }) + px(10)
  end
  local x = L.padL
  if row.kind == 'more' then
    draw(row.left, x, y + px(1), 12, COL.label)
  else
    if row.time then
      x = x + draw(row.time, x, y, 13, COL.time) + px(8)
    elseif row.tag then
      x = x + caps(row.tag, x, y + px(2), 11, COL.blue) + px(8)
    end
    draw(row.left, x, y, 13, COL.list, { bold = row.kind == 'overlap', maxW = L.right - rightW - x })
  end
  y = y + L.rowH
  if row.sub then
    draw(row.sub, L.padL, y, 11, COL.sub, { maxW = L.CW })
    y = y + L.subH
  end
  if row.bar then
    bar(L.padL, y + px(2), L.CW, L.thin, row.bar.from, row.bar.to, row.bar.color)
    y = y + px(2) + L.thin + px(6)
  else
    y = y + px(2)
  end
  return y
end

local function drawList(rows, more, y)
  for _, r in ipairs(rows) do y = drawRow(r, y) end
  if more and more > 0 then y = drawRow({ kind = 'more', left = '+' .. more .. ' more' }, y) end
  return y
end

local function drawAllDay(str, y)
  if not str then return y end
  local w = caps('ALL DAY', L.padL, y + px(2), 11, COL.label)
  draw(str, L.padL + w + px(8), y, 12, COL.sub, { maxW = L.CW - w - px(8) })
  return y + L.rowH + px(2)
end

-- Draws everything. "measure" pass computes height first so the background can be drawn behind.
local function drawWidget(m, now, measureOnly)
  local y = L.padT
  if not measureOnly then
    if m.offline then
      local ow = caps(m.offline, L.right, y + px(2), 11, COL.yellow, { align = 'right' })
      -- while OFFLINE is shown, show only date and time (no letter spacing) so both fit
      draw(os.date('%m.%d %H:%M', now), L.padL, y, 13, COL.head, { maxW = L.CW - ow - px(8) })
    else
      caps(m.todayLabel .. '  ' .. os.date('%H:%M', now), L.padL, y, 13, COL.head, { maxW = L.CW })
    end
  end
  y = y + L.hdrH + px(6)

  local h = m.hero
  if h.kind == 'clear' then
    local title, sub = 'All clear', 'No more events today'
    if m.setup then title, sub = 'Setup needed', 'secret.conf not found'
    elseif m.noData then
      title = 'No data yet'
      sub = (feedError == 'unauthorized') and 'Token mismatch' or 'Waiting for first update'
    end
    if not measureOnly then
      draw(title, L.padL, y + px(4), 22, COL.white, { bold = true })
      draw(sub, L.padL, y + px(36), 12, COL.grey)
    end
    y = y + px(62)
  else
    local base = y + L.heroNumH
    local isWord = (h.num == 'STARTING')
    local isLong = (not isWord) and h.num:find('h') ~= nil
    local numSize = isWord and 30 or (isLong and 34 or 44)
    if not measureOnly then
      local x = L.padL
      if h.kind == 'now' then
        caps('NOW', x, y - px(2), 11, h.color)
      end
      if h.prefix ~= '' then
        x = x + caps(h.prefix, x, base - px(8) - px(11), 11, h.color) + px(6)
      end
      x = x + draw(h.num, x, base - px(numSize) * 1.05, numSize, h.color, { bold = h.bold or isWord }) + px(5)
      if h.unit ~= '' then draw(h.unit, x, base - px(7) - px(13), 13, h.color) end
      draw(h.title or '', L.padL, base + px(4), 16, COL.title, { bold = true, maxW = L.CW })
      draw(h.sub or '', L.padL, base + px(4) + L.heroTitleH, 12, COL.sub, { maxW = L.CW })
    end
    local barY = base + px(4) + L.heroTitleH + L.heroSubH + px(5)
    if not measureOnly then
      if h.kind == 'now' then
        bar(L.padL, barY, L.CW, L.heroBar, 1 - h.remain, 1, h.color)
      else
        bar(L.padL, barY, L.CW, L.heroBar, 0, h.fill or 0, h.color)
      end
    end
    y = barY + L.heroBar + px(10)
  end

  if measureOnly then
    -- rows have fixed heights, so count them without drawing
    local function listH(rows, more)
      local hgt = 0
      for _, r in ipairs(rows) do
        hgt = hgt + L.rowH + (r.sub and L.subH or 0) + (r.bar and (px(2) + L.thin + px(6)) or px(2))
      end
      if more and more > 0 then hgt = hgt + L.rowH + px(2) end
      return hgt
    end
    if m.todayAllDay then y = y + L.rowH + px(2) end
    y = y + listH(m.todayRows, m.todayMore)
    y = y + px(15) + L.hdrH + px(4)
    if m.tomorrowAllDay then y = y + L.rowH + px(2) end
    y = y + listH(m.tomorrowRows, m.tomorrowMore)
    y = y + px(15) + L.hdrH + px(4)
    local tr = m.taskRows
    if #tr == 0 and m.taskMore == 0 then tr = { { kind = 'more' } } end
    y = y + listH(tr, m.taskMore)
    return y + L.padB - px(2)
  end

  y = drawAllDay(m.todayAllDay, y)
  y = drawList(m.todayRows, m.todayMore, y)

  y = y + px(6); rule(L.padL, y, L.CW); y = y + px(9)
  caps(m.tomorrowLabel, L.padL, y, 13, COL.head, { maxW = L.CW })
  y = y + L.hdrH + px(4)
  y = drawAllDay(m.tomorrowAllDay, y)
  y = drawList(m.tomorrowRows, m.tomorrowMore, y)

  y = y + px(6); rule(L.padL, y, L.CW); y = y + px(9)
  caps('TASKS', L.padL, y, 13, COL.head)
  y = y + L.hdrH + px(4)
  local tr = m.taskRows
  if #tr == 0 and m.taskMore == 0 then tr = { { kind = 'more', left = 'No tasks due' } } end
  y = drawList(tr, m.taskMore, y)
  return y + L.padB - px(2)
end

local function drawBackground(H, status)
  local a = clamp01(V.Opacity / 100)
  roundRect(0, 0, L.W, H, L.radius)
  setColor(COL.bg, a)
  cairo_fill(cr)
  if status then
    cairo_save(cr)
    roundRect(0, 0, L.W, H, L.radius)
    cairo_clip(cr)
    cairo_rectangle(cr, 0, 0, L.status, H)
    setColor(status)
    cairo_fill(cr)
    cairo_restore(cr)
  end
end

-- ------------------------------------------------------------------
-- Conky entry point (lua_draw_hook_pre = 'agenda_main')
-- ------------------------------------------------------------------
function AgendaFrame(context, now)
  cr = context
  if not initialized then init() end
  layout()
  if exists(REFRESH_FLAG) then
    os.remove(REFRESH_FLAG)
    loadSecret()
    fetching = nil
    startFetch(now)
  end
  collectFetch(now)
  if now - lastFetch >= V.FetchSeconds then startFetch(now) end
  local okModel, m = pcall(BuildModel, now)
  if not okModel then
    -- broken data: forget it and show "No data yet" instead of a blank widget
    print('agendagauge: ' .. tostring(m))
    feed = nil
    m = BuildModel(now)
  end
  local H = drawWidget(m, now, true)
  drawBackground(H, m.status)
  drawWidget(m, now, false)
end

local warned = false
function conky_agenda_main()
  if conky_window == nil then return end
  if not cairo_xlib_surface_create then
    if not warned then print('agendagauge: Cairo is not available. Install the package conky-all.') end
    warned = true
    return
  end
  local cs = cairo_xlib_surface_create(conky_window.display, conky_window.drawable,
    conky_window.visual, conky_window.width, conky_window.height)
  local context = cairo_create(cs)
  local ok, err = pcall(AgendaFrame, context, os.time())
  if not ok then print('agendagauge: ' .. tostring(err)) end
  cairo_destroy(context)
  cairo_surface_destroy(cs)
  extents = nil
end
