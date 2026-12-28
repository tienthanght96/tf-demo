// Turns a glowing 3D effect into the look of an Axie: four flat colours of its class and a dark line around every shape.
import { ROOT, readJson } from './spine.mjs'
/** Per class: dark, middle, light, white, line. The game reads the same file. */
export const TONE = readJson(ROOT + '/game/data/tones.json')
const rgb = h => [1, 3, 5].map(i => parseInt(h.slice(i, i + 2), 16)), clamp = v => v < 0 ? 0 : v > 1 ? 1 : v
const light = (d, i) => (d[i] * .4 + d[i + 1] * .4 + d[i + 2] * .2) / 255

/** Where the four colours change, for a whole clip: half fixed, half from how bright this effect is, so none comes out all white. */
export function levels(images) {
  const bins = new Uint32Array(256); let n = 0
  for (const { data: d } of images) for (let i = 0; i < d.length; i += 16) if (d[i + 3] > 110) { bins[light(d, i) * 255 | 0]++; n++ }
  const at = q => { let s = 0; for (let i = 0; i < 256; i++) if ((s += bins[i]) >= n * q) return i / 255; return 1 }
  return [[.2, .28], [.48, .46], [.8, .74]].map(([q, fixed]) => (at(q) + fixed) / 2)
}

/** Drops specks smaller than `least` pixels, and smoke that never gets solid: outlined, both look like dirt. */
function sweep(a, w, h, least) {
  const seen = new Uint8Array(w * h), stack = new Int32Array(w * h), group = new Int32Array(w * h)
  for (let s = 0; s < w * h; s++) {
    if (seen[s] || a[s] < .02) continue
    let top = 0, n = 0, firm = 0; stack[top++] = s; seen[s] = 1
    while (top) { const i = stack[--top], x = i % w; group[n++] = i; if (a[i] > .98) firm++; for (const j of [x ? i - 1 : -1, x < w - 1 ? i + 1 : -1, i - w, i + w]) if (j >= 0 && j < w * h && !seen[j] && a[j] >= .02) { seen[j] = 1; stack[top++] = j } }
    if (n < least || firm < n * .1) for (let k = 0; k < n; k++) a[group[k]] = 0
  }
}

/** Repaints one frame in place. look 'ink' uses the class colours; 'keep' keeps the effect's own colours, in fewer steps. */
export function ink(img, { tone, edges, look = 'ink', line = 2.2, least = 45, solid = [.4, .54] }) {
  const { width: w, height: h, data: d } = img, a = new Float32Array(w * h), steps = TONE[tone].map(rgb), dark = steps[4], R = Math.ceil(line + 1), near = []
  for (let i = 0; i < w * h; i++) a[i] = clamp((d[i * 4 + 3] / 255 - solid[0]) / (solid[1] - solid[0]))
  sweep(a, w, h, least)
  for (let y = -R; y <= R; y++) for (let x = -R; x <= R; x++) { const k = clamp(line + .5 - Math.hypot(x, y)); if (k > 0) near.push([x, y, k]) }
  const out = new Uint8ClampedArray(d.length)
  for (let y = 0; y < h; y++) for (let x = 0; x < w; x++) {
    const i = y * w + x, s = a[i]; let e = s
    if (e < 1) for (const [p, q, k] of near) { const X = x + p, Y = y + q; if (X >= 0 && Y >= 0 && X < w && Y < h) { const v = a[Y * w + X] * k; if (v > e) e = v } }
    if (!e) continue
    let c
    if (look === 'ink') {
      const l = light(d, i * 4) * Math.min(1, d[i * 4 + 3] / 255 * 1.4)
      c = steps[0]
      for (let k = 0; k < 3; k++) { const f = clamp((l - edges[k] + .025) / .05); if (f > 0) c = c.map((v, j) => v + (steps[k + 1][j] - v) * f) }
    } else {
      const m = Math.max(d[i * 4], d[i * 4 + 1], d[i * 4 + 2]) || 1, v = m / 255, step = .16, lifted = Math.min(1, Math.pow((Math.floor(v / step) + clamp((v / step % 1 - .8) / .2) + .5) * step, .72))
      const g = (d[i * 4] + d[i * 4 + 1] + d[i * 4 + 2]) / 3; c = [0, 1, 2].map(j => clamp((g + (d[i * 4 + j] - g) * 1.45) / m * lifted) * 255)
    }
    for (let j = 0; j < 3; j++) out[i * 4 + j] = dark[j] * (1 - s) + c[j] * s
    out[i * 4 + 3] = e * 255
  }
  d.set(out)
  return img
}
