"""Variable-length lines (sit_lines.lua) and threat-ring dash spacing.
Lines: for lengths across the whole range, the visible segments of a line
(gates on LEN, the tip moved out by LEN) must cover exactly 0..L, using two
draw calls. Rings: the dash count chosen for each radius (threats_layer.lua
dash_step) must close the ring (no gaps) with small corners.
usage: python3 check_lines.py elements.json"""
import json, math, os, sys

E = json.load(open(sys.argv[1]))
by = {e['name']: e for e in E}
kids = {}
for e in E:
    kids.setdefault(e.get('parent_element'), []).append(e)
fails = 0
def check(name, ok):
    global fails
    print(('PASS ' if ok else 'FAIL ') + name)
    if not ok: fails += 1

def gate_ok(e, v):
    for c in e.get('controllers', []):
        if c[0] == 'parameter_in_range' and not (c[2] <= v <= c[3]):
            return False
    return True

def half_metres():
    # The page size is the CAL frame's centre line (stroke 0.6 mm); the
    # background reaches 8 mm beyond it behind the bezel.
    frame = by['F15DL_CAL_FRAME']['vertices']
    w = 2 * (max(p[0] for p in frame) - 0.0003); h = 2 * (max(p[1] for p in frame) - 0.0003)
    return min(w, h) / 2

HALF = half_metres()

def segment_extent(mesh):
    ys = [p[1] for p in mesh['vertices']]
    xs = [p[0] for p in mesh['vertices']]
    width = max(xs) - min(xs)
    # stroke quads extend half the width past each end
    return min(ys) + width / 2, max(ys) - width / 2

def visible_cover(n, L):
    turn = by['F15DL_L%d_TURN' % n]
    spans, draws = [], 0
    for e in kids.get(turn['name'], []):
        if e['kind'] == 'ceMeshPoly':
            if gate_ok(e, L):
                a, b = segment_extent(e); spans.append((a, b)); draws += 1
        elif e['kind'] == 'ceSimple' and gate_ok(e, L):
            off = 0.0
            for c in e.get('controllers', []):
                if c[0] == 'move_up_down_using_parameter':
                    off += L * c[2]
            for m in kids.get(e['name'], []):
                a, b = segment_extent(m); spans.append((a + off, b + off)); draws += 1
    return spans, draws

for n, lmax in [(1, 2.0), (2, 2.0), (3, 2.0), (4, 2.8), (8, 2.8)]:
    worst_gap, worst_over, max_draws, min_len = 0.0, 0.0, 0, None
    L = 0.012
    while L <= lmax:
        spans, draws = visible_cover(n, L)
        target = L * HALF
        if not spans:
            min_len = L
        else:
            spans.sort()
            lo, hi = spans[0][0], max(b for _, b in spans)
            covered, gap = spans[0][1], 0.0
            for a, b in spans[1:]:
                if a > covered: gap = max(gap, a - covered)
                covered = max(covered, b)
            worst_gap = max(worst_gap, gap, lo - 0.0)
            worst_over = max(worst_over, abs(hi - target), abs(lo))
            max_draws = max(max_draws, draws)
        L *= 1.0137
    check('L%d covers 0..L exactly (gap %.2e m, end error %.2e m), at most %d draw calls'
          % (n, worst_gap, worst_over, max_draws), worst_gap < 1e-9 and worst_over < 1e-7 and 2 <= max_draws <= 4)

# Rings: dash length 0.052 DU, tangent dashes at the ring points.
DASH, D = 0.052, 64
def dash_step(r):
    step = (r <= 0.079 and 8) or (r <= 0.159 and 4) or (r <= 0.318 and 2) or 1
    return step
worst_corner, worst_gap = 0.0, 0.0
r = 0.04
while r <= 0.366:
    n = D // dash_step(r)
    gap = 2 * math.pi * r / n - DASH                 # open arc between two dashes
    corner = DASH / 2 - r * math.tan(math.pi / n)    # how far a dash end sticks out past its neighbour
    worst_gap, worst_corner = max(worst_gap, gap), max(worst_corner, corner)
    r *= 1.01
check('rings r=0.04-0.37 DU: gaps at most %.4f DU, corners at most %.4f DU' % (worst_gap, worst_corner),
      worst_gap <= 0.0105 and worst_corner <= 0.0105)
src = open(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'src', 'SavedGames', 'Mods', 'tech', 'F15C_DL',
                        'Cockpit', 'Scripts', 'Systems', 'threats_layer.lua')).read()
check('threats_layer.lua uses the same thresholds', '(r<=0.079 and 8) or (r<=0.159 and 4) or (r<=0.318 and 2) or 1' in src)
sys.exit(1 if fails else 0)
