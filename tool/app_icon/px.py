"""Flat art on a 72x72 grid: layers painted back to front, each with its own outline. Saves PNGs and looping GIFs.

From the app-icon skill, which explains the style. Added here: showing more of the scene than the icon, and white
shapes for themed icons.
"""
import math, multiprocessing, struct, zlib
from collections import Counter
N = 72
rgb = lambda h: tuple(int(h[i:i+2], 16) for i in (1, 3, 5))
class Art:
    """scale 1 is pixel art; a larger scale draws the same shapes smoothly, with the outline still one cell wide.

    The icon is cells 0 to 72 each way; left, top, w and h show more of the scene. flat draws white shapes with black
    gaps for outlines, line cells wide.
    """
    def __init__(s, bg, scale=1, left=0, top=0, w=N, h=N, flat=False, line=1):
        s.k, s.left, s.top, s.w, s.h, s.flat = scale, left, top, w*scale, h*scale, flat
        s.zoom, s.frm, s.to = 1, (0, 0), (0, 0)    # layers can be enlarged about a point and moved
        s.p = [['#000000' if flat else bg(*s.at(x, y)) for x in range(s.w)] for y in range(s.h)]
        k = round(scale*line); r = range(-k, k+1)
        s.ring = [(a, b) for a in r for b in r if (a or b) and a*a+b*b <= k*k]
    def at(s, x, y): return (x+.5)/s.k+s.left, (y+.5)/s.k+s.top
    def layer(s, shape, paint, outline='#1b0d06', box=None, flat='#ffffff'):
        """box: (left, top, right, bottom) the shape stays inside; only saves time."""
        if s.flat:
            if not outline: return    # shadows and flat details
            outline, paint = '#000000', lambda x, y: flat
        view = lambda x, y: ((x-s.to[0])/s.zoom+s.frm[0], (y-s.to[1])/s.zoom+s.frm[1])
        inside, colour = (lambda x, y: shape(*view(x, y))), (lambda x, y: paint(*view(x, y)))
        k, w, h = s.k, s.w, s.h
        x0, y0, x1, y1 = -k, -k, w+k, h+k
        if box:
            out = lambda v, i: int(((v-s.frm[i])*s.zoom+s.to[i]-(s.left, s.top)[i])*k)
            x0, y0, x1, y1 = max(x0, out(box[0], 0)), max(y0, out(box[1], 1)), min(x1, out(box[2], 0)+1), min(y1, out(box[3], 1)+1)
        m = {(x, y) for y in range(y0, y1) for x in range(x0, x1) if inside(*s.at(x, y))}
        if outline:
            rim = [q for q in m if any((q[0]+a, q[1]+b) not in m for a, b in ((1, 0), (-1, 0), (0, 1), (0, -1)))]
            for x, y in rim:
                for a, b in s.ring:
                    q = (x+a, y+b)
                    if q not in m and 0 <= q[0] < w and 0 <= q[1] < h: s.p[q[1]][q[0]] = outline
        for x, y in m:
            if 0 <= x < w and 0 <= y < h: s.p[y][x] = colour(*s.at(x, y))
    def rows(s):
        # pixel art keeps hard pixels; smooth art is averaged 2x2 so its edges aren't jagged
        if s.k == 1: return [[rgb(c) for c in r for _ in range(8)] for r in s.p for _ in range(8)]
        q = [[rgb(c) for c in r] for r in s.p]
        return [[tuple(sum(v)//4 for v in zip(q[y][x], q[y][x+1], q[y+1][x], q[y+1][x+1])) for x in range(0, s.w-1, 2)] for y in range(0, s.h-1, 2)]
    def save(s, f): save_png(f, s.rows())
    def part(s, left, top, w, h, wide, high):
        """The w by h cells from (left, top), averaged down to wide by high pixels."""
        def spans(n, size, start):
            ends = [start+i*size/n for i in range(n+1)]
            return [[(j, min(j+1, b)-max(j, a)) for j in range(int(a), math.ceil(b-1e-9))] for a, b in zip(ends, ends[1:])]
        q = [[rgb(c) for c in r] for r in s.p]; rows = []
        xs, ys = spans(wide, w*s.k, (left-s.left)*s.k), spans(high, h*s.k, (top-s.top)*s.k)
        area = w*s.k/wide*h*s.k/high
        for sy in ys: rows.append([tuple(round(sum(q[y][x][i]*wx*wy for y, wy in sy for x, wx in sx)/area) for i in range(3)) for sx in xs])
        return rows

def save_png(f, rows):
    raw = b''.join(b'\0'+b''.join(map(bytes, r)) for r in rows); size = len(rows[0]), len(rows)
    ch = lambda t, d: struct.pack('>I', len(d))+t+d+struct.pack('>I', zlib.crc32(t+d))
    head = struct.pack('>IIBBBBB', *size, 8, 6 if len(rows[0][0]) == 4 else 2, 0, 0, 0)
    open(f, 'wb').write(b'\x89PNG\r\n\x1a\n'+ch(b'IHDR', head)+ch(b'IDAT', zlib.compress(raw, 9))+ch(b'IEND', b''))

CLEAR = 255
def _lzw(px):
    out, bits, held, width, nxt, table = bytearray(), 0, 0, 9, 258, {}
    def put(code):
        nonlocal bits, held
        bits |= code << held; held += width
        while held >= 8: out.append(bits & 255); bits >>= 8; held -= 8
    put(256); run = px[0]
    for p in px[1:]:
        k = run << 8 | p
        if k in table: run = table[k]; continue
        put(run)
        if nxt < 4096:
            table[k] = nxt
            if nxt == 1 << width: width += 1
            nxt += 1
        else: put(256); table, nxt, width = {}, 258, 9
        run = p
    put(run); put(257)
    if held: out.append(bits & 255)
    return bytes(out)
def _frame(job):
    now, last, size, ms = job    # only the box that changed is stored
    ys = [y for y in range(size) if not last or now[y] != last[y]] or [0]
    xs = [x for y in ys for x in range(size) if not last or now[y][x] != last[y][x]] or [0]
    x0, x1, y0, y1 = min(xs), max(xs)+1, min(ys), max(ys)+1
    data = _lzw([CLEAR if last and now[y][x] == last[y][x] else now[y][x] for y in range(y0, y1) for x in range(x0, x1)])
    return (b'\x21\xf9\x04\x05'+struct.pack('<H', ms//10)+bytes([CLEAR, 0, 0x2c])+struct.pack('<4H', x0, y0, x1-x0, y1-y0)+b'\0\x08'
            + b''.join(bytes([len(data[i:i+255])])+data[i:i+255] for i in range(0, len(data), 255))+b'\0')
def save_loop(f, draw, frames, ms):
    """draw(t) -> Art for t from 0 up to 1; draw(0) must be the icon. Writes f (.gif) and its first frame (.png), both cropped to a circle."""
    global _draw; _draw = draw
    with multiprocessing.get_context('fork').Pool(12) as pool:
        pics = pool.map(_rows, [i/frames for i in range(frames)], 1)
        size = len(pics[0]); mid = (size-1)/2
        inside = [[math.hypot(x-mid, y-mid) <= size/2 for x in range(size)] for y in range(size)]
        save_png(f[:-4]+'.png', [[c+(255 if inside[y][x] else 0,) for x, c in enumerate(r)] for y, r in enumerate(pics[0])])
        apart = lambda a, b: sum((i-j)**2 for i, j in zip(a, b)); palette = []; seen = Counter(c for p in pics for r in p for c in r)
        for c, _ in seen.most_common():
            if len(palette) < CLEAR and all(apart(c, p) > 60 for p in palette): palette.append(c)
        index = {c: min(range(len(palette)), key=lambda i: apart(palette[i], c)) for c in seen}
        nums = [[[index[c] if inside[y][x] else CLEAR for x, c in enumerate(r)] for y, r in enumerate(p)] for p in pics]
        body = pool.map(_frame, [(n, nums[i-1] if i else None, size, ms) for i, n in enumerate(nums)], 1)
    table = b''.join(map(bytes, palette+[(0, 0, 0)]*(256-len(palette))))
    open(f, 'wb').write(b'GIF89a'+struct.pack('<HH', size, size)+b'\xf7\xff\0'+table+b'\x21\xff\x0bNETSCAPE2.0\x03\x01\0\0\0'+b''.join(body)+b'\x3b')
def _rows(t): return _draw(t).rows()
