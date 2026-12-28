// Runs inside headless Chrome, on top of the untouched Eteru sources. Draws one effect with our own camera and a clear background.
import '/src/runtime.js'
import { createStage } from '/src/engine/scene.js'
import { setupSceneProviders } from '/src/sceneProviders.js'
import { matte } from '/src/export/ports/roblox/matte.js'
import { stateOf } from '/src/api/state.js'
import { byId } from '/src/catalog/collection.js'

setupSceneProviders()
const canvas = document.querySelector('#view')
let stage

/** Low camera far away with a narrow lens: nearly parallel, so a circle on the ground has the shape of a ground tile. */
function look({ tilt, turn = 0, height, y = 0 }, front = null) {
  const { camera, controls } = stage, fov = 6, d = height / 2 / Math.tan(fov * Math.PI / 360), a = tilt * Math.PI / 180, b = turn * Math.PI / 180
  camera.near = Math.max(.1, d - 40); camera.far = front === null ? d + 60 : d - front   // front: only what is nearer than the middle by that much
   camera.fov = fov
  controls.minDistance = 0; controls.maxDistance = 1e4; controls.minPolarAngle = 0; controls.maxPolarAngle = Math.PI
  controls.target.set(0, y, 0)
  camera.position.set(Math.sin(b) * Math.cos(a) * d, y + Math.sin(a) * d, Math.cos(b) * Math.cos(a) * d)
  camera.lookAt(0, y, 0); camera.updateProjectionMatrix(); camera.updateMatrixWorld()
}
window.__fx = {
  ready: true,
  list: () => [...byId.values()].map(a => ({ id: a.id, name: a.name ?? a.short, kind: a.kind, duration: a.duration, colors: a.colors, loop: !!a.loop, mods: (a.mods ?? []).length })),
  record: id => byId.get(id),
  state: (id, settings) => stateOf(byId.get(id), settings),
  /** Frames of one effect laid out in a grid, drawn `fine` times larger and scaled down for smooth edges. Returns a PNG and, per frame, the box of what shows.
   *  split: how far in front of the middle a thing must be to count as front; then a second PNG says, per point, how much of the light is front. */
  shoot({ id, settings = {}, times, size, columns, cam, back = null, fine = 2, split = null }) {
    const s = { mods: [], lod: 0, kind: 'sparks', ...stateOf(byId.get(id), { mood: 'none', shot: 'fixed', shake: 0, ...settings }) }
    stage ??= createStage(canvas, s)
    stage.configure(s)
    stage.setPreviewActor('off')
    const [sw, sh] = Array.isArray(size) ? size : [size, size], w = sw * fine, h = sh * fine, batch = stage.beginCapture(w, h, true), tile = new OffscreenCanvas(w, h), t = tile.getContext('2d', { willReadFrequently: true })
    const out = document.createElement('canvas'), boxes = []
    let shown = 0, blown = 0   // how much of the effect is burnt out to white
    out.width = columns * sw; out.height = Math.ceil(times.length / columns) * sh
    const g = out.getContext('2d'), out2 = split === null ? null : document.createElement('canvas'), g2 = out2?.getContext('2d')
    if (out2) { out2.width = out.width; out2.height = out.height }
    if (back) { g.fillStyle = back; g.fillRect(0, 0, out.width, out.height) }
    try {
      look(cam)
      const read = image => { t.clearRect(0, 0, w, h); t.drawImage(image, 0, 0); return t.getImageData(0, 0, w, h) }
      times.forEach((at, i) => {
        look(cam)
        const pic = read(batch.frame(at))
        look(cam)
        const lit = read(batch.frame(at, { black: true }))
        if (out2) {
          look(cam, split)
          const near = read(batch.frame(at, { black: true })), a = near.data, b = lit.data
          for (let k = 0; k < a.length; k += 4) { const whole = Math.max(b[k], b[k + 1], b[k + 2]), v = whole < 6 ? 0 : Math.min(255, 255 * Math.max(a[k], a[k + 1], a[k + 2]) / whole); a[k] = a[k + 1] = a[k + 2] = v; a[k + 3] = 255 }
          t.putImageData(near, 0, 0); g2.imageSmoothingQuality = 'high'; g2.drawImage(tile, i % columns * sw, Math.floor(i / columns) * sh, sw, sh)
        }
        matte(pic.data, lit.data)
        let x0 = w, y0 = h, x1 = -1, y1 = -1
        for (let y = 0; y < h; y++) for (let x = 0; x < w; x++) if (pic.data[(y * w + x) * 4 + 3] > 10) { const i = (y * w + x) * 4; if (pic.data[i + 3] > 128) { shown++; if (pic.data[i] + pic.data[i + 1] + pic.data[i + 2] > 690) blown++ } if (x < x0) x0 = x; if (x > x1) x1 = x; if (y < y0) y0 = y; if (y > y1) y1 = y }
        boxes.push(x1 < 0 ? null : [x0, y0, x1, y1].map(v => v / fine))
        t.putImageData(pic, 0, 0)
        g.imageSmoothingQuality = 'high'; g.drawImage(tile, i % columns * sw, Math.floor(i / columns) * sh, sw, sh)
      })
    } finally { batch.close() }
    return { png: out.toDataURL('image/png').split(',')[1], front: out2?.toDataURL('image/png').split(',')[1], boxes, blown: blown / Math.max(1, shown), duration: s.duration / ((s.rate ?? 1) * (s.energy ?? 1)), loop: !!s.loop }
  }
}
