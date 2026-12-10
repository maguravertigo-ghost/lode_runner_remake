# Level files

`lvl_N.lvl` is UTF-8 JSON: `version` (1), `width`, `height`, and `tiles`
(rows of integer tile IDs). IDs match `G.Tile`; `-1` is empty. Each level
requires one hero (6) and one exit-ladder marker (9). Files hold only the
playfield: the game adds the concrete U and the hidden upper row on loading.

At startup the game discovers numbered files in `LEVELS/` and
`user://levels/`, and screenshots named `lvl_N.png` in
`ASSETS/STAGE_ORIGINS/`. A cached user file takes priority over the bundled
file; existing level files are loaded without re-scanning their screenshots.
If no level file exists, an image is scanned and a successful result is saved
under `user://levels/`. Loaded level data stays in memory. The shipped files
allow the three screenshots to be removed without losing the levels.

The importer is deliberately strict: it accepts uncropped, unscaled 16x16-tile
screenshots with the same colour palette as these three images. Unexpected
colours, missing/ambiguous exit markers or invalid data are rejected rather
than saved as a broken level. Images do not reveal objects hidden behind other
sprites or distinguish visually identical tiles; review imported maps. The
partly obscured brick at level 2, x=26, y=3 is inferred from the visible brick
pattern (coordinates are zero-based). The flat orange block pattern is treated
as concrete. Export presets must include `*.lvl` as non-resource files; if
scanning screenshots in a build, include those source PNG files too.
