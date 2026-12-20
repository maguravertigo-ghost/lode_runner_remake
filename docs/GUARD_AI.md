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

## Playtest findings (emulator, level 9 cleared + level 13)

* Level 9 was cleared with the **tower-top pocket route**: bottom tube
  rightward → ladder (16,10-11) → pocket (12..14,10) → gold (15,10) → back
  along the tube → dig the tower-top brick → drop on the tower concrete →
  run to the left ladder. While the runners fell along the left ladder the
  hero ran up and collected the gold. **Luring bots into the pocket did not
  work in that run.**
* The predicted patrol loop did not appear in that run: on top the bots
  turned **left above the tower** instead. The heuristic has no fixed patrol —
  the route is a function of the hero's live row/column, so a moving hero
  steers the candidates and the loop only forms while he hides low-right.
* **Guard head stacking is real.** On level 13 (the lattice of false bricks)
  one bot rested at the second PIT below the gold (16,4) — the fall landing
  (16,8) with the PIT cell (16,7) right above him — a second bot stood on his
  head *inside* that PIT cell and a third stacked on top. Cause: the support
  check treats a **live guard below as support** (asm: `CMP #SPRITE_GUARD
  BEQ .ladder_`), and once resting at sub-cell Y_ADJ ≥ 2 a guard stays put
  even inside a false brick (the background cell is not a ladder, but the
  head below keeps him). All three were drawn to the same fall landing and
  froze: the best candidate points at a cell the stack occupies. Reproduced
  by `tools/guard_ai_sim.py` (e.g. a three-tall stack at (25,7-9)).
* While the hero falls, guards descend **toward the landing point**, not his
  current cell: every tick re-scores against his changing row, so the chase
  trails the descent. Our movement model already targets the predicted
  landing (`predict_fall_landing`); the original achieves the same effect
  implicitly.

### Gold carrying (asm GUARD_GOLD_TIMER / GUARD_DROP_GOLD)

A guard picks a box up only at the exact cell center and only when not
already carrying one. The carry countdown is seeded as `0xFF − phase`, where
`phase` is a free-running tick counter mod 29 — so he carries the box for
**1..29 cell transitions** (about 15 on average; the exact value depends on
the tick phase at pickup). GUARD_DROP_GOLD is called on every movement cell
transition (left/right/up/down steps; a free-fall row does not tick it): when
the countdown hits 0 the box is dropped **into the cell he is leaving**, but
only if that cell is empty — otherwise he keeps it and retries at the next
transition. After dropping he may pick the box up again. A guard killed in a
brick drops the box one cell above. This periodic drop is what makes
brickless rooms (level 14: only ladders and tubes) solvable even when a bot
runs off with a needed box.

## Porting to Bot.gd — done

`SCRIPTS/GAMEPLAY/guard_ai.gd` is the cell-accurate port of this heuristic
(background reads go through `PATH_GRID`, the static map where dug holes keep
their brick — the asm's page 2). `Bot.gd` calls `GuardAI.decide()` at every
cell center instead of the BFS chase field; the pacing fallback (`try_patrol`)
is gone — with no candidate the bot **stands still**, which is the authentic
trap behaviour and level 9's catching depends on it. The reservation queue,
trap escape, falling physics and the hero-on-head mechanic are unchanged.
One deliberate deviation: when the chosen step is blocked **by another bot**
(not by terrain) for longer than the queue wait, the next-ranked candidate is
taken — the original would wait forever, but its sub-cell movement let
blocked pairs pass; our cell-locked queue could deadlock. Terrain blocks
still mean "stop here" (the tower blockade stays authentic).
A second deviation breaks the two-cell ladder dance: the scoring flips
between adjacent rungs (an authentic loop - e.g. level 28's ladders), and
the oscillation blocks passages forever. Only a real two-cell ping-pong is
refused: a bot that has just walked A -> B -> A and wants B again while the
player holds position takes the next-ranked action instead and walks off. A
plain turn back after a longer path stays allowed - redirecting every
reversal made the bot march away from a standing player - and a dead end
still gets its return. Detour fallbacks (blocked by another bot) are tried
closest to the player first, and overlapping standing bodies are separated
at once: the loser steps aside and the winner keeps its route.

## Gold box rules (remake, user spec)

The carry countdown (`gold_carry_steps`, 1..29) ticks **per cell transition**
while the bot walks — never while it free-falls (a step off a ledge drops into
the leaving cell; a falling body never drops). When the countdown expires the
box is placed into the *leaving* cell, and only if **all** of these hold:

1. the cell is empty (no terrain in `PATH_GRID` — ladder/tube/brick cells are
   never occupied by a box),
2. the cell holds **no gold already** (`GOLD_GRID` — boxes never stack),
3. the cell **below** is real support — brick, concrete or a ladder (the
   winning ladder counts as one). No box is ever left floating in the air:
   over empty space, a dug hole or a false brick the countdown just ticks
   again on the next step.

If a check refuses the drop, `gold_carry_steps` resets to 1 — the periodic
drop is mandatory (level 14 depends on it) and simply retries at the next
step on supported ground. The forced drops (a bot crushed inside a restoring
brick, a bot trapped in a dug hole) place the box in the cell above the body
and also refuse a cell that already holds gold, sliding one row up instead.

## False brick (PIT) standing semantics

A false brick hides empty air: it is passable from every side and a body
inside it must fall through. `ensure_supported` therefore never treats the
PIT tile itself as a floor — support must come from below (solid ground, a
ladder for the climb-down case, or a bot's head). The authentic "climb down a
ladder from inside a false brick" keeps working: standing inside a false
brick above a ladder is legal support, and the down-key starts the descent.

## Frozen pair (stale side-step priority)

A guard stepping aside for a falling bot (`try_clear_falling_column`) sets a
`priority_target`. If that side step was later given up (`reverse_step` after a
head-on block, or a re-route through `try_detour`), the stale target used to
park `update_ai_direction` in its early return forever: the step it waited for
was no longer moving, so the guard stood still permanently - a second guard
behind it waiting on the reservation queue froze with it. That is the
"two bots stand on the pyramid" bug. Two guards repair it:

- `reverse_step()` now clears the side-step priority with the rest of the step.
- `update_ai_direction()` drops a stale priority once the guard stands centred
  and no longer heads for `priority_target`, and resumes the normal decision.

The head-on tie-break also releases the winner: a blocker that parks at its
centre (waiting at a wall is still authentic) no longer parks the winner in
front of it - after the same 0.6s wait the winner slides back and re-decides.
Wall stops and the brick-pocket trap are untouched: a parked guard keeps its
place; only the bot stuck BEHIND it finds another way.

## Parked bodies

A guard standing at a wall is authentic and keeps its place - but a guard
waiting BEHIND such a body used to wait forever: neither side owns a
reservation any more, so the wait graph had no cycle to break (the shape seen
after both bots climbed out of the pits). The waiter now measures the blocker:
a body that stays centre-aligned with no step planned is a wall, and after
twice the detour delay the waiter releases itself - it takes the next ranked
free step, and only when nothing is free does it drop the step entirely. The
parked guard is never moved by this rule.

## Stand watchdog

A guard that stands at the foot of a ladder while the player is in the same
row, with every cell between them free, is not following the heuristic: the
ranking returns the direct chase there (verified in `tools/guard_ai_sim.py` for
stage 36, both ladders). Such a stand comes from a wait state that lost its
partner. Before every wait branch the guard now checks itself: the same cell
for 1.2s, centre-aligned, and the ranking's step legal by terrain and by the
pathfinder - then every wait (priority, reservation, frozen blocker, glue) is
dropped, the step wins the ordinary reservation and the guard moves.

The authentic stand is untouched: when the ranked step is a wall, a brick or
stone, or leaves the playfield, the watchdog says nothing and the guard keeps
standing. A guard standing at a wall, in a pocket, or in the brick trap still
stands exactly where the original engine leaves it.

## Desperate step

The reservation queue and the cell claims do not exist in the original engine;
they are ours. A guard can therefore be parked by them in a way the original
never allows - two guards side by side, each waiting for the other's claim,
with the player in plain sight in their row. After twice the stand grace
(2.4s) the guard drops every wait, ignores the queue and the claims for one
step and takes the first ranked action whose cell holds no other bot body.
Bodies are still never shared, so the step can only separate the pair, never
merge it; the hero is not an obstacle at all - a guard may always charge him.

## Hole exits and head-on reversals

Two guards froze when one climbed out of a hole exactly as the other walked
through the exit cell. Three reasons, all in our own machinery (the original
has neither reservations nor escape phases):

- `STEP_OUT` picked its side from the terrain alone and then waited for that
  cell forever. It now prefers a cell no body occupies, asks a body standing
  there to move on (`nudge_body_away`) and, if the cell stays taken for 0.35s,
  simply takes the other side.
- `CLIMB` asked the body over the hole to step aside only while that body was
  centred and idle; after 1.2s of being blocked the request bypasses the
  reservation queue (`steal_bot_step`), so a body that never moves can no
  longer seal a hole.
- `reverse_step` slid back by a single movement step and then let the guard
  decide again, so a head-on pair bounced into each other every 0.6s. The
  reversal is now a continuous retract to the cell centre (one step a frame),
  and the guard decides nothing until it stands clean in its own cell.

## Gold drop legality

Every drop - on a step, when the bot falls into a hole, and when a brick
crushing the bot kills it - goes through one test (`gold_can_drop`): the cell
must be empty path (never a ladder, tube or false-brick cell), hold no box and
stand on real support (brick, concrete, ladder or the winning ladder). The hole
drop used to create the box without any test, which is how a pile ended up
inside a ladder cell.

When no cell is legal the bot keeps the box in its pocket. A bot crushed while
carrying a box now respawns still carrying it and drops it at the first legal
step, so a pile is never lost from the room (a lost pile makes the level
unwinnable, because the player's counter can never reach the total).
