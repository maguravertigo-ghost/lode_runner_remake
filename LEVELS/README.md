# Level files

`lvl_N.lvl` is UTF-8 JSON: `version` (2), `width`, `height`, and `tiles`
(rows of integer tile IDs). IDs match `G.Tile`; `-1` is empty. A level
requires one hero (6) and at least one hidden ladder tile (9). Every hidden
ladder tile is preserved, including pieces in different columns. The game
reveals exactly those tiles after the last gold is collected, and adds one
headroom rung above each ladder that reaches the visible top edge. It does not
connect separate segments or replace intervening terrain.

Files hold only the playfield: the game adds the concrete U and hidden upper
row. Old version 1 files stored one bottom marker and implicitly extended it
upwards. They are upgraded in memory to keep that behavior, even without the
source screenshot. Version 2 stores every hidden ladder explicitly.

At startup the game discovers numbered files in `LEVELS/` and
`user://levels/`, and screenshots named `lvl_N.png` in
`ASSETS/STAGE_ORIGINS/`. Bundled `LEVELS/` files always win over the user
cache: `user://levels/` may still hold scans made by older importers (without
false-brick support) and must never shadow fixed data. Existing level files
are loaded without re-scanning their screenshots. If no level file exists, an
image is scanned and a successful result is saved under `user://levels/`;
delete that folder to force a re-import. Loaded level data stays in memory.
The shipped files allow the screenshots to be removed without losing the
levels.

The importer classifies cells against `ASSETS/STAGE_ORIGINS/tiles_to_search.png`
- the game tiles redrawn in the screenshot palette, one 16x16 tile per `G.Tile`
id in order. Four probe pixels per cell - (7,2), (7,11), (2,8) and (13,8) -
give every tile its set of colours; a cell with the same four colours is that
tile (the all-black tile imports as the empty cell). A brick with a black T
cutout is the "transparent" (false) brick - passable like air - and is `PIT`
(1), tile 1 of the sheet; a plain brick differs at the (7,2)/(7,11) probes.
The importer is deliberately strict: uncropped, unscaled 16x16-tile screenshots
only, and a cell matching no sheet tile, missing hidden ladders or invalid data
are rejected rather than saved as a broken level. Images do not reveal objects
hidden behind other sprites; review imported maps. Export presets must include
`*.lvl` as non-resource files; if scanning screenshots in a build, include the
source PNG files (`lvl_N.png` and `tiles_to_search.png`) too.
