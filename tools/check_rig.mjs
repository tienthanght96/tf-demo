// Compares baked rigs with the original Spine 3.8 runtime in two ways, in six processes with their own rigs:
//   places  every corner that shows, by number, halfway between all stored moments and at random ones;
//   pixels  what Godot draws, at moments where the places agree within NEAR, so only drawing faults can differ.
// Some references are drawn wrong on purpose: those must be caught.
//   node tools/check_rig.mjs [picture file: worst cells, Godot left, original right]
import fs from 'node:fs'
import os from 'node:os'
import path from 'node:path'
import { spawn, spawnSync } from 'node:child_process'
import { ROOT, axieList, axie, chimera, poser, draw, drawable, createCanvas } from './spine.mjs'
import { TEAM, CHIMERAS, readRig, corners } from './rig.mjs'

const CELL = 384, COLS = 8, ROWS = 5, BACK = '#5a7a6a', LIMIT = 0.02, GAP = 40
// Furthest a corner may be from the original, in source pixels (an Axie is about 850 wide, the boss 1650 and drawn smaller).
// Up to 19.5 is reached for two thousandths of a second in the quickest spins (tail-roll): under four pixels on the screen.
const FAR = { axie: 20, boss: 24 }, NEAR = { axie: 2, boss: 6 }
const me = import.meta.filename, args = process.argv.slice(2)

if (args[0] !== 'part') {
  const all = [...CHIMERAS, ...TEAM], N = 6, dir = fs.mkdtempSync(path.join(os.tmpdir(), 'rig-'))
  const out = await Promise.all([...Array(N).keys()].map(i => new Promise(ok => {
    const c = spawn('node', [me, 'part', dir + '/' + i, ...all.filter((_, k) => k % N === i)], { stdio: ['ignore', 'pipe', 'inherit'] })
    let s = ''
    c.stdout.on('data', d => { s += d }); c.on('close', code => ok(code ? null : JSON.parse(s)))
  })))
  if (out.includes(null)) { console.log('RIG FAILED: a part did not finish'); process.exit(1) }
  const good = out.flatMap(o => o.good).sort((a, b) => b.off - a.off), bad = out.flatMap(o => o.bad).sort((a, b) => a.off - b.off), fail = good.filter(c => c.off > LIMIT), missed = bad.filter(c => c.off <= LIMIT)
  if (args[0]) {
    const { loadImage } = await import('./spine.mjs'), W = good.slice(0, 8), c = createCanvas(CELL * 4, CELL * 4), g = c.getContext('2d')
    for (const [i, w] of W.entries()) if (w.pic) { g.drawImage(await loadImage(w.pic), (i % 2) * CELL * 2, (i >> 1) * CELL); g.fillText(`${w.rig} ${w.anim} ${w.t.toFixed(3)} ${(w.off * 100).toFixed(2)}%`, (i % 2) * CELL * 2 + 6, (i >> 1) * CELL + 14) }
    fs.writeFileSync(args[0], c.toBuffer('image/png'))
  }
  fs.rmSync(dir, { recursive: true, force: true })
  const places = out.flatMap(o => o.places).sort((a, b) => b.miss / b.far - a.miss / a.far), lost = places.filter(p => p.miss > p.far || p.swap)
  console.log(`rig: ${places.length} moments by number, worst corner ${places[0].miss.toFixed(1)} source px away (${places[0].rig} ${places[0].anim}, limit ${places[0].far}), ${places.filter(p => p.swap).length} with a wrong picture showing`)
  for (const p of lost.slice(0, 12)) console.log('RIG OUT OF PLACE', p.rig, p.anim, p.t.toFixed(3), p.miss.toFixed(1), p.swap || '')
  console.log(`rig: ${good.length} poses of ${all.length} rigs against the Spine runtime, worst ${(good[0].off * 100).toFixed(2)}% of the body differs, median ${(good[good.length >> 1].off * 100).toFixed(2)}%`)
  console.log(`rig: ${bad.length - missed.length}/${bad.length} spoiled poses caught, faintest ${(bad[0].off * 100).toFixed(2)}%, limit ${LIMIT * 100}%`)
  for (const c of fail.slice(0, 12)) console.log('RIG DRAWN WRONG', c.rig, c.anim, c.t.toFixed(3), (c.off * 100).toFixed(2) + '%')
  for (const c of missed) console.log('RIG CHECK BLIND', c.how, c.rig, c.anim, c.t.toFixed(3), (c.off * 100).toFixed(2) + '%')
  process.exit(fail.length || missed.length || lost.length ? 1 : 0)
}

const [, dir, ...rigs] = args, genes = new Map(axieList().map(a => [a.id, a.gene]))
fs.mkdirSync(dir, { recursive: true })
let seed = 7
const rnd = () => (seed = seed * 16807 % 2147483647) / 2147483647
const jobs = [], poses = {}, places = []
for (const rig of rigs) {
  const boss = CHIMERAS.includes(rig), kind = boss ? 'boss' : 'axie', data = boss ? await chimera(rig) : await axie(genes.get(rig)), pose = poses[rig] = poser(data), file = readRig(rig)
  const parts = file.parts.map(([slot, name, tint, first, n, cut]) => ({ slot, tint, first, n, cut, a: data.skins.map(s => Object.values(s.attachments[slot] || {}).find(a => a.name === name)).find(Boolean), name }))
  /** Furthest corner from the original at one moment, and any part that shows on one side only. */
  const a_ = anim => file.anims[anim].dur
  const measure = (anim, t, again = true, real = t) => {
    const f = file.at(anim, t)
    if (!f) return null   // a jump, held for up to 1/480 s
    const sk = pose(anim, real)
    let miss = 0, swap = ''
    for (const p of parts) {
      const s = sk.slots[p.slot], alpha = s.getAttachment() === p.a ? s.color.a * p.a.color.a : 0, on = alpha > .02
      if (Math.abs(alpha - f.shows(p.tint)) > .25 && on !== f.shows(p.tint) > .02) { swap = p.name; continue }
      if (on) corners(s, p).forEach((v, i, all) => { if (i % 2 === 0) { const [x, y] = f.place(p.first + i / 2); miss = Math.max(miss, Math.hypot(x - v, y - all[i + 1])) } })
    }
    // The pose may be up to a thousandth of a second early or late (a frame lasts sixteen): keys have four decimals, and some
    // turns take less time than that. Its shape still has to be right: one shift for the whole body.
    if (again && (swap || miss > FAR[kind])) for (const d of [2, 1, 3, 4, 6, 8, 10, -1, -2, -4, -6, -10].map(k => k * 1e-4)) { const m = measure(anim, t, false, Math.min(a_(anim), Math.max(0, t + d))); if (!m.swap && (swap || m.miss < miss)) { miss = m.miss; swap = '' } }
    return { miss, swap }
  }
  for (const [anim, a] of Object.entries(file.anims)) {
    const near = []
    // Between two stored moments the middle is furthest from both: look at every one of them, so that no quick turn slips through by luck.
    a.t.slice(1).forEach((t, i) => { const m = measure(anim, (t + a.t[i]) / 2); if (m) places.push({ rig, anim, t: (t + a.t[i]) / 2, far: FAR[kind], ...m }) })
    for (let k = 0; k < 24; k++) {
      const t = rnd() * a.dur * .999, m = measure(anim, t)
      if (!m) continue
      places.push({ rig, anim, t, far: FAR[kind], ...m })
      if (m.miss < NEAR[kind] && !m.swap) near.push(t)
    }
    if (near.length < 2) throw Error(`${rig} ${anim}: hardly ever where it should be`)
    near.slice(0, 2).forEach((t, k) => jobs.push({ rig, anim, t, scale: boss ? .085 : .25, x: CELL / 2, y: CELL * (boss ? .8 : .78), right: k === 1 }))
  }
}
const sheets = []
for (let i = 0; i < jobs.length; i += COLS * ROWS) sheets.push({ file: `${dir}/${sheets.length}.raw`, items: jobs.slice(i, i + COLS * ROWS) })
fs.writeFileSync(dir + '/job.json', JSON.stringify({ cell: CELL, cols: COLS, rows: ROWS, back: BACK, sheets }))
const run = spawnSync('bash', [ROOT + '/tools/gl.sh', '60', '-s', 'res://tests/shots.gd', '--', dir + '/job.json'], { encoding: 'utf8' })
if (run.status || !fs.existsSync(sheets.at(-1).file)) { process.stderr.write(run.stdout + run.stderr); process.exit(1) }

const W = CELL * COLS, canvas = createCanvas(CELL, CELL), g = canvas.getContext('2d', { willReadFrequently: true })
g.imageSmoothingQuality = 'high'
const SPOIL = { 'two frames off': (j, sk) => sk(j.anim, j.t > 2 / 15 ? j.t - 2 / 30 : j.t + 2 / 30), 'one part moved': (j, sk) => {
  const s = sk(j.anim, j.t), shows = s.slots.filter(x => drawable(x.getAttachment()) && x.color.a > .5 && !/shadow/i.test(x.data.name)), size = x => x.getAttachment().region.width * x.getAttachment().region.height
  const h = s.slots.find(x => /^(horn|head)$/.test(x.data.name)) ?? shows.sort((a, b) => size(b) - size(a))[0]
  h.bone.matrix.tx += CHIMERAS.includes(j.rig) ? 90 : 24
  return s
} }
function reference(j, how) {
  g.setTransform(1, 0, 0, 1, 0, 0); g.fillStyle = BACK; g.fillRect(0, 0, CELL, CELL)
  g.translate(j.x, j.y); g.scale(j.right ? -j.scale : j.scale, j.scale)
  draw(how ? SPOIL[how](j, poses[j.rig]) : poses[j.rig](j.anim, j.t), g, s => /shadow/i.test(s.data.name))
  return g.getImageData(0, 0, CELL, CELL).data
}
const soft = new Float32Array(CELL * CELL * 3), soft2 = new Float32Array(CELL * CELL * 3)
/** 3x3 mean: the two sides smooth edges differently, and that is not what is measured. */
function blur(out, at) { for (let y = 1; y < CELL - 1; y++) for (let x = 1; x < CELL - 1; x++) for (let c = 0; c < 3; c++) { let s = 0; for (let v = -1; v < 2; v++) for (let u = -1; u < 2; u++) s += at(x + u, y + v, c); out[(y * CELL + x) * 3 + c] = s / 9 } }
const back = [0x5a, 0x7a, 0x6a]
function compare(a, b) {
  let body = 0, off = 0
  for (let i = CELL * 3; i < CELL * (CELL - 1) * 3; i += 3) {
    const d = Math.max(Math.abs(a[i] - b[i]), Math.abs(a[i + 1] - b[i + 1]), Math.abs(a[i + 2] - b[i + 2]))
    if (Math.max(Math.abs(b[i] - back[0]), Math.abs(b[i + 1] - back[1]), Math.abs(b[i + 2] - back[2])) > 12) body++
    if (d > GAP) off++
  }
  return off / Math.max(body, 1)
}
let hard = null, smooth = null   // the Godot cell being checked, and a call that blurs it once when needed
/** The same share without smoothing: quick, and strict enough to pass most poses. */
function sharp(d) {
  let body = 0, off = 0
  for (let i = 0; i < d.length; i += 4) {
    if (Math.max(Math.abs(d[i] - back[0]), Math.abs(d[i + 1] - back[1]), Math.abs(d[i + 2] - back[2])) > 12) body++
    if (Math.max(Math.abs(d[i] - hard[i]), Math.abs(d[i + 1] - hard[i + 1]), Math.abs(d[i + 2] - hard[i + 2])) > GAP) off++
  }
  return off / Math.max(body, 1)
}
/** Share of the body that differs. */
function match(j, how) {
  const d = reference(j, how), quick = sharp(d)
  if (quick < LIMIT / 2) return quick
  smooth()
  blur(soft2, (x, y, c) => d[(y * CELL + x) * 4 + c])
  return compare(soft, soft2)
}
const good = [], bad = []
for (const [n, sheet] of sheets.entries()) {
  const px = fs.readFileSync(sheet.file); fs.rmSync(sheet.file)
  for (const [i, j] of sheet.items.entries()) {
    const ox = i % COLS * CELL, oy = Math.floor(i / COLS) * CELL
    hard = Buffer.concat([...Array(CELL).keys()].map(y => px.subarray(((oy + y) * W + ox) * 4, ((oy + y) * W + ox + CELL) * 4)))
    let done = false
    smooth = () => { if (!done) blur(soft, (x, y, c) => hard[(y * CELL + x) * 4 + c]); done = true }
    const r = { rig: j.rig, anim: j.anim, t: j.t, off: match(j) }
    if (r.off > .004) {
      const c = createCanvas(CELL * 2, CELL), q = c.getContext('2d'), im = q.createImageData(CELL, CELL)
      im.data.set(hard)
      q.putImageData(im, 0, 0); q.drawImage(canvas, CELL, 0); fs.writeFileSync(r.pic = `${dir}/${n}-${i}.png`, c.toBuffer('image/png'))
    }
    good.push(r)
    // Spoil one run or attack pose of each rig in both ways. The rest of the sheet stays honest.
    if (/horn-gore|normal-attack/.test(j.anim)) for (const how in SPOIL) bad.push({ how, rig: j.rig, anim: j.anim, t: j.t, off: match(j, how) })
  }
}
console.log(JSON.stringify({ good, bad, places }))
