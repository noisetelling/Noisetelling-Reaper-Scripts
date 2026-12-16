# Noisetelling Reaper Scripts

Small Lua ReaScripts I use to speed up editing in [REAPER](https://www.reaper.fm), mostly for dialogue, sound design and game audio sessions.

By Jakub Nyc (Noisetelling), sound designer and audio engineer. Portfolio: [jakubnyc.com](https://jakubnyc.com)

## Scripts

| Script | What it does |
|---|---|
| `MiddleGround.lua` | Splits every selected item exactly at its midpoint. |
| `Noisetelling_create_regions_from_selected_items_with_tail.lua` | Made for a dialogue external sources workflow. Creates a region for each selected item, named after its active take, with a short tail that is kept free of other items. [Details below](#create-regions-from-selected-items-with-tail). |
| `Noisetelling_Select_Every_2nd.lua` | Moves every 2nd selected item (2nd, 4th, 6th...) to a new track named "Moved Items", directly below the first item's track, keeping timing. Useful for separating alternating takes or variations. |
| `Noisetelling_Split_Region_in_half.lua` | Splits regions at their midpoint. Works on regions selected in the Region/Marker Manager (needs js_ReaScriptAPI) or the region under the edit/play cursor. The halves get `_A` / `_B` suffixes and keep the region color; render matrix routing can be copied to the new region and items can optionally be split too (see USER CONFIG at the top of the script). |

All scripts are a single undo step.

### Create regions from selected items with tail

`Noisetelling_create_regions_from_selected_items_with_tail.lua` is made for a dialogue external sources workflow, where every line has to be rendered as its own correctly named file. Select the edited dialogue items, run the script, then render the regions using the `$region` wildcard as the file name.

- **Names:** each region takes the name of the item's active take, without the file extension.
- **Tail:** each region ends a little after its item (0.3 s by default), so line endings are not cut off.
- **Chopped lines:** neighbouring selected items on a track with the same name share one region, and their timing is left untouched. Select all the pieces of a line.
- **Clean tails:** if another item starts inside a tail, everything later in the project is moved right until the tail is clear. This covers items on all tracks, markers, regions and track automation, but not tempo markers.

Because later material can move, be careful in sessions locked to picture, or set `ADD_GAP` to `false` to never move anything. The script opens no window. Its settings are at the top of the file:

| Setting | Default | What it does |
|---|---|---|
| `TAIL` | `0.3` | Seconds added after the end of each item. |
| `ADD_GAP` | `true` | Move later items out of the tail. |
| `CROSSFADE_MAX` | `0.1` | A next item on the same track overlapping by up to this many seconds is also moved out of the tail. |
| `MERGE_SAME_NAME` | `true` | One region for neighbouring items with the same name. |
| `MERGE_MAX_SPACE` | `math.huge` | Largest empty space, in seconds, between two pieces that still merge. No limit by default. |
| `STRIP_EXTENSION` | `true` | `Line_01.wav` becomes `Line_01`. |
| `FALLBACK_NAME` | `"Untitled"` | Region name for items without a name. |

## Install

1. Download the `.lua` file.
2. In REAPER: **Actions > Show action list > New action... > Load ReaScript...** and pick the file.
3. Optionally assign a shortcut or add it to a toolbar.

`Noisetelling_Split_Region_in_half.lua` uses [js_ReaScriptAPI](https://forum.cockos.com/showthread.php?t=212174) (installable via ReaPack) for Region/Marker Manager selection; without it, it works on the region under the cursor.

## License

GPL-3.0, see [LICENSE](LICENSE).
