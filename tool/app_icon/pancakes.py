"""Kitchen Command's icon: pancakes on a sunny morning, and how they move while loading."""
import copy, math
from px import Art
el = lambda x, y, cx, cy, rx, ry: ((x-cx)/rx)**2+((y-cy)/ry)**2
# a sunny morning: window light across the wall, long shadows to the right
def bg(x, y):
    if y < 41:
        u, v = x-4-(y*.0), y+x*.32    # the window's light falls at a slant
        pane = (2 < u < 24 or 27 < u < 49) and (3 < v-6 < 21 or 24 < v-6 < 44)
        return '#d8efd9' if pane else '#93cfc9'
    if y < 42.2: return '#b9452f'
    u = ((x-36)/(y-22)*2.6+40.3) % 1
    return '#fff0d2' if u < .24 else '#ee7a55'
RY = 6.6
STEPS, ROUND = 20, 2.4
def cake(A, cx, top, rx, h):
    # a stack of thin ellipses, widest in the middle: one rounded shape, so outline and bands curve together
    rings = []
    for i in range(STEPS+1):
        t = i/STEPS; w = rx+1.2-ROUND*(1-math.sqrt(1-(2*t-1)**2)); rings.append((t, top+h*t, w, RY*w/rx))
    def level(x, y):
        if abs(x-cx) > rx+1.3 or not top-RY-1 < y < top+h+RY+1: return None
        return next((t for t, cy, w, ry in rings if el(x, y, cx, cy, w, ry) < 1), None)    # the highest ring here is the one we see
    def col(x, y):
        t, s = level(x, y), (x-cx)/rx
        if t == 0:
            e = el(x, y, cx, top, rings[0][2], rings[0][3])
            return '#f2b65e' if e > .8 else '#d9893a' if e < .62 else '#e59f49'
        if t < .24: return '#e09a45' if s < .4 else '#c27a30'
        if t > .8: return '#b5682a' if s < .4 else '#94501f'
        return '#fff0c6' if s < -.1 else '#fbdd9e' if s < .5 else '#e6b970'
    A.layer(lambda x, y: level(x, y) is not None, col, '#4a200c')
# syrup: pool on top, then drips of different lengths over the front edge
TOP = (35.4, 29, 21.8)
DRIPS = [(22.4, 2, 43), (30, 2.5, 51.5), (37, 1.8, 41.5), (43.8, 2.4, 48.5), (49.4, 1.7, 39.5)]
edge = lambda x: 29+RY*math.sqrt(max(0, 1-((x-TOP[0])/TOP[2])**2))
lip = lambda x: 29.6+5.6*math.sqrt(max(0, 1-((x-35.4)/18.6)**2))    # where the syrup turns over the front
# The moving parts. t runs from 0 to 1 and both ends are the icon. The longest drip swells, lets go of a drop, springs
# back and slowly refills; the drop lands in the syrup on the plate. The butter slides a little and settles back.
LETS_GO, LANDS = .42, .62
ease = lambda u: (lambda v: v*v*(3-2*v))(min(1, max(0, u)))
def flow(t):
    """Each drip's centre, half-width, end, tip radius and how pinched its neck is."""
    drips = [(cx, w, end, w, 0) for cx, w, end in DRIPS]
    cx, w, end = DRIPS[1]
    if t < LETS_GO: full = ease(t/LETS_GO); drips[1] = (cx, w, end+3.4*full, w+.6*full, .5*ease((t-.22)/(LETS_GO-.22)))
    else: back = 1-ease((t-LETS_GO)/(.95-LETS_GO)); drips[1] = (cx, w, end-2*back, w-.3*back, 0)
    return drips
def moving(A, t):
    drips = flow(t); slide = 1.3*math.sin(2*math.pi*t)*math.sin(math.pi*t)
    # the falling drop, drawn first so the puddle swallows it
    u = (t-LETS_GO)/(LANDS+.04-LETS_GO)
    if 0 <= u < 1:
        dx, dy = DRIPS[1][0], 52.6+10.9*(.3*u+.7*u*u)
        drop = lambda x, y: math.hypot(x-dx, y-dy) < 2.1 or (dy-4.4 < y < dy and abs(x-dx) < 2*((y-dy+4.4)/4.4)**1.2)
        A.layer(drop, lambda x, y: '#ffc061' if math.hypot(x-dx+.8, (y-dy)/1.5) < .75 else '#8f3d10' if x > dx+.95 else '#c4661c', '#4a200c', (26, dy-6, 34, dy+4))
    # the puddle on the plate: it spreads and a ring runs outwards when the drop lands
    h = min(1, max(0, (t-LANDS)/(1-LANDS))); wave = math.sin(math.pi*h)*(1-h)*1.6
    LOBES = [(30, 63.2, 5.4+wave*.7, 1.75+wave*.15), (33.6, 63.5, 3.4+wave*.5, 1.2)]
    puddle = lambda x, y: any(el(x, y, *l) < 1 for l in LOBES)
    def pool(x, y):
        ring = el(x, y, 30, 63, 1+3.6*h, .35+1.1*h)
        if 0 < h < .7 and .5 < ring < 1: return '#ffb350'
        if el(x, y, 27.6, 62.6, 1.5, .42) < 1: return '#ffc061'
        return '#c96d20' if puddle(x, y+.8) else '#9c4812'
    A.layer(puddle, pool, '#4a200c', (14, 57, 51, 68), flat='#8c8c8c')
    def syrup(x, y):
        if el(x, y, 35.4, 29, 18.3, 5.1) < 1: return True
        for cx, w, end, tip, pinch in drips:
            flare = (2.4 if 25 < cx < 48 else 1)*max(0, 1-(y-edge(cx)+1)/5)**1.5
            if edge(cx)-4 < y < end-tip and abs(x-cx) < w*(1-pinch*math.exp(-((y-end+2.3*tip)/1.7)**2))+flare: return True
            if math.hypot(x-cx, y-(end-tip)) < tip: return True
        return False
    def syrupc(x, y):
        for cx, w, end, tip, pinch in drips:
            if y > lip(x) and abs(x-cx) < w+1.6:
                return '#ffc061' if math.hypot(x-cx+w*.42, y-min(max(y, edge(cx)+2), end-w*1.3)) < w*.3+.05 else '#8f3d10' if x > cx+w*.45 else '#c4661c'
        e = el(x, y, 35.4, 29, 18.3, 5.1)
        return '#ffb350' if .5 < e < .85 and 36 < x < 51 and y < 27.5 else '#ac5216' if y > 29 and el(x, y, 35.4, 28, 18.3, 4.6) > 1 else '#c96d20'
    A.layer(syrup, syrupc, '#4a200c', (14, 21, 57, 61), flat='#8c8c8c')
    # butter, half melted
    A.layer(lambda x, y: el(x, y, 29, 28.2, 9, 3) < 1, lambda x, y: '#ffd564', None, (18, 23, 40, 33))
    def butter(x, y): return 22 <= x <= 36 and max(20.4, 20.4+abs(x-29)*.36-.1) <= y <= 28.9-abs(x-29)*.36 + (0 if abs(x-29) < 7 else -9)
    def pat(x, y): return '#fff6c4' if y < 25.6-abs(x-29)*.36 else '#ffdf7a' if x < 29 else '#f0b73e'
    A.layer(lambda x, y: butter(x-slide, y), lambda x, y: pat(x-slide, y), '#4a200c', (18, 17, 41, 32))

def still(scale=1, **view):
    """What never moves: the place, the plate and the pancakes."""
    A = Art(bg, scale, **view)
    A.zoom, A.frm, A.to = 1.1, (36, 44), (35.5, 40.5)
    # the stack's shadow, thrown right across the cloth
    A.layer(lambda x, y: el(x, y, 50, 60, 33, 8.5) < 1, lambda x, y: '#c4523a', None)
    # plate
    A.layer(lambda x, y: min(el(x, y, 36, 57.5, 31, 9), el(x, y, 36, 59.5, 30, 8.6)) < 1,
            lambda x, y: '#9fb3c4' if el(x, y, 36, 57.5, 31, 9) >= 1 else '#fffaf0' if el(x, y, 36, 57.5, 31, 9) > .8 and x < 44 else '#e6e2dc' if el(x, y, 36, 57.5, 31, 9) > .66 else '#c9ced4')
    for c in ((36.6, 50, 23, 5.8), (35, 43, 22.4, 5.9), (36.6, 36, 22, 5.8), (35.4, 29, 21.8, 6)): cake(A, *c)
    return A
def frame(A, t=0):
    """still() at t, from 0 to 1 round the loop. 0 is the icon."""
    B = copy.copy(A); B.p = [r[:] for r in A.p]; moving(B, t)
    return B
