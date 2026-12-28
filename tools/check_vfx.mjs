// Every baked effect: it shines, leaves the rest of the picture free, is not cut at the rim, and is used; every name the game uses exists. No effect without its licence.
import fs from 'node:fs'
import { ROOT, readJson, createCanvas, loadImage } from './spine.mjs'
import { TONE } from './ink.mjs'
const DIR = ROOT + '/game/vfx/', index = readJson(DIR + 'index.json'), recipes = readJson(import.meta.dirname + '/vfx.json')
let bad = 0, frames = 0, bytes = 0
const say = m => { bad++; console.log('WRONG', m) }
for (const f of ['ETERU-LICENSE.txt', 'ETERU-NOTICE.txt']) if (!fs.existsSync(DIR + f)) say('missing ' + f)
for (const f of fs.readdirSync(DIR)) if (f.endsWith('.webp') && !index[f.slice(0, -5)]) say(f + ' is not in the index')
for (const name of Object.keys(recipes)) if (!index[name]) say(name + ' has a recipe but was not baked')
await Promise.all(Object.entries(index).map(async ([name, c]) => {
  if (!recipes[name]) say(name + ' has no recipe')
  if (!TONE[recipes[name]?.tone]) say(name + ' has no class colours')
  const img = await loadImage(DIR + name + '.webp'), [w, h] = c.cell
  bytes += fs.statSync(DIR + name + '.webp').size
  // upper two thirds: the light on black; lower third: how much it hides, at half size
  if (img.width !== w * c.columns || img.height !== h * Math.ceil(c.count / c.columns) * 1.5) return say(`${name}: picture ${img.width}x${img.height} does not fit its index`)
  if (img.width > 4096 || img.height > 4096) say(`${name}: ${img.width}x${img.height} is too large for a web graphics card`)
  if (c.cut > .02) say(`${name}: ${Math.round(c.cut * 100)}% of the rim is cut off`)
  if (c.foot[0] < -w || c.foot[0] > 2 * w || c.foot[1] < 0 || c.foot[1] > h * 2) say(`${name}: the foot is far outside the picture`)
  const cv = createCanvas(img.width, img.height), g = cv.getContext('2d'); g.drawImage(img, 0, 0)
  let empty = 0, most = 0
  for (let i = 0; i < c.count; i++) {
    const x = i % c.columns * w, y = Math.floor(i / c.columns) * h, d = g.getImageData(x, y, w, h).data, m = g.getImageData(x / 2, img.height / 1.5 + y / 2, w / 2, h / 2).data; let lit = 0, clear = 0, sum = 0
    for (let k = 0; k < d.length; k += 4) { const v = Math.max(d[k], d[k + 1], d[k + 2]); sum += v; if (v > 90) lit++ }
    for (let k = 0; k < m.length; k += 4) if (m[k] < 10) clear++
    frames++; most = Math.max(most, lit)
    empty = lit < 12 ? empty + 1 : 0
    if (clear < w * h / 4 * .12) say(`${name}: frame ${i} hides everything behind it`)
  }
  if (empty > c.count * .2) say(`${name}: the last ${empty} of ${c.count} frames are dark`)
  if (most < w * h * .01) say(`${name} hardly shines at all`)
  if (c.shine.length !== c.count || Math.max(...c.shine) < .99 || c.shine.some(v => !(v >= 0 && v <= 1))) say(`${name}: its lamp does not follow its pictures`)
  if (!/^#[0-9a-f]{6}$/.test(c.hue)) say(`${name}: no colour for its lamp`)
}))
const skills = readJson(ROOT + '/game/data/skills.json'), uses = new Set([...Object.keys(skills), ...Object.values(skills).flatMap(k => k.run ?? [])])
for (const n of uses) if (!index[n]) say('the game asks for an unknown effect: ' + n)
for (const n in index) if (!uses.has(n)) say(n + ' was baked but nothing uses it')
// The reels of the last scene, one for every class: complete, bright at the blow, open around the boss, not cut at the sides, free of ghosts of their own size.
const reels = readJson(import.meta.dirname + '/reels.json'); let big = 0
for (const f of fs.readdirSync(DIR)) if (f.endsWith('.reel') && !reels[f.slice(0, -5)]) say(f + ' has no recipe')
await Promise.all(Object.keys(TONE).map(async cls => {
  const name = cls + '-fin', r = reels[name]; if (!r || !fs.existsSync(DIR + name + '.reel')) return say(`no last scene for ${cls}`)
  const b = fs.readFileSync(DIR + name + '.reel'), n = b.readUInt32LE(0), c = JSON.parse(b.subarray(4, 4 + n)), [w, h] = c.cell
  big += b.length
  if (c.count < 60 || c.sizes.length !== c.count || c.shine.length !== c.count) say(`${name}: ${c.count} frames, ${c.sizes.length} sizes, ${c.shine.length} lamps`)
  if (4 + n + c.sizes.reduce((x, y) => x + y, 0) !== b.length) say(`${name}: its pictures do not fill the file`)
  if (c.side < 1000) say(`${name}: ${c.side} px is not sharp at this size`)
  if (c.hit !== r.hit || !(c.hit > .5 && c.hit < .85)) say(`${name}: the blow lands at ${c.hit}`)
  let at = 4 + n; const from = c.sizes.map(s => (at += s) - s)
  const blow = Math.round(c.hit * (c.count - 1)), half = blow >> 1
  for (const i of [0, half, blow, c.count - 1]) {
    const img = await loadImage(b.subarray(from[i], from[i] + c.sizes[i])); if (img.width !== w || img.height !== h * 1.5) { say(`${name}: frame ${i} is ${img.width}x${img.height}`); continue }
    const cv = createCanvas(w, h * 1.5), g = cv.getContext('2d'); g.drawImage(img, 0, 0)
    const d = g.getImageData(0, 0, w, h).data, m = g.getImageData(0, h, w, h / 2).data; let lit = 0, near = 0, open = 0
    for (let k = 0; k < d.length; k += 4) if (Math.max(d[k], d[k + 1], d[k + 2]) > 90) lit++
    for (let y = 0; y < h / 2; y++) for (let x = 0; x < w / 2; x++) { if (m[(y * w + x) * 4] < 10) open++; if (m[(y * w + x + w / 2) * 4] > 60) near++ }
    if (i === blow && lit < w * h * .02) say(`${name}: dark at the blow`)
    if (i === half && near < w * h * .001) say(`${name}: nothing of it is in front of the boss`)
    if (open < w * h / 4 * .1) say(`${name}: frame ${i} hides the whole island`)
  }
}))
console.log(`vfx: ${Object.keys(TONE).length} reels, ${Math.round(big / 1024)} KB; ${Object.keys(index).length} effects, ${frames} frames, ${Math.round(bytes / 1024)} KB, all ${uses.size} uses found`)
process.exit(bad ? 1 : 0)
