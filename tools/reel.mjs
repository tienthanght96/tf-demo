// Bakes the large effects of the last scene, named in tools/reels.json, into game/vfx/<name>.reel: full size, one picture per frame.
// node tools/reel.mjs [name...]      SHEET=folder: also a small sheet of twenty frames, to look at
// air 0: that pass of Eteru copies every bright line to both sides, which at this size shows as ghosts.
// A .reel: the length of a JSON head (4 bytes), the head, then WebP pictures one after another. In each picture the upper two thirds are the
// light on black; below, at half size, left how much it hides and right how much of it is in front of the fighter standing in it.
import fs from 'node:fs'
import { ROOT, readJson, createCanvas, loadImage } from './spine.mjs'
import { open } from './eteru.mjs'
import { TONE } from './ink.mjs'

const OUT = ROOT + '/game/vfx/', TILT = readJson(ROOT + '/game/data/arena.json').tilt, all = readJson(import.meta.dirname + '/reels.json')
const names = process.argv.slice(2).length ? process.argv.slice(2) : Object.keys(all), AT_ONCE = 6

/** Where in the effect (0..1) a frame is taken: straight lines between the keys [part of the reel, part of the effect]. */
export function moment(keys, k) {
  for (let i = 1; i < keys.length; i++) if (k <= keys[i][0] || i === keys.length - 1) { const [a, b] = [keys[i - 1], keys[i]]; return a[1] + (b[1] - a[1]) * (k - a[0]) / (b[0] - a[0]) }
}

/** Dark ground that only shows light must not hide what is below it: it hides no more than it shines. */
export function clear(d) {
  for (let k = 0; k < d.length; k += 4) {
    const a = d[k + 3] / 255, lit = Math.max(d[k], d[k + 1], d[k + 2]) / 255 * a, b = Math.min(a, Math.max(0, lit * 1.5 - .02))
    if (b < a) { const f = b ? a / b : 0; for (let c = 0; c < 3; c++) d[k + c] = Math.min(255, d[k + c] * f); d[k + 3] = b * 255 }
  }
}

async function bake(page, name) {
  const r = { size: 1200, frames: 72, ...all[name] }, Z = r.size, n = r.frames, dur = (await page.call('record', r.id)).duration, times = Array.from({ length: n }, (_, i) => moment(r.keys, i / (n - 1)) * dur), pics = []
  for (let from = 0; from < n; from += AT_ONCE) {
    const part = times.slice(from, from + AT_ONCE), cam = { tilt: TILT, turn: r.turn ?? 0, height: r.height, y: r.y }
    const s = await page.call('shoot', { id: r.id, settings: { style: 'cinematic', air: 0, ...(r.own ? {} : { colors: TONE[r.tone].slice(0, 3) }), ...r.settings }, times: part, size: Z, columns: part.length, cam, fine: 2, split: r.split })
    const [pic, front] = await Promise.all([s.png, s.front].map(p => loadImage(Buffer.from(p, 'base64'))))
    part.forEach((_, i) => {
      const cv = createCanvas(Z, Z), g = cv.getContext('2d'); g.drawImage(pic, -i * Z, 0)
      const img = g.getImageData(0, 0, Z, Z); if (r.clear) clear(img.data); g.putImageData(img, 0, 0)
      const near = createCanvas(Z, Z); near.getContext('2d').drawImage(front, -i * Z, 0)
      pics.push({ cv, img, near })
    })
  }
  let x0 = Z, y0 = Z, x1 = 0, y1 = 0; const shine = [], sum = [0, 0, 0]
  for (const { img: { data: d } } of pics) {
    let lit = 0
    for (let y = 0; y < Z; y++) for (let x = 0; x < Z; x++) { const i = (y * Z + x) * 4, a = d[i + 3] / 255; if (a) { const v = a * Math.max(d[i], d[i + 1], d[i + 2]); lit += v; for (let c = 0; c < 3; c++) sum[c] += a * d[i + c]; if (v > 7) { if (x < x0) x0 = x; if (x > x1) x1 = x; if (y < y0) y0 = y; if (y > y1) y1 = y } } }
    shine.push(lit)
  }
  const even = v => Math.floor(v / 4) * 4, bx = even(Math.max(0, x0 - 2)), by = even(Math.max(0, y0 - 2)), w = Math.min(Z - bx, even(x1 - bx + 6)), h = Math.min(Z - by, even(y1 - by + 6)), unit = Z / r.height
  const cut = [y0 < 2 && 'top', y1 > Z - 3 && 'bottom', x0 < 2 && 'left', x1 > Z - 3 && 'right'].filter(Boolean)
  const parts = pics.map(({ cv, img, near }) => {
    const out = createCanvas(w, h * 1.5), g = out.getContext('2d'); g.fillStyle = '#000'; g.fillRect(0, 0, w, h * 1.5); g.imageSmoothingQuality = 'high'
    g.drawImage(cv, -bx, -by)
    for (let k = 0; k < img.data.length; k += 4) img.data[k] = img.data[k + 1] = img.data[k + 2] = 255
    cv.getContext('2d').putImageData(img, 0, 0)
    g.fillRect(0, h, w, h / 2); g.save(); g.beginPath(); g.rect(0, h, w / 2, h / 2); g.clip(); g.drawImage(cv, bx, by, w, h, 0, h, w / 2, h / 2); g.restore()
    g.save(); g.beginPath(); g.rect(w / 2, h, w / 2, h / 2); g.clip(); g.filter = 'blur(2px)'; g.drawImage(near, bx, by, w, h, w / 2, h, w / 2, h / 2); g.restore()
    return { out, webp: out.toBuffer('image/webp', r.quality ?? 72) }
  })
  const top = Math.max(...shine), most = Math.max(...sum) || 1
  const head = Buffer.from(JSON.stringify({ side: Z, cell: [w, h], count: n, foot: [Z / 2 - bx, Z / 2 + r.y * Math.cos(TILT * Math.PI / 180) * unit - by].map(v => Math.round(v * 10) / 10), unit: Math.round(unit * 100) / 100, hit: r.hit,
    hue: '#' + sum.map(v => Math.round(v / most * 255).toString(16).padStart(2, '0')).join(''), shine: shine.map(v => Math.round(v / top * 100) / 100), sizes: parts.map(p => p.webp.length) }))
  const len = Buffer.alloc(4); len.writeUInt32LE(head.length)
  fs.writeFileSync(OUT + name + '.reel', Buffer.concat([len, head, ...parts.map(p => p.webp)]))
  console.log(`${name.padEnd(12)} ${n} frames ${w}x${h}, ${Math.round(fs.statSync(OUT + name + '.reel').size / 1024)} KB${cut.length ? ', CUT AT THE ' + cut.join(' AND ') : ''}`)
  if (process.env.SHEET) {
    const q = 320, cv = createCanvas(q * 5, q * 4), g = cv.getContext('2d'); g.font = '18px sans-serif'; g.imageSmoothingQuality = 'high'
    for (let i = 0; i < 20; i++) { const f = Math.round(i / 19 * (n - 1)), x = i % 5 * q, y = Math.floor(i / 5) * q, k = Math.min(q / w, q / h); g.drawImage(parts[f].out, 0, 0, w, h, x, y, w * k, h * k); g.drawImage(parts[f].out, w / 2, h, w / 2, h / 2, x + q - 84, y, 84, 84 * h / w); g.fillStyle = '#fff'; g.fillText(`${f}  ${(times[f] / dur).toFixed(2)}`, x + 6, y + 20) }
    fs.writeFileSync(`${process.env.SHEET}/${name}.png`, cv.toBuffer('image/png'))
  }
}

if (import.meta.filename === process.argv[1]) {
  const todo = [...names]
  await Promise.all(Array.from({ length: Math.min(3, todo.length) }, async () => { const page = await open(); try { for (let name; name = todo.shift();) { if (!all[name]) throw Error('no recipe called ' + name); await bake(page, name) } } finally { await page.close() } }))
}
