// Draws every effect in choices.json in the ink look of its class, so a person can pick: build/effect-choices/index.html.
// node tools/choices.mjs [class...]
import fs from 'node:fs'
import { spawn } from 'node:child_process'
import { ROOT, readJson, createCanvas } from './spine.mjs'
import { open } from './eteru.mjs'
import { clip } from './vfx.mjs'

const OUT = ROOT + '/build/effect-choices/', all = readJson(import.meta.dirname + '/choices.json'), TILT = readJson(ROOT + '/game/data/arena.json').tilt
const classes = process.argv.slice(2).length ? process.argv.slice(2) : Object.keys(all), SIZE = 300, FRAMES = 22
fs.mkdirSync(OUT, { recursive: true })
if (classes.length > 1) {   // painting is one long sum per pixel, so every class gets its own process
  const codes = await Promise.all(classes.map(c => new Promise(ok => spawn(process.execPath, [import.meta.filename, c], { stdio: 'inherit' }).on('close', ok))))
  await import('./choices_page.mjs')
  process.exit(codes.some(Boolean) ? 1 : 0)
}
const data = {}
const jobs = classes.flatMap(cls => Object.entries(all[cls]).flatMap(([part, ids]) => ids.map((id, i) => ({ cls, part, id, i }))))

const CALM = { style: 'stylized', bloom: 0, heat: 0 }   // glow and haze only turn into dirty rims once painted flat

/** The camera height that shows the whole effect: draw it small and wide first and see how far it reaches. */
async function fit(page, id, d) {
  const H = 26, n = 14, s = 208, y = 3, look = exposure => page.call('shoot', { id, settings: { ...CALM, exposure }, times: Array.from({ length: n }, (_, i) => (.06 + .86 * i / (n - 1)) * d), size: s, columns: n, cam: { tilt: TILT, height: H, y }, fine: 1 })
  const { boxes, blown } = await look(1)
  let exposure = 1
  for (const e of blown > .14 ? [.45, .2, .1] : []) { exposure = e; if ((await look(e)).blown < .14) break }
  // Smoke at the rim does not count: take the frame that is larger than nine in ten.
  const at = (f, q) => { const v = boxes.filter(Boolean).map(f).sort((a, b) => a - b); return v[Math.min(v.length - 1, Math.floor(v.length * q))] }
  const wide = 2 * at(b => Math.max(s / 2 - b[0], b[2] - s / 2), .8), top = s - at(b => s - b[1], .8), low = at(b => b[3], .8), high = low - top, m = H / s, c = Math.cos(TILT * Math.PI / 180)
  return { height: Math.min(20, Math.max(2.2, Math.max(wide, high) * m * 1.06)), y: y + (s / 2 - (top + low) / 2) * m / c, settings: { ...CALM, exposure } }
}

await Promise.all(Array.from({ length: Math.min(2, jobs.length) }, async () => {
  const page = await open()
  try {
    for (let j; j = jobs.shift();) {
      const rec = await page.call('record', j.id), d = rec.duration, view = await fit(page, j.id, d)
      const { frames, cut } = await clip(page, { id: j.id, from: .05, to: .95, frames: FRAMES, tone: j.cls, size: SIZE, look: j.part === 'ult' && j.id > 4000 ? 'keep' : 'ink', solid: j.id > 4000 ? [.5, .62] : j.id > 2700 && j.id < 2900 ? [.75, .88] : undefined, ...view })
      const cv = createCanvas(SIZE * FRAMES / 2, SIZE * 2), g = cv.getContext('2d'), one = createCanvas(SIZE, SIZE), t = one.getContext('2d')
      frames.forEach((f, i) => { t.putImageData(f, 0, 0); g.drawImage(one, i % (FRAMES / 2) * SIZE, Math.floor(i / (FRAMES / 2)) * SIZE) })
      fs.writeFileSync(`${OUT}${j.cls}-${j.id}.webp`, cv.toBuffer('image/webp', 82))
      data[`${j.cls}-${j.id}`] = { cls: j.cls, part: j.part, id: j.id, name: rec.short ?? rec.name, seconds: Math.round(d * 10) / 10, order: j.i }
      if (cut > .03) console.log(`${j.cls} ${j.id} ${rec.short}: ${Math.round(cut * 100)}% of the edge is cut, height ${view.height.toFixed(1)}`)
    }
  } finally { await page.close() }
}))
fs.writeFileSync(`${OUT}data-${classes[0]}.json`, JSON.stringify(data))
console.log(`${classes[0]}: ${Object.keys(data).length} effects`)
