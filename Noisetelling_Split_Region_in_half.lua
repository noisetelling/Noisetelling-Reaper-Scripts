-- @description Split selected region(s) in half
-- @version 1.0
-- @about
--   Splits the target region(s) exactly at their midpoint.
--   Target regions, in priority order:
--     1. Regions selected in the Region/Marker Manager (needs js_ReaScriptAPI)
--     2. The region under the edit cursor (or play cursor while playing)
--   The first half keeps the original region number; the second half is a new
--   region with the same color (and, optionally, the same render matrix routing).

------------------------------------------------------------------------
-- USER CONFIG
------------------------------------------------------------------------
local FIRST_SUFFIX       = "_A"   -- appended to the first half's name ("" = keep name)
local SECOND_SUFFIX      = "_B"   -- appended to the second half's name
local COPY_RENDER_MATRIX = true   -- copy region render matrix tracks to the new region
local SPLIT_ITEMS        = false  -- also split media items crossing the midpoint
------------------------------------------------------------------------

local proj = 0

local function Msg(s)
  reaper.ShowMessageBox(s, "Split region in half", 0)
end

-- Find a region by its displayed number (markrgnindexnumber)
local function GetRegionByNumber(num)
  local i = 0
  while true do
    local retval, isrgn, pos, rgnend, name, idx, color = reaper.EnumProjectMarkers3(proj, i)
    if retval == 0 then break end
    if isrgn and idx == num then
      return { pos = pos, rgnend = rgnend, name = name, num = idx, color = color }
    end
    i = i + 1
  end
end

-- Region numbers selected in the Region/Marker Manager (requires js_ReaScriptAPI)
local function GetManagerSelectedRegionNumbers()
  local nums = {}
  if not reaper.JS_Window_Find then return nums end

  local title = reaper.JS_Localize
    and reaper.JS_Localize("Region/Marker Manager", "common")
    or "Region/Marker Manager"
  local hwnd = reaper.JS_Window_Find(title, true)
  if not hwnd then return nums end

  local lv = reaper.JS_Window_FindChildByID(hwnd, 1071) -- manager list view
  if not lv then return nums end

  local count, list = reaper.JS_ListView_ListAllSelItems(lv)
  if count and count > 0 then
    for s in list:gmatch("[^,]+") do
      local txt = reaper.JS_ListView_GetItemText(lv, tonumber(s), 1) -- "R3", "M2", ...
      local n = txt and txt:match("^R(%d+)")
      if n then nums[#nums + 1] = tonumber(n) end
    end
  end
  return nums
end

-- Region under the edit cursor (play cursor if playing)
local function GetRegionAtCursor()
  local playing = (reaper.GetPlayState() & 1) == 1
  local t = playing and reaper.GetPlayPosition() or reaper.GetCursorPosition()
  local _, rgn_enum_idx = reaper.GetLastMarkerAndCurRegion(proj, t)
  if rgn_enum_idx < 0 then return nil end
  local _, isrgn, pos, rgnend, name, num, color = reaper.EnumProjectMarkers3(proj, rgn_enum_idx)
  if not isrgn then return nil end
  return { pos = pos, rgnend = rgnend, name = name, num = num, color = color }
end

local function CopyRenderMatrix(src_num, dst_num)
  local tracks, i = {}, 0
  while true do
    local tr = reaper.EnumRegionRenderMatrix(proj, src_num, i)
    if not tr then break end
    tracks[#tracks + 1] = tr
    i = i + 1
  end
  for _, tr in ipairs(tracks) do
    reaper.SetRegionRenderMatrix(proj, dst_num, tr, 1)
  end
end

local function SplitItemsAt(t)
  for i = reaper.CountMediaItems(proj) - 1, 0, -1 do
    local item = reaper.GetMediaItem(proj, i)
    local p = reaper.GetMediaItemInfo_Value(item, "D_POSITION")
    local l = reaper.GetMediaItemInfo_Value(item, "D_LENGTH")
    if p < t and p + l > t then
      reaper.SplitMediaItem(item, t)
    end
  end
end

------------------------------------------------------------------------
-- MAIN
------------------------------------------------------------------------
local function Main()
  -- Gather target regions BEFORE modifying anything (enumeration order changes on add)
  local regions, seen = {}, {}
  for _, n in ipairs(GetManagerSelectedRegionNumbers()) do
    if not seen[n] then
      local r = GetRegionByNumber(n)
      if r then regions[#regions + 1] = r; seen[n] = true end
    end
  end

  if #regions == 0 then
    local r = GetRegionAtCursor()
    if r then regions[1] = r end
  end

  if #regions == 0 then
    Msg("No region found.\n\nSelect region(s) in the Region/Marker Manager " ..
        "(requires js_ReaScriptAPI), or place the edit cursor inside a region.")
    return
  end

  reaper.Undo_BeginBlock()
  reaper.PreventUIRefresh(1)

  for _, r in ipairs(regions) do
    local mid = r.pos + (r.rgnend - r.pos) * 0.5

    -- First half: shrink the original region (keeps its number)
    reaper.SetProjectMarker3(proj, r.num, true, r.pos, mid, r.name .. FIRST_SUFFIX, r.color)

    -- Second half: new region, same color
    local new_num = reaper.AddProjectMarker2(proj, true, mid, r.rgnend,
                                             r.name .. SECOND_SUFFIX, -1, r.color)

    if COPY_RENDER_MATRIX and new_num >= 0 then
      CopyRenderMatrix(r.num, new_num)
    end

    if SPLIT_ITEMS then
      SplitItemsAt(mid)
    end
  end

  reaper.PreventUIRefresh(-1)
  reaper.UpdateArrange()
  reaper.UpdateTimeline()
  reaper.Undo_EndBlock("Split region(s) in half", -1)
end

Main()
