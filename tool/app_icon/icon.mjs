// Draws every app icon file, from the repo root: `node tool/app_icon/icon.mjs`
//
// One small 3D scene (a cookbook with a raised pot on its cover) is ray-marched
// in Android's 108dp adaptive-icon units. Launchers show only the central 72dp,
// cropped to any shape, so everything that matters stays inside its circle.
import fs from 'node:fs';
import zlib from 'node:zlib';
import { fileURLToPath } from 'node:url';

const ROOT = fileURLToPath(new URL('../../', import.meta.url));
const RES = `${ROOT}android/app/src/main/res/`;
const FULL = 108, VISIBLE = 72;
const DENSITIES = { mdpi: 1, hdpi: 1.5, xhdpi: 2, xxhdpi: 3, xxxhdpi: 4 };

// ---- vectors and shapes ----
const dot = (a, b) => a[0] * b[0] + a[1] * b[1] + a[2] * b[2];
const norm = (a) => { const l = Math.hypot(...a); return a.map((v) => v / l); };
const cross = (a, b) => [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]];
const sub = (a, b) => a.map((v, i) => v - b[i]);
const along = (p, d, t) => p.map((v, i) => v + d[i] * t);
const rotX = ([x, y, z], a) => { const c = Math.cos(a), s = Math.sin(a); return [x, y * c - z * s, y * s + z * c]; };
const rotY = ([x, y, z], a) => { const c = Math.cos(a), s = Math.sin(a); return [x * c - z * s, y, x * s + z * c]; };
/** Distance to a box (or, with two numbers, a rectangle) of half-size `h` with corners of radius `r`. */
const box = (p, h, r) => {
  const q = p.map((v, i) => Math.abs(v) - h[i] + r);
  return Math.hypot(...q.map((v) => Math.max(v, 0))) + Math.min(Math.max(...q), 0) - r;
};
const ellipse = (x, y, a, b) => {
  const k = Math.hypot(x / a, y / b), g = Math.hypot(x / a ** 2, y / b ** 2);
  return g < 1e-6 ? -Math.min(a, b) : k * (k - 1) / g;
};

// ---- the scene: x right, y up, z towards the camera ----
const EYE = [0, 17, 35], TARGET = [0.35, 5.5, 0], FOCAL = 154;
const LIGHT = norm([-0.62, 1, 0.5]), SUN = [1.092, 1.05, 0.966], AMBIENT = [0.52, 0.4, 0.3];
const TERRACOTTA = '#cf4529', GROOVE = '#9c3019', GOLD = '#f5b83a', CREAM = '#fff1d8', TEAL = '#1f7f7a', SAFFRON = '#f6b435';
const PAGE = '#fff6e4', PAGE_EDGE = '#e4d0ae';

const W = 4.6, H = 5.9, D = 1.5;    // the book's half width, height and depth
const CENTRE = [0, 6.1, 0], REACH = 8.5;    // the whole book is within REACH of its centre
const inBook = (p) => rotX(rotY(sub(p, CENTRE), -0.42), 0.1);    // its front faces +z
const MIDDLE = 0.4;    // of the cover, right of the spine's groove
const inGroove = (x, width) => Math.abs(x + W - 1.05) < width;

function pot(u, v) {
  const body = box([u, v + 0.62], [1.95, 0.95], 0.5), lid = Math.max(ellipse(u, v - 0.6, 1.95, 1), 0.6 - v);
  const knob = Math.hypot(u, v - 1.8) - 0.38, handles = box([Math.abs(u) - 2.2, v + 0.12], [0.5, 0.24], 0.2);
  return Math.min(body, lid, knob, handles);
}

const OBJECTS = {
  cover: {
    gloss: 0.25,
    distance: ([x, y, z]) => Math.min(
      box([x, y, z - D], [W, H, 0.24], 0.16), box([x, y, z + D], [W, H, 0.24], 0.16), box([x + W - 0.15, y, z], [0.42, H, D + 0.24], 0.35)),
    colour([x, y, z]) {
      if (z < D + 0.12) return TERRACOTTA;
      if (inGroove(x, 0.1)) return GROOVE;
      const frame = Math.abs(box([x - MIDDLE, y], [W - 1.15, H - 0.65], 0.5)) < 0.085;
      const title = Math.abs(y + H - 1.75) < 0.2 && Math.abs(x - MIDDLE) < 1.9;
      return frame || title ? GOLD : TERRACOTTA;
    },
  },
  pages: {
    gloss: 0,
    distance: ([x, y, z]) => box([x + 0.05, y, z], [W - 0.28, H - 0.3, D - 0.1], 0),
    colour: ([, , z]) => (Math.floor((z + 9) / 0.3) % 2 ? PAGE : PAGE_EDGE),
  },
  pot: {
    gloss: 0.5,
    distance([x, y, z]) {
      const size = 1.12, r = 0.16;
      const a = pot((x - MIDDLE) / size, (y + 0.1) / size) * size + r, b = Math.abs(z - D - 0.35) - 0.32 + r;
      return Math.min(Math.max(a, b), 0) + Math.hypot(Math.max(a, 0), Math.max(b, 0)) - r;
    },
    colour: () => CREAM,
  },
  ribbon: {
    gloss: 0.3,
    distance([x, y, z]) {
      const u = x - W + 1.75, v = y - H + 1.7, notch = (0.6 - Math.abs(u) * 0.85 - v - 1.95) * 0.7;
      const front = Math.max(box([u, v, z - D - 0.34], [0.72, 1.95, 0.1], 0.05), notch);
      return Math.min(front, box([u, y - H - 0.14, z - D / 2 - 0.1], [0.72, 0.1, D / 2 + 0.34], 0.05));
    },
    colour: () => TEAL,
  },
};
const PARTS = Object.entries(OBJECTS).map(([name, o]) => ({ name, ...o }));

function nearest(p) {
  const q = inBook(p);
  let d = 99, part;
  for (const o of PARTS) { const e = o.distance(q); if (e < d) { d = e; part = o; } }
  return { d, part };
}

// ---- light ----
const forward = norm(sub(TARGET, EYE)), right = norm(cross(forward, [0, 1, 0])), up = cross(right, forward);
/** What the camera sees at (x, y) dp: a point, and which part it's on (none for the table). */
function look(x, y) {
  const dir = norm(forward.map((v, i) => v + right[i] * (x - FULL / 2) / FOCAL - up[i] * (y - FULL / 2) / FOCAL));
  for (let i = 0, t = 0.02; i < 220 && t < 90; i++) {
    const p = along(EYE, dir, t), far = Math.hypot(...sub(p, CENTRE)) - REACH;
    if (far > 0.5) { t += far; continue; }    // skips empty space
    const { d, part } = nearest(p);
    if (d < 0.008) return { p, dir, part };
    t += d * 0.8;
  }
  const p = along(EYE, dir, -EYE[1] / dir[1]);
  return { p: [p[0], 0.01, p[2]], dir };
}
function normalAt(part, p) {
  return norm([0, 1, 2].map((i) => {
    const a = [...p], b = [...p]; a[i] += 0.02; b[i] -= 0.02;
    return part.distance(inBook(a)) - part.distance(inBook(b));
  }));
}
/** 1 in full sun, 0 in shadow, in between near a shadow's edge. */
function sunlight(p) {
  // a ray that passes well clear of the book is in full sun
  const c = sub(CENTRE, p), ahead = Math.max(0, dot(c, LIGHT));
  if (Math.hypot(...sub(c, LIGHT.map((v) => v * ahead))) > REACH + 3) return 1;
  let k = 1;
  for (let i = 0, t = 0.12; i < 100 && t < 27; i++) {
    const { d } = nearest(along(p, LIGHT, t));
    if (d < 0.005) return 0;
    k = Math.min(k, 9 * d / t);
    t += Math.max(0.08, d * 0.85);
  }
  return k * k * (3 - 2 * k);
}
/** How open a point is to the sky: darker in corners and where things touch. */
function openness(p, n) {
  if (Math.hypot(...sub(p, CENTRE)) > REACH + 1.6) return 1;
  let shut = 0;
  for (const [h, weight] of [[0.3, 0.9], [0.8, 0.45], [1.6, 0.2]]) shut += (h - Math.min(h, nearest(along(p, n, h)).d)) * weight;
  return Math.max(0.35, 1 - shut);
}
const linear = (hex) => [1, 3, 5].map((i) => (parseInt(hex.slice(i, i + 2), 16) / 255) ** 2.2);
function shade(x, y) {
  const { p, dir, part } = look(x, y), n = part ? normalAt(part, p) : [0, 1, 0];
  const facing = Math.max(0, dot(n, LIGHT)), sun = facing && sunlight(along(p, n, 0.04));
  const shine = part ? part.gloss * sun * Math.max(0, dot(n, norm(sub(LIGHT, dir)))) ** 60 : 0;
  const rim = part ? 0.12 * (1 - Math.max(0, -dot(n, dir))) ** 3 : 0, sky = openness(p, n) * (0.775 + 0.225 * n[1]);
  const base = linear(part ? part.colour(inBook(p)) : SAFFRON);
  return { part, light: base.map((v, i) => Math.min(1, v * (SUN[i] * facing * sun + AMBIENT[i] * sky + rim) + shine)) };
}

// ---- pictures ----
class Picture {
  constructor(size) { this.size = size; this.data = new Uint8Array(size * size * 4); }
  set(x, y, rgba) { this.data.set(rgba, (y * this.size + x) * 4); }
  get(x, y) { const i = (y * this.size + x) * 4; return this.data.subarray(i, i + 4); }
  middle(size) {
    const out = new Picture(size), o = (this.size - size) / 2;
    for (let y = 0; y < size; y++) for (let x = 0; x < size; x++) out.set(x, y, this.get(x + o, y + o));
    return out;
  }
  /** Shrinks by averaging. */
  scale(size) {
    const out = new Picture(size), k = this.size / size;
    for (let y = 0; y < size; y++) for (let x = 0; x < size; x++) {
      const sum = [0, 0, 0, 0], x1 = (x + 1) * k, y1 = (y + 1) * k;
      for (let j = Math.floor(y * k); j < y1 - 1e-9; j++) for (let i = Math.floor(x * k); i < x1 - 1e-9; i++) {
        const w = (Math.min(i + 1, x1) - Math.max(i, x * k)) * (Math.min(j + 1, y1) - Math.max(j, y * k)) / (k * k);
        this.get(i, j).forEach((v, n) => { sum[n] += v * w; });
      }
      out.set(x, y, sum.map(Math.round));
    }
    return out;
  }
  round(radius) {
    const r = radius * this.size;
    for (let y = 0; y < this.size; y++) for (let x = 0; x < this.size; x++) {
      const [dx, dy] = [x + 0.5, y + 0.5].map((c) => Math.max(r - c, c - (this.size - r), 0));
      this.data[(y * this.size + x) * 4 + 3] = 255 * Math.max(0, Math.min(1, r - Math.hypot(dx, dy) + 0.5));
    }
    return this;
  }
  save(file, { alpha = true } = {}) {
    const n = alpha ? 4 : 3, row = this.size * n + 1, raw = Buffer.alloc(row * this.size), head = Buffer.alloc(13);
    for (let y = 0; y < this.size; y++) for (let x = 0; x < this.size; x++) raw.set(this.get(x, y).subarray(0, n), y * row + 1 + x * n);
    head.writeUInt32BE(this.size, 0); head.writeUInt32BE(this.size, 4); head[8] = 8; head[9] = alpha ? 6 : 2;
    const chunk = (type, data) => {
      const body = Buffer.concat([Buffer.from(type), data]), out = Buffer.alloc(body.length + 8);
      out.writeUInt32BE(data.length, 0); body.copy(out, 4); out.writeUInt32BE(crc32(body), body.length + 4);
      return out;
    };
    fs.writeFileSync(file, Buffer.concat([
      Buffer.from('\x89PNG\r\n\x1a\n', 'latin1'), chunk('IHDR', head), chunk('IDAT', zlib.deflateSync(raw, { level: 9 })), chunk('IEND', Buffer.alloc(0))]));
  }
}
function crc32(bytes) {
  let c = ~0;
  for (const b of bytes) { c ^= b; for (let k = 0; k < 8; k++) c = c & 1 ? (c >>> 1) ^ 0xedb88320 : c >>> 1; }
  return ~c >>> 0;
}

/** The middle `dp` of the scene, `size` pixels across. Only edges get extra samples. */
function draw(size, dp) {
  const at = (x, y) => [x, y].map((v) => (FULL - dp) / 2 + v * dp / size), grid = [], out = new Picture(size);
  for (let y = 0; y < size; y++) for (let x = 0; x < size; x++) grid.push(shade(...at(x + 0.5, y + 0.5)));
  const seen = (x, y) => grid[Math.max(0, Math.min(size - 1, y)) * size + Math.max(0, Math.min(size - 1, x))];
  for (let y = 0; y < size; y++) for (let x = 0; x < size; x++) {
    const { part, light } = seen(x, y), near = [seen(x + 1, y), seen(x - 1, y), seen(x, y + 1), seen(x, y - 1)];
    let c = light;
    if (near.some((q) => q.part !== part || q.light.some((v, i) => Math.abs(v - light[i]) > 0.06))) {
      const more = [[0.13, 0.38], [0.63, 0.13], [0.38, 0.88], [0.88, 0.63]].map(([i, j]) => shade(...at(x + i, y + j)).light);
      c = [0, 1, 2].map((i) => more.reduce((sum, m) => sum + m[i] / more.length, 0));
    }
    out.set(x, y, [...c.map((v) => Math.round(255 * v ** (1 / 2.2))), 255]);
  }
  return out;
}
/** For Android 13+ themed icons, which use only the alpha: the cover, with the rest cut out of it. */
function drawMonochrome(size) {
  const out = new Picture(size), SAMPLES = 3;
  for (let y = 0; y < size; y++) for (let x = 0; x < size; x++) {
    let n = 0;
    for (let j = 0; j < SAMPLES; j++) for (let i = 0; i < SAMPLES; i++) {
      const { p, part } = look((x + (i + 0.5) / SAMPLES) * FULL / size, (y + (j + 0.5) / SAMPLES) * FULL / size);
      if (part?.name === 'cover' && !inGroove(inBook(p)[0], 0.2)) n++;
    }
    out.set(x, y, [255, 255, 255, Math.round(255 * n / SAMPLES ** 2)]);
  }
  return out;
}

// ---- the files ----
const layer = draw(FULL * 4, FULL), shown = layer.middle(VISIBLE * 4), monochrome = drawMonochrome(FULL * 4);
for (const [name, density] of Object.entries(DENSITIES)) {
  const dir = `${RES}mipmap-${name}/`;
  // Android 8+: the whole scene is one layer, so the book and its shadow move together.
  layer.scale(FULL * density).save(`${dir}ic_launcher_foreground.png`, { alpha: false });
  monochrome.scale(FULL * density).save(`${dir}ic_launcher_monochrome.png`);
  shown.scale(48 * density).round(0.2).save(`${dir}ic_launcher.png`);    // Android 7, which has no adaptive icons
}
const ground = '#' + [...layer.get(0, 0).subarray(0, 3)].map((v) => v.toString(16).padStart(2, '0')).join('').toUpperCase();
const NOTE = '<?xml version="1.0" encoding="utf-8"?>\n<!-- Generated by tool/app_icon/icon.mjs -->\n';
fs.writeFileSync(`${RES}values/ic_launcher_background.xml`, `${NOTE}<resources>
    <color name="ic_launcher_background">${ground}</color>
</resources>
`);
fs.writeFileSync(`${RES}mipmap-anydpi-v26/ic_launcher.xml`, `${NOTE}<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">
    <background android:drawable="@color/ic_launcher_background" />
    <foreground android:drawable="@mipmap/ic_launcher_foreground" />
    <monochrome android:drawable="@mipmap/ic_launcher_monochrome" />
</adaptive-icon>
`);
// The Play Store listing: Play rounds the corners itself, and wants no alpha channel.
draw(512, VISIBLE).save(`${ROOT}store/play_icon_512.png`, { alpha: false });
