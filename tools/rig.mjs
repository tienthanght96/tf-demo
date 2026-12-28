// Bakes real mixer Axies and kit Chimeras into game/rigs/<name>.rig: original part pictures plus the place of every
// corner of every part over time. game/view/rig.gd plays them. Not frame images: parts keep full size.
// Every key of the sources lies on a 60 per second grid. A moment is stored only when straight travel between its
// neighbours would miss the real place by more than `slack` pixels.
//   node tools/rig.mjs            all        node tools/rig.mjs 1353 werewolf   only these
import fs from 'node:fs'
import zlib from 'node:zlib'
import { spawnSync } from 'node:child_process'
import { ROOT, axieList, combo, axie, chimera, poser, points, uvs, tris, isMesh, drawable, createCanvas } from './spine.mjs'

export const FPS = 60, OUT = ROOT + '/game/rigs/'
// Two of each class, over ten bodies. 1353, 11948053: Mystic and Nightmare. 11435040: Summer. 223743, 196553: Japan parts.
export const TEAM = ['1878870', '1353', '8859041', '11435040', '3257377', '11948053', '8288762', '223743', '9427661', '12256226', '12182175', '196553']
// Foes keep only the moves the battle uses, with a picture half as large: they are drawn at a seventh of their size. The boss keeps all.
const FOE = ['action/idle/normal', 'action/move-forward', 'defense/hit-by-normal', 'defense/hit-die']
export const FOES = {
  slime: ['attack/melee/bounce'], 'forest-slime-flower': ['attack/ranged/throw-slime'], treant: ['attack/melee/normal-attack'],
  'aqua-slime-atk': ['attack/melee/normal-attack-01'], 'aqua-slime-def': ['attack/melee/normal-attack'], 'aqua-slime-sup': ['attack/ranged/cast'], 'aqua-wolf': ['attack/melee/normal-attack'],
  'gray-wolf': ['attack/melee/normal-attack'], 'alpha-wolf': ['attack/melee/scratch-attack', 'attack/melee/Jump-scratch-attack'], werewolf: null }
export const CHIMERAS = Object.keys(FOES)
// Only defense/hit-with-shield is filled for every body: the mixer returns the other hits empty for Curly, Spiky and some Mystics.
const AXIE_ANIMS = ['action/idle/normal', 'action/run', 'action/move-forward', 'action/move-back', 'attack/melee/normal-attack', 'attack/melee/horn-gore',
  'attack/melee/mouth-bite', 'attack/melee/multi-attack', 'attack/melee/shrimp', 'attack/melee/tail-multi-slap', 'attack/melee/tail-roll', 'attack/melee/tail-smash',
  'attack/melee/tail-thrash', 'attack/ranged/cast-fly', 'attack/ranged/cast-high', 'attack/ranged/cast-low', 'attack/ranged/cast-multi', 'attack/ranged/cast-tail',
  'battle/get-buff', 'battle/get-debuff', 'defense/evade', 'defense/hit-with-shield', 'activity/entrance', 'activity/prepare',
  'activity/sleep', 'activity/victory-pose-back-flip']
// Named places effects can grow from: slot to follow. The first slot that exists wins.
const SPOTS = { body: ['body'], horn: ['horn', 'head'], back: ['back', 'body'], mouth: ['mouth', 'jaw-upper', 'head'], tail: ['tail', 'body'], eyes: ['eyes', 'head'] }
const SKIP = /shadow/i, FINE = { axie: { fine: 8, slack: 3 }, chimera: { fine: 3, slack: 8 } }, PAD = 8, EDGE = 2
const LATE = .0002   // keys are written with four decimals: at exactly 0.916666 s a key of 0.9167 has not happened yet

/** Smallest picture that holds every rectangle, filled along a skyline. */
function pack(rects) {
  const list = [...rects].sort((a, b) => b.h - a.h || b.w - a.w), widest = Math.max(...list.map(r => r.w))
  let best = null
  for (let W = Math.max(256, widest); W <= 4096; W += 64) {
    const sky = [[0, 0, W]], at = new Map()
    let H = 0
    for (const r of list) {
      let pick = null
      for (let i = 0; i < sky.length; i++) {
        const x = sky[i][0]
        if (x + r.w > W) break
        let y = 0
        for (let k = i; k < sky.length && sky[k][0] < x + r.w; k++) y = Math.max(y, sky[k][1])
        if (!pick || y < pick[1]) pick = [x, y]
      }
      const [x, y] = pick, next = []
      for (const [sx, sy, sw] of sky) {
        if (sx + sw <= x || sx >= x + r.w) { next.push([sx, sy, sw]); continue }
        if (sx < x) next.push([sx, sy, x - sx])
        if (sx + sw > x + r.w) next.push([x + r.w, sy, sx + sw - x - r.w])
      }
      next.push([x, y + r.h, r.w]); next.sort((a, b) => a[0] - b[0]); sky.splice(0, sky.length, ...next)
      at.set(r, [x, y]); H = Math.max(H, y + r.h)
    }
    if (H <= 4096 && (!best || W * H < best.W * best.H)) best = { W, H, at }
    if (W > 2048 && best) break
  }
  return best
}
/** Box of the pixels that show, grown by EDGE so the outline stays smooth where a part touches its picture border. */
function crop(img) {
  const c = createCanvas(img.width, img.height), g = c.getContext('2d')
  g.drawImage(img, 0, 0)
  const d = g.getImageData(0, 0, img.width, img.height).data
  let x0 = img.width, y0 = img.height, x1 = -1, y1 = -1
  for (let y = 0; y < img.height; y++) for (let x = 0; x < img.width; x++) if (d[(y * img.width + x) * 4 + 3]) { x0 = Math.min(x0, x); x1 = Math.max(x1, x); y0 = Math.min(y0, y); y1 = Math.max(y1, y) }
  return x1 < 0 ? null : { x: x0 - EDGE, y: y0 - EDGE, w: x1 - x0 + 1 + 2 * EDGE, h: y1 - y0 + 1 + 2 * EDGE }
}
function shrink(from, share) {
  const c = createCanvas(Math.round(from.width * share), Math.round(from.height * share)), g = c.getContext('2d')
  g.imageSmoothingQuality = 'high'
  g.drawImage(from, 0, 0, c.width, c.height)
  return c
}
/** The motion table through tools/table.py, one way or the other. */
function table_py(input, ...args) {
  const run = spawnSync('python3', ['-I', import.meta.dirname + '/table.py', ...args], { input, maxBuffer: 1 << 28 })
  if (run.status !== 0) throw new Error('table.py: ' + (run.stderr ?? run.error))
  return run.stdout
}
const b64 = a => Buffer.from(a.buffer, a.byteOffset, a.byteLength).toString('base64')

export async function bake(name, data, anims, { fine, slack, share = 1 }) {
  const pose = poser(data), frames = []
  const plan = anims.map(a => { const dur = data.findAnimation(a)?.duration; if (!dur) throw Error(name + ' has no ' + a + ', or it is empty'); const n = Math.max(1, Math.round(dur * FPS)) + 1; return { a, dur, n } })
  // Which pictures ever show, in slot order. Hidden ones keep moving with their bone, so a swap never jumps.
  const parts = new Map()
  for (const p of plan) for (let i = 0; i < p.n; i++) {
    const sk = pose(p.a, Math.min(p.dur, i / (p.n - 1) * p.dur + LATE))
    for (const s of sk.slots) { const a = s.getAttachment(); if (drawable(a) && !SKIP.test(s.data.name) && !parts.has(s.data.index + '/' + a.name)) parts.set(s.data.index + '/' + a.name, { slot: s.data.index, a, img: a.region.img }) }
  }
  const list = [...parts.values()].sort((x, y) => x.slot - y.slot), pics = new Map()
  for (const p of list) if (!pics.has(p.img)) { const c = crop(p.img); pics.set(p.img, c && { ...c, img: p.img }) }
  const shown = list.filter(p => pics.get(p.img)), used = [...pics.values()].filter(Boolean)
  const { W, H, at } = pack(used.map(c => c.cell = { w: c.w + 2 * PAD, h: c.h + 2 * PAD }))
  const atlas = createCanvas(W, H), g = atlas.getContext('2d')
  for (const c of used) { const [x, y] = at.get(c.cell); c.at = [x + PAD, y + PAD]; g.drawImage(c.img, c.at[0] - c.x, c.at[1] - c.y) }

  // Columns of the motion table: per part one tint cell then one cell per corner. Then one cell per named place.
  let col = 0
  const uv = [], cols = []
  for (const p of shown) {
    const c = pics.get(p.img), [ax, ay] = c.at, u = uvs(p.a), n = u.length / 2
    p.tint = col++; p.first = col; p.vert = uv.length / 2; p.n = n; col += n
    p.cut = isMesh(p.a) ? null : [c.x / p.img.width, c.y / p.img.height, (c.x + c.w) / p.img.width, (c.y + c.h) / p.img.height]
    for (let i = 0; i < n; i++) {
      const uu = p.cut ? p.cut[u[i * 2] ? 2 : 0] : u[i * 2], vv = p.cut ? p.cut[u[i * 2 + 1] ? 3 : 1] : u[i * 2 + 1]
      uv.push((ax - c.x + uu * p.img.width) / W, (ay - c.y + vv * p.img.height) / H)
      cols.push(p.first + i, p.tint)
    }
  }
  const spots = {}, follow = {}
  for (const [k, names] of Object.entries(SPOTS)) { const slot = names.map(n => data.slots.findIndex(s => s.name === n)).find(i => i >= 0 && shown.some(p => p.slot === i)); if (slot >= 0) { spots[k] = col++; follow[k] = shown.find(p => p.slot === slot) } }

  const width = col, orders = new Map(), info = {}, tints = new Set(shown.map(p => p.tint)), kept = []
  const box = [1e9, 1e9, -1e9, -1e9], reach = [1e9, 1e9, -1e9, -1e9], grow = (b, x, y) => { b[0] = Math.min(b[0], x); b[1] = Math.min(b[1], y); b[2] = Math.max(b[2], x); b[3] = Math.max(b[3], y) }
  const byte = x => Math.round(Math.max(0, Math.min(1, x)) * 255)
  /** Everything about one moment: places of all corners, tints, draw order. */
  const moment = (a, t) => {
    const sk = pose(a, t), at = new Float32Array(width * 2), hue = new Uint8Array(width * 4), key = sk.drawOrder.map(s => s.data.index).join()
    for (const e of shown) {
      const s = sk.slots[e.slot], v = corners(s, e), k = sk.color, c = s.color, q = e.a.color
      hue.set([byte(k.r * c.r * q.r), byte(k.g * c.g * q.g), byte(k.b * c.b * q.b), s.getAttachment() === e.a ? byte(k.a * c.a * q.a) : 0], e.tint * 4)
      at.set(v, e.first * 2)
    }
    for (const k in spots) { const v = points(sk.slots[follow[k].slot], follow[k].a); let x = 0, y = 0; for (let j = 0; j < v.length; j += 2) { x += v[j]; y += v[j + 1] } at[spots[k] * 2] = x / v.length * 2; at[spots[k] * 2 + 1] = y / v.length * 2 }
    if (!orders.has(key)) orders.set(key, orders.size)
    return { at, hue, order: orders.get(key) }
  }
  const lit = (m, e) => m.hue[e.tint * 4 + 3] > 0
  const taken = (p, t) => moment(p.a, Math.min(p.dur, t + LATE))
  /** True when the middle of a gap is further than `px` from where blending its ends would put it. */
  const misses = (p, t0, t1, A, B, px, share = 0) => {
    const M = taken(p, (t0 + t1) / 2)
    return shown.some(e => { if (!lit(A, e)) return false; for (let c = e.first * 2; c < (e.first + e.n) * 2; c += 2) {
      const miss = Math.hypot((A.at[c] + B.at[c]) / 2 - M.at[c], (A.at[c + 1] + B.at[c + 1]) / 2 - M.at[c + 1])
      if (miss > px && miss > share * Math.hypot(A.at[c] - B.at[c], A.at[c + 1] - B.at[c + 1])) return true
    } return false })
  }
  const straight = (ms, ts, i, j) => {
    for (let k = i + 1; k < j; k++) {
      const f = (ts[k] - ts[i]) / (ts[j] - ts[i]), A = ms[i], B = ms[j], M = ms[k]
      if (M.order !== A.order) return false
      for (const e of shown) {
        if (lit(M, e) !== lit(A, e)) return false
        if (!lit(M, e)) continue
        for (let c = e.tint * 4; c < e.tint * 4 + 4; c++) if (Math.abs(A.hue[c] + (B.hue[c] - A.hue[c]) * f - M.hue[c]) > 5) return false
        for (let c = e.first * 2; c < (e.first + e.n) * 2; c++) if (Math.abs(A.at[c] + (B.at[c] - A.at[c]) * f - M.at[c]) > slack) return false
      }
    }
    // A part that swaps in at j was elsewhere before: it may not be blended towards from i.
    return shown.every(e => lit(ms[i], e) === lit(ms[j], e)) || j === i + 1
  }
  let most = 0
  for (const p of plan) {
    let ts = [...Array(p.n).keys()].map(i => i / (p.n - 1) * p.dur), ms = ts.map(t => taken(p, t))
    // A sharp curve inside one frame gets moments of its own, down to 1/480 s. Going to 1/1920 gains one pixel in eighteen.
    for (let round = 0; round < 3; round++) {
      const t2 = [], m2 = []
      ts.forEach((t, i) => { t2.push(t); m2.push(ms[i]); if (i < ts.length - 1 && misses(p, t, ts[i + 1], ms[i], ms[i + 1], slack * 2)) { const h = (t + ts[i + 1]) / 2; t2.push(h); m2.push(taken(p, h)) } })
      ts = t2; ms = m2
    }
    // What still misses is a jump: a character that turns round is mirrored at once, or spins so far that corners would cut
    // through the middle and the body would shrink. Such a gap is held, not blended.
    const last = ts.length - 1, jump = ts.slice(1).map((t, i) => misses(p, ts[i], t, ms[i], ms[i + 1], 20, .2)), at = [], cut = [], first = kept.length
    for (let i = 0; ;) {
      at.push(i); kept.push(ms[i])
      if (i === last) break
      let j = i + 1
      if (jump[i]) cut.push(at.length - 1)
      else while (j < last && !jump[j] && straight(ms, ts, i, j + 1)) j++
      i = j
    }
    for (const m of ms) for (const e of shown) if (lit(m, e)) for (let j = e.first * 2; j < (e.first + e.n) * 2; j += 2) { grow(reach, m.at[j], m.at[j + 1]); if (p === plan[0]) grow(box, m.at[j], m.at[j + 1]) }
    const seq = at.map(i => ms[i].order)
    most += ts.length
    info[p.a] = { at: first, dur: +p.dur.toFixed(5), t: at.map(i => +ts[i].toFixed(4)), ...(cut.length ? { cut } : {}), ...(seq.some(Boolean) ? { order: seq } : {}) }
  }
  const rows = kept.length, table = Buffer.alloc(width * rows * 4), place = new Float32Array(width * rows * 2)
  kept.forEach((m, r) => { place.set(m.at, r * width * 2); table.set(m.hue, r * width * 4) })
  // Two bytes per axis over the reach of what shows. Parts that fly off while hidden are clamped to it.
  const org = [Math.floor(reach[0]) - 4, Math.floor(reach[1]) - 4], step = Math.min(fine, 65535 / (Math.max(reach[2] - org[0], reach[3] - org[1]) + 4))
  for (let i = 0; i < width * rows; i++) if (!tints.has(i % width)) for (let k = 0; k < 2; k++) {
    const q = Math.max(0, Math.min(65535, Math.round((place[i * 2 + k] - org[k]) * step)))
    table[i * 4 + k * 2] = q >> 8; table[i * 4 + k * 2 + 1] = q & 255
  }
  const idx = [...orders.keys()].map(k => { const out = []; for (const s of k.split(',')) for (const e of shown) if (e.slot === +s) for (const i of tris(e.a)) out.push(e.vert + i); return b64(new Uint16Array(out)) })
  const head = Buffer.from(JSON.stringify({ name, width, rows, org, step, box: box.map(Math.round), reach: [Math.floor(reach[0]), Math.floor(reach[1]), Math.ceil(reach[2]), Math.ceil(reach[3])], spots, anims: info, parts: shown.map(p => [p.slot, p.a.name, p.tint, p.first, p.n, p.cut]),
    uv: b64(new Float32Array(uv)), cols: b64(new Uint16Array(cols)), idx }))
  const small = share === 1 ? atlas : shrink(atlas, share), packed = zlib.deflateSync(head, { level: 9 }), motion = table_py(table, 'pack', width, rows), pic = small.toBuffer('image/webp', 92), sizes = Buffer.alloc(16)
  ;[head.length, packed.length, motion.length, pic.length].forEach((n, i) => sizes.writeUInt32LE(n, i * 4))
  fs.mkdirSync(OUT, { recursive: true })
  fs.writeFileSync(OUT + name + '.rig', Buffer.concat([Buffer.from('RIG1'), sizes, packed, motion, pic]))
  console.log(`${name}: ${shown.length} parts, ${width}x${rows} of ${most} table, ${W}x${H} atlas, ${orders.size} orders, reach ${reach.map(Math.round)}, box ${box.map(Math.round)}, KB head ${packed.length >> 10} motion ${motion.length >> 10} picture ${pic.length >> 10}`)
}
/** Corners as stored: a flat part is cut down to the pixels that show. */
export function corners(slot, e) {
  const v = points(slot, e.a)
  if (!e.cut) return v
  const [l, t, r, b] = e.cut, ux = v[4] - v[2], uy = v[5] - v[3], wx = v[0] - v[2], wy = v[1] - v[3], out = []
  for (const [u, w] of [[l, b], [l, t], [r, t], [r, b]]) out.push(v[2] + ux * u + wx * w, v[3] + uy * u + wy * w)
  return out
}

/** A written rig, read back the way the game reads it. at(anim, t) gives the blended place of a column; null inside a held jump. */
export function readRig(name) {
  const b = fs.readFileSync(OUT + name + '.rig'), n1 = b.readUInt32LE(8), n2 = b.readUInt32LE(12), h = JSON.parse(zlib.inflateSync(b.subarray(20, 20 + n1)))
  const T = table_py(b.subarray(20 + n1, 20 + n1 + n2), 'unpack'), w = h.width * 4
  const cell = (r, c) => { const q = r * w + c * 4; return [(T[q] * 256 + T[q + 1]) / h.step + h.org[0], (T[q + 2] * 256 + T[q + 3]) / h.step + h.org[1]] }
  return { ...h, at(anim, t) {
    const a = h.anims[anim], i = a.t.findLastIndex(x => x <= t), j = Math.min(i + 1, a.t.length - 1)
    if (a.cut?.includes(i)) return null
    const f = i === j ? 0 : (t - a.t[i]) / (a.t[j] - a.t[i])
    return { place: c => { const p = cell(a.at + i, c), q = cell(a.at + j, c); return [p[0] + (q[0] - p[0]) * f, p[1] + (q[1] - p[1]) * f] }, shows: c => T[(a.at + i) * w + c * 4 + 3] / 255 }
  } }
}

if (process.argv[1] === import.meta.filename) {
  const only = process.argv.slice(2), want = n => !only.length || only.includes(n), all = new Map(axieList().map(a => [a.id, a]))
  await Promise.all([...TEAM.filter(want).map(async id => bake(id, await axie(all.get(id).gene), AXIE_ANIMS, FINE.axie)),
    ...CHIMERAS.filter(want).map(async n => {
      const d = await chimera(n), all = d.animations.map(a => a.name).sort((a, b) => (b === 'action/idle/normal') - (a === 'action/idle/normal'))
      return bake(n, d, FOES[n] ? [...FOE, ...FOES[n]] : all.filter(a => !/random-0[23]/.test(a)), { ...FINE.chimera, share: FOES[n] ? .5 : 1 })
    })])
  if (!only.length) fs.writeFileSync(ROOT + '/game/data/axies.json', '[\n' + TEAM.map(id => { const a = all.get(id), c = combo(a.gene); return '  ' + JSON.stringify({ id, cls: a.cls, body: c.body.slice(5), back: c.back, horn: c.horn, mouth: c.mouth, tail: c.tail, gene: a.gene }) }).join(',\n') + '\n]\n')
}
