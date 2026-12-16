-- @description Create regions from selected items (named by active take, with tail)
-- @version 1.2
-- @about Made for a dialogue external sources workflow: turns edited dialogue
--        items into named regions, ready to render as one file per line.
--        Creates one region per selected item, named after its active take.
--        Each region ends TAIL seconds after the item does. No UI.
--        Neighbouring selected items on one track that share the same name
--        (a chopped clip) get one region around all of them.
--        If another item starts inside that tail, everything later in the
--        project is moved right just enough to leave the tail empty: items on
--        all tracks, markers, regions and track automation.

---------------------------------------------------------------
-- SETTINGS
---------------------------------------------------------------
local TAIL            = 0.3   -- seconds added after the end of each item
local ADD_GAP         = true  -- move later items out of the tail; false: never move anything
local CROSSFADE_MAX   = 0.1   -- a same-track item overlapping the end by up to this many
                              -- seconds is a crossfaded neighbour and is moved as well
local MERGE_SAME_NAME = true  -- one region for neighbouring items with the same name
local MERGE_MAX_SPACE = math.huge -- only merge if the empty space between two pieces is
                              -- at most this many seconds; math.huge: no limit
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
  if name == "" then return FALLBACK_NAME, false end
  return name, true
end

local EPS  = 0.000001 -- floating point tolerance
local SNAP = 0.001    -- items this close together count as starting at the same time

local function by_position(a, b)
  if a.pos ~= b.pos then return a.pos < b.pos end
  return a.order < b.order
end

-- Pulls a selected item and the same-named pieces that follow it into one
-- unit. list: the items of one track in timeline order, i: where to start.
-- Returns the index of the last item that was used.
local function merge_run(list, i)
  local unit, last = list[i], i
  if not (MERGE_SAME_NAME and unit.named) then return last end
  local run_end = unit.pos + unit.len
  for j = i + 1, #list do
    local n = list[j]
    if not n.named or n.name ~= unit.name or n.pos - run_end > MERGE_MAX_SPACE + EPS then break end
    run_end = math.max(run_end, n.pos + n.len)
    if n.selected then
      -- Also takes in unselected pieces sitting between two selected ones
      for m = last + 1, j do
        unit.members[#unit.members + 1] = list[m].members[1]
      end
      unit.len = run_end - unit.pos
      last = j
    end
  end
  return last
end

-- Everything on the timeline as units, in timeline order. A unit is one item,
-- or a whole run of same-named pieces that must stay together.
local function collect_units()
  local tracks, by_track = {}, {}
  for i = 0, r.CountMediaItems(0) - 1 do
    local item  = r.GetMediaItem(0, i)
    local track = r.GetMediaItem_Track(item)
    local pos   = r.GetMediaItemInfo_Value(item, "D_POSITION")
    local name, named = get_item_name(item)
    if not by_track[track] then
      by_track[track] = {}
      tracks[#tracks + 1] = track
    end
    local list = by_track[track]
    list[#list + 1] = {
      order = i, pos = pos, old_pos = pos, track = track, name = name, named = named,
      len = r.GetMediaItemInfo_Value(item, "D_LENGTH"),
      selected = r.IsMediaItemSelected(item),
      members = { { item = item, pos = pos } },
    }
  end

  local units = {}
  for _, track in ipairs(tracks) do
    local list = by_track[track]
    table.sort(list, by_position)
    local i = 1
    while i <= #list do
      local last = i
      if list[i].selected then last = merge_run(list, i) end
      units[#units + 1] = list[i]
      i = last + 1
    end
  end
  table.sort(units, by_position)
  return units
end

-- Index of the first unit that has to leave the tail of units[k], or nil.
-- Units on other tracks that start before units[k] ends are layers: left alone.
local function find_next(units, k)
  local it  = units[k]
  local fin = it.pos + it.len
  for j = k + 1, #units do
    local n = units[j]
    if n.pos >= fin + TAIL - EPS then return nil end
    local crossfaded = n.track == it.track
      and n.pos > it.pos + SNAP
      and n.pos >= fin - CROSSFADE_MAX
      and n.pos + n.len > fin + EPS
    if n.pos >= fin - SNAP or crossfaded then
      local first = j
      while first - 1 > k and units[first - 1].pos >= n.pos - SNAP
        and units[first - 1].pos > it.pos + SNAP do
        first = first - 1
      end
      return first
    end
  end
  return nil
end

-- Works out the regions to create and the gaps to insert. Changes nothing yet.
-- Gaps are appended in the order they must be applied.
local function plan(units, gaps)
  local regions, found = {}, false
  for k, it in ipairs(units) do
    if it.selected then
      local fin = it.pos + it.len
      local j = ADD_GAP and find_next(units, k)
      if j then
        local first = units[j]
        local delta = fin + TAIL - first.pos
        gaps[#gaps + 1] = {
          at = math.min(fin, first.pos), delta = delta,
          tail_end = fin + TAIL, next_end = first.pos + first.len,
        }
        for m = j, #units do units[m].pos = units[m].pos + delta end
        found = true
      end
      regions[#regions + 1] = { pos = it.pos, fin = fin + TAIL, name = it.name }
    end
  end
  return regions, found
end

local function shift_markers(gaps)
  local i, changed = 0, false
  while true do
    local ret, isrgn, pos, fin, name, _, color = r.EnumProjectMarkers3(0, i)
    if ret == 0 then break end
    local new_pos, new_fin = pos, fin
    for _, g in ipairs(gaps) do
      if new_pos >= g.at - SNAP then
        new_pos, new_fin = new_pos + g.delta, new_fin + g.delta
      elseif isrgn and new_fin >= g.next_end - SNAP and new_fin > g.tail_end + SNAP then
        new_fin = new_fin + g.delta -- region spans the gap and the next item: stretch it
      end
    end
    if new_pos ~= pos or new_fin ~= fin then
      r.SetProjectMarkerByIndex2(0, i, isrgn, new_pos, new_fin, -1, name, color, 2)
      changed = true
    end
    i = i + 1
  end
  if changed then r.SetProjectMarkerByIndex2(0, -1, false, 0, 0, -1, "", 0, 2) end
end

-- Opens one gap in an envelope, holding its value across the gap
local function shift_envelope(env, g)
  local ai_covers_gap = false
  for i = r.CountAutomationItems(env) - 1, 0, -1 do
    local pos = r.GetSetAutomationItemInfo(env, i, "D_POSITION", 0, false)
    local len = r.GetSetAutomationItemInfo(env, i, "D_LENGTH", 0, false)
    if pos >= g.at - SNAP then
      r.GetSetAutomationItemInfo(env, i, "D_POSITION", pos + g.delta, true)
    elseif pos + len > g.at then
      ai_covers_gap = true
    end
  end

  local count = r.CountEnvelopePoints(env)
  if count == 0 then return end
  local _, last_time = r.GetEnvelopePoint(env, count - 1)
  if last_time < g.at - SNAP then return end

  -- first: first point at or after the gap. after: first point strictly after it
  local first = count
  while first > 0 do
    local _, t = r.GetEnvelopePoint(env, first - 1)
    if t < g.at - SNAP then break end
    first = first - 1
  end
  local after = first
  while after < count do
    local _, t = r.GetEnvelopePoint(env, after)
    if t > g.at + SNAP then break end
    after = after + 1
  end

  local move_from = first
  local new_points = {}
  local on_gap = after - first
  if on_gap >= 1 then
    -- A point sits on the gap: keep it for the item before, copy it for the next one
    if on_gap == 1 then
      local _, t, v, shape, tension = r.GetEnvelopePoint(env, first)
      new_points[1] = { t + g.delta, v, shape, tension }
    end
    move_from = first + 1
  elseif first > 0 and not ai_covers_gap then
    -- The gap cuts through a ramp: pin the value on both sides
    local _, _, _, shape, tension = r.GetEnvelopePoint(env, first - 1)
    local _, v = r.Envelope_Evaluate(env, g.at, 48000, 1)
    new_points[1] = { g.at, v, shape, tension }
    new_points[2] = { g.at + g.delta, v, shape, tension }
  end

  for i = move_from, count - 1 do
    local _, t, v, shape, tension, sel = r.GetEnvelopePoint(env, i)
    r.SetEnvelopePoint(env, i, t + g.delta, v, shape, tension, sel, true)
  end
  for _, p in ipairs(new_points) do
    r.InsertEnvelopePoint(env, p[1], p[2], p[3], p[4], false, true)
  end
  r.Envelope_SortPoints(env)
end

local function shift_automation(gaps)
  for t = -1, r.CountTracks(0) - 1 do
    local track = t < 0 and r.GetMasterTrack(0) or r.GetTrack(0, t)
    for e = 0, r.CountTrackEnvelopes(track) - 1 do
      local env = r.GetTrackEnvelope(track, e)
      local _, name = r.GetEnvelopeName(env)
      if name ~= "Tempo map" then
        for _, g in ipairs(gaps) do shift_envelope(env, g) end
      end
    end
  end
end

local function main()
  if r.CountSelectedMediaItems(0) == 0 then
    r.defer(function() end) -- nothing selected: exit without an undo point
    return
  end

  local units = collect_units()
  -- With staggered layers one gap can push an item into an earlier tail,
  -- so plan again until every tail is clear
  local gaps, regions, found = {}, nil, nil
  local passes = 0
  repeat
    regions, found = plan(units, gaps)
    passes = passes + 1
  until not found or passes >= 50

  r.Undo_BeginBlock()
  r.PreventUIRefresh(1)
  if #gaps > 0 then
    for _, it in ipairs(units) do
      local shift = it.pos - it.old_pos
      if shift ~= 0 then
        for _, m in ipairs(it.members) do
          r.SetMediaItemInfo_Value(m.item, "D_POSITION", m.pos + shift)
        end
      end
    end
    shift_markers(gaps)
    shift_automation(gaps)
  end
  for _, rg in ipairs(regions) do
    r.AddProjectMarker2(0, true, rg.pos, rg.fin, rg.name, -1, 0)
  end
  r.PreventUIRefresh(-1)
  r.UpdateArrange()
  r.UpdateTimeline()
  r.Undo_EndBlock("Create regions from selected items (with tail)", -1)
end

main()
