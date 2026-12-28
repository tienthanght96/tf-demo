// Bakes the effects named in tools/vfx.json into game/vfx/: one picture per clip, clear background, plus index.json.
// node tools/vfx.mjs [clip...]      without names: all of them
import fs from 'node:fs'
import { ROOT, readJson, createCanvas, loadImage } from './spine.mjs'
import { open, ETERU } from './eteru.mjs'
import { TONE } from './ink.mjs'
import { moment, clear } from './reel.mjs'

const OUT = ROOT + '/game/vfx/', TILT = readJson(ROOT + '/game/data/arena.json').tilt, SIDE = 4096, MOST = 13e6      // sides and pixels of a sheet a web graphics card surely takes
const all = readJson(import.meta.dirname + '/vfx.json'), names = process.argv.slice(2).length ? process.argv.slice(2) : Object.keys(all)
const index = fs.existsSync(OUT + 'index.json') ? readJson(OUT + 'index.json') : {}

/** The largest cells with which `n` frames of w x h fit on one sheet, with the half-size part below: {w, h, columns}. Even sides, so the two parts meet. */
export function fit(w, h, n) {
  for (let f = 1; f > .2; f -= .01) {
    const cw = Math.round(w * f / 2) * 2, ch = Math.round(h * f / 2) * 2
    for (let columns = Math.min(n, Math.floor(SIDE / cw)); columns > 0; columns--) { const high = Math.ceil(n / columns) * ch * 1.5; if (high > SIDE) break; if (columns * cw * high <= MOST) return { w: cw, h: ch, columns } }
  }
  throw Error(`${n} frames of ${w}x${h} do not fit`)
}

/** Draws a clip as Eteru lights it, in the colours of its class (own: true keeps the effect's own), and cuts every frame to the same box.
 *  shine: how much light each frame gives, 0..1, and hue its mean colour: the game lights the ground and the fighters with them. */
export async function clip(page, r, tilt = TILT) {
  const size = r.size, d = (await page.call('record', r.id)).duration, n = r.frames, columns = Math.min(n, Math.max(1, Math.floor(4096 / size)))
  const times = Array.from({ length: n }, (_, i) => moment(r.keys ?? [[0, r.from], [1, r.to]], i / Math.max(1, n - 1)) * d)
  const shot = await page.call('shoot', { id: r.id, settings: { style: r.style ?? 'cinematic', air: 0, ...(r.own ? {} : { colors: TONE[r.tone].slice(0, 3) }), ...r.settings }, times, size, columns, cam: { tilt, turn: r.turn ?? 0, height: r.height, y: r.y }, fine: r.fine ?? 2 })
  const pic = await loadImage(Buffer.from(shot.png, 'base64')), cv = createCanvas(size, size), g = cv.getContext('2d')
  const frames = times.map((_, i) => { g.clearRect(0, 0, size, size); g.drawImage(pic, i % columns * size, Math.floor(i / columns) * size, size, size, 0, 0, size, size); const f = g.getImageData(0, 0, size, size); if (r.clear) clear(f.data); return f })
  let x0 = size, y0 = size, x1 = 0, y1 = 0, cut = 0
  const shine = [], sum = [0, 0, 0]
  for (const f of frames) {
    let edge = 0, lit = 0
    for (let y = 0; y < size; y++) for (let x = 0; x < size; x++) { const i = (y * size + x) * 4, a = f.data[i + 3] / 255; if (a) { lit += a * Math.max(f.data[i], f.data[i + 1], f.data[i + 2]); for (let c = 0; c < 3; c++) sum[c] += a * f.data[i + c] } if (f.data[i + 3] > 12) { if (x < x0) x0 = x; if (x > x1) x1 = x; if (y < y0) y0 = y; if (y > y1) y1 = y; if (!x || !y || x === size - 1 || y === size - 1) edge++ } }
    shine.push(lit); cut = Math.max(cut, edge / (size * 4))
  }
  const unit = size / r.height, foot = [size / 2, size / 2 + r.y * Math.cos(tilt * Math.PI / 180) * unit]
  const top = Math.max(...shine), most = Math.max(...sum) || 1
  return { frames, shine: shine.map(v => Math.round(v / top * 100) / 100), hue: '#' + sum.map(v => Math.round(v / most * 255).toString(16).padStart(2, '0')).join(''), box: [Math.max(0, x0 - 1), Math.max(0, y0 - 1), Math.min(size, x1 + 2), Math.min(size, y1 + 2)], foot, unit, cut }
}

if (import.meta.filename === process.argv[1]) {
  fs.mkdirSync(OUT, { recursive: true })
  const todo = [...names]
  await Promise.all(Array.from({ length: Math.min(4, names.length) }, async () => {
    const page = await open()
    try {
      for (let name; name = todo.shift();) {
        const r = all[name]; if (!r) throw Error('no recipe called ' + name)
        const { frames, shine, hue, box: [x0, y0, x1, y1], foot, unit, cut } = await clip(page, r), fw = x1 - x0, fh = y1 - y0
        const { w, h, columns } = fit(fw, fh, frames.length), zoom = fw / w, W = columns * w, H = Math.ceil(frames.length / columns) * h
        // Upper part: the light itself, on black. Below, at half size: how much it hides. Two plain pictures pack four times smaller than one with a clear background.
        const cv = createCanvas(W, H * 1.5), g = cv.getContext('2d'), one = createCanvas(r.size, r.size), t = one.getContext('2d')
        g.fillStyle = '#000'; g.fillRect(0, 0, cv.width, cv.height); g.imageSmoothingQuality = 'high'
        frames.forEach((f, i) => {
          const x = i % columns * w, y = Math.floor(i / columns) * h
          t.putImageData(f, 0, 0); g.drawImage(one, x0, y0, fw, fh, x, y, w, h)
          for (let k = 0; k < f.data.length; k += 4) f.data[k] = f.data[k + 1] = f.data[k + 2] = 255
          t.putImageData(f, 0, 0); g.drawImage(one, x0, y0, fw, fh, x / 2, H + y / 2, w / 2, h / 2)
        })
        fs.writeFileSync(OUT + name + '.webp', cv.toBuffer('image/webp', r.quality ?? 80))
        fs.writeFileSync(OUT + name + '.webp.import', '[remap]\n\nimporter="keep"\n')   // shipped as it is: Godot would unpack it into a larger file
        index[name] = { cell: [w, h], columns, count: frames.length, fps: r.fps, foot: [foot[0] - x0, foot[1] - y0].map(v => Math.round(v / zoom * 10) / 10), zoom: Math.round(zoom * 1000) / 1000, unit: Math.round(unit * 100) / 100, hue, shine, cut: Math.round(cut * 1000) / 1000 }
        console.log(`${name.padEnd(12)} ${frames.length} frames ${w}x${h}${zoom > 1.02 ? ` (shown ${zoom.toFixed(2)} times larger)` : ''}, ${Math.round(fs.statSync(OUT + name + '.webp').size / 1024)} KB${cut > .01 ? `, ${Math.round(cut * 100)}% OF THE FRAME EDGE IS CUT` : ''}`)
      }
    } finally { await page.close() }
  }))
  fs.writeFileSync(OUT + 'index.json', '{\n' + Object.keys(all).filter(k => index[k]).map(k => `${JSON.stringify(k)}: ${JSON.stringify(index[k])}`).join(',\n') + '\n}\n')
  for (const f of ['LICENSE', 'NOTICE']) if (fs.existsSync(ETERU + '/' + f)) fs.copyFileSync(ETERU + '/' + f, OUT + 'ETERU-' + f + '.txt')
}
