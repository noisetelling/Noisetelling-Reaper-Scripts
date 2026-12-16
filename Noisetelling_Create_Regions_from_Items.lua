-- @description Create regions from selected items (named by active take, with tail)
-- @version 1.0
-- @about Creates one region per selected item, named after its active take.
--        Each region ends TAIL seconds after the item does. No UI.

---------------------------------------------------------------
-- SETTINGS
---------------------------------------------------------------
local TAIL            = 0.5   -- seconds added after the end of each item
local STRIP_EXTENSION = true  -- true: "Kick_01.wav" -> "Kick_01"
local FALLBACK_NAME   = "Untitled"  -- used when an item has no name at all
---------------------------------------------------------------

local r = reaper

-- Only these are stripped, so names such as "Boom_v1.2" stay intact
local EXTENSIONS = {
  wav = true, wave = true, aif = true, aiff = true, flac = true, mp3 = true,
  ogg = true, opus = true, m4a = true, wv = true, w64 = true, rf64 = true,
  bwf = true, caf = true, mid = true, midi = true, mp4 = true, mov = true,
}

local function strip_extension(name)
  local base, ext = name:match("^(.+)%.(%w+)$")
  if base and EXTENSIONS[ext:lower()] then return base end
  return name
end

local function get_item_name(item)
  local name = ""
  local take = r.GetActiveTake(item)
  if take then
    name = r.GetTakeName(take) or ""
  else
    -- Empty items have no take, so use the first line of their notes
    local _, notes = r.GetSetMediaItemInfo_String(item, "P_NOTES", "", false)
    name = (notes or ""):match("[^\r\n]+") or ""
  end
  if STRIP_EXTENSION then name = strip_extension(name) end
  if name == "" then name = FALLBACK_NAME end
  return name
end

local function main()
  local count = r.CountSelectedMediaItems(0)
  if count == 0 then
    r.defer(function() end) -- nothing selected: exit without an undo point
    return
  end

  local items = {}
  for i = 0, count - 1 do
    local item = r.GetSelectedMediaItem(0, i)
    local pos  = r.GetMediaItemInfo_Value(item, "D_POSITION")
    local len  = r.GetMediaItemInfo_Value(item, "D_LENGTH")
    items[#items + 1] = {
      pos = pos, fin = pos + len + TAIL, name = get_item_name(item), order = i,
    }
  end

  -- Number regions in timeline order (REAPER lists items track by track)
  table.sort(items, function(a, b)
    if a.pos ~= b.pos then return a.pos < b.pos end
    return a.order < b.order
  end)

  r.Undo_BeginBlock()
  r.PreventUIRefresh(1)
  for _, it in ipairs(items) do
    r.AddProjectMarker2(0, true, it.pos, it.fin, it.name, -1, 0)
  end
  r.PreventUIRefresh(-1)
  r.UpdateArrange()
  r.Undo_EndBlock("Create regions from selected items (with tail)", -1)
end

main()
