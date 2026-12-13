# Guard AI — reverse-engineered from the original engine

Source of truth: `XekriRedmane/lode_runner_reveng` (`main.asm`, 8290 lines) — a
byte-accurate disassembly of the Apple II engine that Championship Lode Runner
ships its 50 levels for. Cross-checked against Data Driven Gamer's behavioral
analysis. There are **no navigation points, no patrol scripts and no RNG**:
guard movement is a deterministic local heuristic, re-evaluated on every tick.
`tools/guard_ai_sim.py` implements this document cell-for-cell and reproduces
the observed level-9 patrol loop.

## Grid model

The level file stores the 28x14 playfield. The engine adds one hidden row above
(exit-ladder area, row 0) and a stone floor below (row 15). Columns 0..27 are
the playfield — the edges are movement bounds, not tiles. A level cell `PIT`
(false brick) is `SPRITE_TRAP`: fall-through from above, no side entry.

Each cell has a **live** and a **background** copy. Digging erases the brick in
the live copy only, so a dug hole reads as *support* to the AI scans but drops
the guard when he walks over it. A false brick is `TRAP` in both copies.

## Per-tick decision (DETERMINE_GUARD_MOVE, ORG $70D8)

Actions: 0 stand, 1 left, 2 right, 3 up, 4 down. One decision = one step;
recomputed every tick. No memory between ticks.

0. Guard stands in a dug hole (background is brick) → **up** (climb out).
1. **Same-row direct chase.** If guard row == player row: scan the cells
   between. Each cell passes when it is ladder/rope, or the row is the bottom
   row, or the cell below is **not** empty and **not** false brick (a dug hole
   below passes — support on the background copy). An open pit or false brick
   below aborts the scan and falls through to rule 2. If the scan reaches the
   player: one step toward him. *(No detection radius exists in the code.)*
2. **Candidate scoring** otherwise (or when the scan aborts). Best score wins;
   a strictly better score replaces, equal scores keep the earlier candidate.
   Evaluation order: current-column down, current-column up, then left side
   scanning from the far reach limit inward, then right side likewise. Per
   column the fall candidate is tried before the ladder candidate.
   * Down: below is not brick/stone → `FIND_ROW_BELOW` (see below).
   * Up: the cell itself is a ladder → `FIND_ROW_ABOVE`.
   * Action is one step toward the candidate's column/vertical.
3. **PSEUDO_DISTANCE** (ORG $72D4) of a candidate landing `(col,row)`:
   `row == player_row → |player_col − guard_col|` (note: independent of the
   candidate column!), `row above player → 100 + (player_row − row)`,
   `row below player → 200 + (row − player_row)`. Net effect: the player's row
   always beats "above", "above" beats "below", and among rows above the player
   the *lowest* one (closest to him) wins.
4. **Reach limits** (LEFT_RIGHT_LIMITS, ORG $743E): walk outward while the cell
   is not brick/stone; ladder/rope extends, bottom row extends, otherwise the
   cell below must be brick/stone/ladder (support). The first cell over a gap
   (below empty/false brick) **is included** — it is the fall point. Walls
   exclude their column.
5. **FIND_ROW_BELOW** (ORG $739A): fall through empty cells; a brick/stone
   below ends the fall. Passing a non-empty cell (ladder etc.) checks side
   ledges (rope at the side, or solid below-side) as a catch row; when the
   catch row is already at/below the player's row, stop there. Otherwise land
   on the floor; if nothing stops the fall, the bottom row.
6. **FIND_ROW_ABOVE** (ORG $72FD): climb while the cell is a ladder. At each
   rung, "corner" cells are checked (blocked at the side, or rope one row
   above-side): when cornered and the new row is at/above the player's row,
   stop there. Otherwise climb to the top of the ladder run.

### Movement physics (TRY_GUARD_MOVE_*)

Sub-cell phases: one cell takes ~6 ticks. Side steps block on live
guard/stone/brick and on background false brick; down blocks on stone/guard/
brick (not false brick); up blocks on guard/stone/brick/false brick. Guards
kill the player by entering his cell. Falling is forced when the cell below
(live guard counts as support; otherwise background brick/stone/ladder) is
missing; a rope cell catches a fall at mid-phase. Guards pick up gold they
walk over and drop it when trapped.

### Consequences worth knowing

* The ladder "log jam": at a ladder base with no better candidate the guard
  oscillates one rung up/down forever (candidates point down, the climb points
  up). This is authentic — Data Driven Gamer describes it as the classic
  guard behaviour of the original.
* A sealed brick box is a permanent trap: no candidate crosses a brick wall,
  so a guard dropped into one stands still forever (DO_NOTHING beats nothing).
* Because the score of a player-row landing is `|player_col − guard_col|`, a
  guard keeps falling toward the runner's row even through false bricks —
  "the guards fall into the strip on purpose".
* The empirical "5-cell detection" is not a hard radius in the code; it is the
  distance at which a same-row/landing candidate (score `|Δcol|`) starts
  beating vertical candidates (scores 100+/200+). If the user's emulator build
  shows a hard radius, add it as an override.

## Level 9 (LEVELS/lvl_9.lvl, 28x14, hero at (7,13))

```
r 0 E...........................   E = hidden exit ladder (two cells)
r 1 E===========================   top tube row, x=1..27
r 2 H#.....#.............#.....#   left shaft cavity (2..6,2), right cavity (22..26,2),
r 3 H.#####...............#####.   flanked by single bricks (1,2),(7,2),(21,2),(27,2)
r 4 H.#.###...............#$###.   gold (23,4) sealed inside the right shell
r 5 H.#####.B....B......B.#####.   bots (8,5),(13,5),(20,5); middle floor below
r 6 H.###.#P#################.#.   PIT strip x=7, rows 6..10  ("the false-brick tower")
r 7 H.#####P###.$##.$########H#.   golds (12,7),(16,7) inside brick niches (11,7),(15,7)
r 8 H.#####P#################H#.
r 9 H.#####P#################H#.
r10 H.#####P####...$H########H#.   tower-top pocket (12..14,10), gold (15,10), ladder (16,10-11)
r11 H...........####H========H#.   tower bricks (12..15,11); bottom tube (17..24,11); ladder (25,8..11)
r12 H..........@@@@.............   tower concrete (10..13,12-13)
r13 H......G..@@@@..............   hero (7,13); bottom floor on the stone row below
```

### The observed patrol loop — reproduced

With the player hiding **hanging on the bottom tube** (our (21..24,11)), the
simulation produces a 40-tick cycle that matches the user's description
cell-by-cell (see `tools/guard_ai_sim.py`, scenario LOOP):

1. drop through the false-brick strip x=7 to the bottom floor,
2. walk left to the ladder x=0, climb all the way up,
3. step onto the top tube and walk right,
4. fall at x=8 — right past the single brick (7,2) — onto the middle floor,
5. turn around, walk left to x=7, fall through the strip again.

With the player on the very bottom row instead, the same-row chase drives all
three bots against the tower concrete at (9,13) where they block the passage
("bots don't let you through") — also reproduced by the simulator.

### Solution plan

1. **Hide on the bottom tube** (right end) → the bots loop forever. Safe watch
   point, and the tube is where the catching happens.
2. **Catch the bots** one by one. Two brick pockets exist:
   * the shell-top cavity (2..6,2) — fully sealed (no candidate escapes), a
     bot on the top tube drops in when his landing score flips;
   * the tower-top pocket (12..14,10) — entered from the bottom tube via the
     ladder (16,10-11) and the gold cell (15,10). This is the pocket the user
     named for catching ("верх башни, слева кирпич (11,10)").
   Lure = approach the tube-walking bot at the distance where the same-row
   landing score flips his choice (empirically ~5 cells).
3. **Gold.** (15,10) from the pocket entrance. (12,7) and (16,7) sit in sealed
   niches under the middle floor: split the floor ("расщепляя пол") by digging
   (11,6)/(15,6) from above and dropping in. (23,4) is sealed inside the right
   shell: dig its ceiling (23,3)/(22,3) from the shell-top cavity.
4. Exit ladder appears at (0,0-1) after the last gold.

## Porting to Bot.gd

Replace the BFS chase field decision with this per-cell heuristic: at each
cell center run the same-row scan, then the candidate scoring over
`GRID` (live) with dug holes read as brick on the background copy
(`original_level_cells`). Keep the existing movement model, the reservation
queue, the head-stand mechanic and the trap escape. When no candidate scores
below 255 the bot **stands still** (drop `try_patrol` — standing still is the
authentic trap behaviour and level 9 depends on it).
