-- Move every 2nd selected item to a new track

function main()
    local count = reaper.CountSelectedMediaItems(0)
    
    -- Need at least 2 items to move every 2nd one
    if count < 2 then 
        reaper.ShowMessageBox("Please select at least 2 items.", "Not enough items", 0)
        return 
    end

    reaper.Undo_BeginBlock()
    reaper.PreventUIRefresh(1)

    -- 1. Collect every 2nd item into a table
    -- Modifying items while iterating can cause index shifting, so we store them first
    local items_to_move = {}
    for i = 0, count - 1 do
        -- 0-based index: 1, 3, 5... represents the 2nd, 4th, 6th selected item
        if i % 2 == 1 then 
            local item = reaper.GetSelectedMediaItem(0, i)
            table.insert(items_to_move, item)
        end
    end

    -- 2. Find where to create the new track (below the first selected item's track)
    local first_item = reaper.GetSelectedMediaItem(0, 0)
    local first_track = reaper.GetMediaItem_Track(first_item)
    
    -- IP_TRACKNUMBER returns a 1-based index. 
    -- InsertTrackAtIndex expects a 0-based index, so passing the 1-based number 
    -- places the new track directly below the original one.
    local track_idx = reaper.GetMediaTrackInfo_Value(first_track, "IP_TRACKNUMBER") 
    reaper.InsertTrackAtIndex(track_idx, true)
    
    local new_track = reaper.GetTrack(0, track_idx)
    reaper.GetSetMediaTrackInfo_String(new_track, "P_NAME", "Moved Items", true)

    -- 3. Move the collected items to the newly created track
    -- MoveMediaItemToTrack only changes the track, keeping the exact time position
    for _, item in ipairs(items_to_move) do
        reaper.MoveMediaItemToTrack(item, new_track)
    end

    reaper.PreventUIRefresh(-1)
    reaper.UpdateArrange()
    reaper.Undo_EndBlock("Move every 2nd selected item to new track", -1)
end

main()
