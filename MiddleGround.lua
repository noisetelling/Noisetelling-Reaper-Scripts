-- Split every selected item at its midpoint

local itemCount = reaper.CountSelectedMediaItems(0)
if itemCount == 0 then
  reaper.ShowMessageBox("No items selected", "Notice", 0)
  return
end

-- Start the undo block only once there is work to do,
-- so an early exit never leaves an undo block open
reaper.Undo_BeginBlock()
reaper.PreventUIRefresh(1)

-- Store items to prevent index shifting during splitting
local items = {}
for i = 0, itemCount - 1 do
  local item = reaper.GetSelectedMediaItem(0, i)
  if item then
    table.insert(items, item)
  end
end

-- Process each item
for _, item in ipairs(items) do
  local item_pos = reaper.GetMediaItemInfo_Value(item, "D_POSITION")
  local item_len = reaper.GetMediaItemInfo_Value(item, "D_LENGTH")
  local midpoint = item_pos + (item_len / 2)

  reaper.SplitMediaItem(item, midpoint)
end

reaper.PreventUIRefresh(-1)
reaper.UpdateArrange()
reaper.Undo_EndBlock("Split selected items at their midpoints", -1)

