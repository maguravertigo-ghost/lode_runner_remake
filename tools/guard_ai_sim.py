# Faithful guard-AI simulation on the ORIGINAL grid model:
# 28 cols (0..27 = .lvl x), 16 rows: row 0 hidden, rows 1..14 = .lvl rows 0..13,
# row 15 = bottom stone. No side columns (edge cols are bounds, asm BEQ skips).
import json
EMPTY, TRAP, ROPE, LADDER, BRICK, STONE, GOLD = 0, 1, 2, 3, 4, 5, 8
W, H, MAX_ROW, MAX_COL = 28, 16, 15, 27

def build(path):
    d = json.load(open(path))
    g = [[EMPTY]*W for _ in range(H)]
    for x in range(W): g[MAX_ROW][x] = STONE
    spawns = []; hero = None
    for py, row in enumerate(d['tiles']):
        for px, v in enumerate(row):
            y = py + 1
            if v == -1: continue
            if v == 6: hero = (px, y); continue
            if v == 7: spawns.append((px, y)); continue
            if v == 9: continue          # hidden exit ladder: empty until gold done
            g[y][px] = v
    return g, hero, spawns

class Guard:
    def __init__(s, x, y): s.x, s.y = x, y

def bg(g, x, y):
    if not (0 <= x < W and 0 <= y < H): return STONE   # out of bounds = solid
    return g[y][x]

def supported(g, gu, others=()):
    if gu.y >= MAX_ROW: return True
    c = bg(g, gu.x, gu.y)
    if c == LADDER or c == ROPE: return True
    for o in others:
        if o is not gu and o.x == gu.x and o.y == gu.y + 1:
            return True          # a live guard below = support (head stacking)
    b = bg(g, gu.x, gu.y + 1)
    return b == STONE or b == BRICK or b == LADDER or b == GOLD

def pseudo(col, row, px, py, gu):
    if row == py: return abs(px - gu.x)          # asm: |PLAYER_COL - GUARD_COL|
    if row > py: return 200 + (row - py)
    return 100 + (py - row)

def find_below(g, col, row, py):
    tmp = row + 1; curr = None
    while tmp <= MAX_ROW:
        below = bg(g, col, tmp + 1)
        if below == BRICK or below == STONE: return tmp
        if bg(g, col, tmp) != EMPTY:
            for dx in (-1, 1):
                if col + dx < 0 or col + dx >= W: continue     # asm: BEQ skips at col 0
                ok = bg(g, col + dx, tmp) == ROPE
                nb = bg(g, col + dx, tmp + 1)
                if nb in (BRICK, STONE, LADDER): ok = True
                if ok:
                    curr = tmp
                    if curr >= py: return curr
                    break
        tmp += 1
    return curr if curr is not None else MAX_ROW

def find_above(g, col, row, py):
    tmp = row
    while tmp > 0 and bg(g, col, tmp) == LADDER:
        if col > 0:
            blocked = bg(g, col - 1, tmp) in (BRICK, STONE, LADDER) or bg(g, col - 1, tmp - 1) == ROPE
            if blocked and tmp - 1 <= py: return tmp - 1
        if col < W - 1:
            blocked = bg(g, col + 1, tmp) in (BRICK, STONE, LADDER) or bg(g, col + 1, tmp - 1) == ROPE
            if blocked and tmp - 1 <= py: return tmp - 1
        if tmp - 1 < 1: return tmp - 1
        tmp -= 1
    return tmp

def same_row(g, gu, px, py):
    if gu.y != py or px == gu.x: return 0
    step = 1 if px > gu.x else -1
    x = gu.x
    while x != px:
        x += step
        c = bg(g, x, gu.y)
        if c in (LADDER, ROPE) or gu.y >= MAX_ROW:
            continue
        b = bg(g, x, gu.y + 1)
        if b == EMPTY or b == TRAP: return 0     # abort: natural pit / false brick
    return step

def limits(g, gu):
    l = r = gu.x
    while l > 0:
        c = bg(g, l - 1, gu.y)
        if c in (BRICK, STONE): break
        if c in (LADDER, ROPE): l -= 1; continue
        if gu.y >= MAX_ROW: l -= 1; continue
        if bg(g, l - 1, gu.y + 1) in (BRICK, STONE, LADDER, GOLD): l -= 1; continue
        l -= 1; break
    while r < MAX_COL:
        c = bg(g, r + 1, gu.y)
        if c in (BRICK, STONE): break
        if c in (LADDER, ROPE): r += 1; continue
        if gu.y >= MAX_ROW: r += 1; continue
        if bg(g, r + 1, gu.y + 1) in (BRICK, STONE, LADDER, GOLD): r += 1; continue
        r += 1; break
    return l, r

def decide(g, gu, px, py):
    d = same_row(g, gu, px, py)
    if d: return 'R' if d > 0 else 'L'
    best, act = 255, '.'
    def take(score, a):
        nonlocal best, act
        if score < best: best, act = score, a
    if gu.y < MAX_ROW and bg(g, gu.x, gu.y + 1) not in (BRICK, STONE):
        take(pseudo(gu.x, find_below(g, gu.x, gu.y, py), px, py, gu), 'D')
    if gu.y > 0 and bg(g, gu.x, gu.y) == LADDER:
        take(pseudo(gu.x, find_above(g, gu.x, gu.y, py), px, py, gu), 'U')
    l, r = limits(g, gu)
    for x in range(l, gu.x):
        if gu.y < MAX_ROW and bg(g, x, gu.y + 1) not in (BRICK, STONE):
            take(pseudo(x, find_below(g, x, gu.y, py), px, py, gu), 'L')
        if gu.y > 0 and bg(g, x, gu.y) == LADDER:
            take(pseudo(x, find_above(g, x, gu.y, py), px, py, gu), 'L')
    for x in range(r, gu.x, -1):
        if gu.y < MAX_ROW and bg(g, x, gu.y + 1) not in (BRICK, STONE):
            take(pseudo(x, find_below(g, x, gu.y, py), px, py, gu), 'R')
        if gu.y > 0 and bg(g, x, gu.y) == LADDER:
            take(pseudo(x, find_above(g, x, gu.y, py), px, py, gu), 'R')
    return act

def step(g, gu, px, py, others=()):
    if not supported(g, gu, others):
        gu.y += 1; return 'fall'
    a = decide(g, gu, px, py)
    def enterable(x, y):
        c = bg(g, x, y)
        if c in (BRICK, STONE) or c == TRAP:  # side entry into false brick blocked
            return False
        for o in others:                      # live guards block side/up entry
            if o is not gu and o.x == x and o.y == y:
                return False
        return True
    if a == 'L' and gu.x > 0 and enterable(gu.x - 1, gu.y): gu.x -= 1
    elif a == 'R' and gu.x < MAX_COL and enterable(gu.x + 1, gu.y): gu.x += 1
    elif a == 'U' and bg(g, gu.x, gu.y) == LADDER and enterable(gu.x, gu.y - 1) and bg(g, gu.x, gu.y - 1) != TRAP:
        gu.y -= 1
    elif a == 'D' and gu.y < MAX_ROW and bg(g, gu.x, gu.y + 1) not in (BRICK, STONE, TRAP):
        if not any(o is not gu and o.x == gu.x and o.y == gu.y + 1 for o in others):
            gu.y += 1
        else: a += '.'
    else: a += '.'
    return a

def trace(lvl, player, label, ticks=400, show=()):
    g, hero, spawns = build(lvl)
    px, py = player
    guards = [Guard(x, y) for x, y in spawns]
    print(f'--- {label}: player .lvl({px},{py-1}) sim({px},{py}) ---')
    seq = []
    for t in range(ticks):
        for gu in guards: step(g, gu, px, py, guards)
        seq.append(tuple((gu.x, gu.y) for gu in guards))
        if t in show: print(f'  t={t:3d}', [(gu.x, gu.y) for gu in guards])
    for gi in range(len(guards)):
        s = [h[gi] for h in seq]
        tail = s[-240:]
        cyc = None
        for p in range(10, 200):
            if all(tail[i] == tail[i-p] for i in range(p, len(tail))):
                cyc = tail[-p:]; break
        wp = [s[0]]
        for q in s[1:]:
            if q != wp[-1]: wp.append(q)
        if cyc:
            cw = [cyc[0]]
            for q in cyc[1:]:
                if q != cw[-1]: cw.append(q)
            print(f'  g{gi} CYCLE len={len(cyc)} cells={len(set(cyc))} waypoints={cw[:18]}')
        else:
            print(f'  g{gi} no cycle; tail waypoints={wp[-12:]}')

if __name__ == '__main__':
    # Level-9 regression: run from the repo root, e.g.  python3 tools/guard_ai_sim.py
    L = 'LEVELS/lvl_9.lvl'
    # The observed patrol loop: player hides hanging on the bottom tube.
    trace(L, (22, 12), 'LOOP player hangs bottom tube (our 21,11)', show=(60, 200, 380))
    # Bots block the tower passage when the player stands on the very bottom row.
    trace(L, (22, 14), 'BLOCKADE player at bottom row (our 22,13)', show=(30, 100, 190))
    # Player at spawn: all three drop through the false-brick strip at once.
    trace(L, (8, 14), 'SPAWN player static at start', show=(24, 240))
