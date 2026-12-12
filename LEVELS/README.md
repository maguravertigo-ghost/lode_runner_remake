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
`ASSETS/STAGE_ORIGINS/`. A cached user file takes priority over the bundled
file; existing level files are loaded without re-scanning their screenshots.
If no level file exists, an image is scanned and a successful result is saved
under `user://levels/`. Loaded level data stays in memory. The shipped files
allow the screenshots to be removed without losing the levels.

The importer is deliberately strict: it accepts uncropped, unscaled 16x16-tile
screenshots with the same colour palette as these images. Unexpected colours,
missing hidden ladders or invalid data are rejected rather than saved as a
broken level. Images do not reveal objects hidden behind other sprites or
distinguish visually identical tiles; review imported maps. The partly obscured
brick at level 2, x=26, y=3 is inferred from its visible pattern (coordinates
are zero-based). The flat orange block pattern is treated as concrete. A brick
with a black T cutout is the "transparent" (false) brick - passable like air -
and imports as `PIT` (1). Export
presets must include `*.lvl` as non-resource files; if scanning screenshots in
a build, include those source PNG files too.
