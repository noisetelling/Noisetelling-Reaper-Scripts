# Noisetelling Reaper Scripts

Small Lua ReaScripts I use to speed up editing in [REAPER](https://www.reaper.fm), mostly for dialogue, sound design and game audio sessions.

By Jakub Nyc (Noisetelling), sound designer and audio engineer. Portfolio: [jakubnyc.com](https://jakubnyc.com)

## Scripts

| Script | What it does |
|---|---|
| `MiddleGround.lua` | Splits every selected item exactly at its midpoint. |
| `Noisetelling_Create_Regions_from_Items.lua` | Creates a region for each selected item, named after its active take, with a tail added past the item end (0.5 s by default). Tail length and file extension stripping are set at the top of the script. |
| `Noisetelling_Select_Every_2nd.lua` | Moves every 2nd selected item (2nd, 4th, 6th...) to a new track named "Moved Items", directly below the first item's track, keeping timing. Useful for separating alternating takes or variations. |
| `Noisetelling_Split_Region_in_half.lua` | Splits regions at their midpoint. Works on regions selected in the Region/Marker Manager (needs js_ReaScriptAPI) or the region under the edit/play cursor. The halves get `_A` / `_B` suffixes and keep the region color; render matrix routing can be copied to the new region and items can optionally be split too (see USER CONFIG at the top of the script). |

All scripts are a single undo step.

## Install

1. Download the `.lua` file.
2. In REAPER: **Actions > Show action list > New action... > Load ReaScript...** and pick the file.
3. Optionally assign a shortcut or add it to a toolbar.

`Noisetelling_Split_Region_in_half.lua` uses [js_ReaScriptAPI](https://forum.cockos.com/showthread.php?t=212174) (installable via ReaPack) for Region/Marker Manager selection; without it, it works on the region under the cursor.

## License

GPL-3.0, see [LICENSE](LICENSE).
