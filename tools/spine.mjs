// Shared Spine 3.8 helpers: build an Axie from its gene, load a Chimera from the kit, pose, draw.
// Uses the packages already listed in tools/package.json. Pictures come from the public Axie CDN and are cached.
import fs from 'node:fs'
import path from 'node:path'
import { createRequire } from 'node:module'
const require = createRequire(new URL('./package.json', import.meta.url))
export const { createCanvas, loadImage } = require('@napi-rs/canvas')
const S = require('@pixi-spine/runtime-3.8')
const { initAxieMixer, getAxieSpineFromGenes, getVariantAttachmentPath, getAxieColorPartShift } = require('@axieinfinity/mixer')

export const ROOT = path.resolve(import.meta.dirname, '..')
const CACHE = path.join(process.env.HOME, '.cache/axie-build')
export const KIT = (process.env.AXIE_KIT || CACHE + '/repos/axie-origins-asset-kit') + '/Assets/OriginsKit/'
const CDN = 'https://axiecdn.axieinfinity.com/mixer-stuffs/v6/', PICS = CACHE + '/axie-cdn/'
fs.mkdirSync(PICS, { recursive: true })
export const readJson = f => JSON.parse(fs.readFileSync(f, 'utf8'))
const DATA = path.dirname(require.resolve('@axieinfinity/mixer/package.json')) + '/dist/data/axie-2d-v3-stuff-'
initAxieMixer(...['genes', 'samples', 'variant', 'animations'].map(k => readJson(DATA + k + '.json')))

const region = img => ({ u: 0, v: 0, u2: 1, v2: 1, width: img.width, height: img.height, originalWidth: img.width, originalHeight: img.height,
  offsetX: 0, offsetY: 0, rotate: false, index: -1, size: null, texture: {}, img, pixiOffsetY: 0, spineOffsetY: 0 })
const loader = pics => new S.AtlasAttachmentLoader({ findRegion: n => { if (!pics[n]) throw Error('no picture: ' + n); return region(pics[n]) } })

/** Every Axie in .local/axie-json, without owner or given name. Those never leave that folder. */
export function axieList() {
  const dir = ROOT + '/.local/axie-json/', seen = new Map()
  for (const f of fs.readdirSync(dir)) for (const a of readJson(dir + f)) seen.set(a.id, { id: a.id, gene: a.newGenes, cls: a.class.toLowerCase() })
  return [...seen.values()]
}
export function combo(gene) {
  const c = getAxieSpineFromGenes(gene).combo
  return c instanceof Map ? Object.fromEntries(c) : c
}
const busy = new Map(), queue = []
let open = 0
/** At most 16 downloads at a time: the CDN drops connections beyond that. */
async function get(url, tries = 4) {
  if (open >= 16) await new Promise(ok => queue.push(ok))
  open++
  try {
    const r = await fetch(url, { signal: AbortSignal.timeout(20000) })
    if (r.ok) return Buffer.from(await r.arrayBuffer())
    if (r.status < 500) throw Object.assign(Error(r.status + ' ' + url), { final: true })
    throw Error(r.status + ' ' + url)
  } catch (e) {
    if (e.final || tries < 2) throw e
  } finally { open--; queue.shift()?.() }
  await new Promise(ok => setTimeout(ok, 300))
  return get(url, tries - 1)
}
/** A file from the web, downloaded once into `file`. */
export function cached(url, file) {
  if (!busy.has(file)) busy.set(file, (async () => {
    if (!fs.existsSync(file)) { const b = await get(url); fs.writeFileSync(file + '.part', b); fs.renameSync(file + '.part', file) }
    return fs.readFileSync(file)
  })())
  return busy.get(file)
}
const picture = async url => loadImage(await cached(CDN + url, PICS + url.replaceAll('/', '_')))
/** Picture paths come from the skeleton's own attachments: `combo` misses extras such as mouth-bite and stretched legs. */
export async function axie(gene) {
  const r = getAxieSpineFromGenes(gene, new Map(), false)
  if (r.error) throw r.error
  const sk = r.skeletonDataAsset, shift = getAxieColorPartShift(r.variant), need = {}, pics = {}
  for (const s of sk.skins) for (const [slot, as] of Object.entries(s.attachments || {})) for (const [n, a] of Object.entries(as)) {
    const p = a.path || a.name || n
    need[p] = getVariantAttachmentPath(slot, p, r.variant, shift)
  }
  await Promise.all(Object.entries(need).map(async ([k, u]) => { pics[k] = await picture(u) }))
  return ready(new S.SkeletonJson(loader(pics)).readSkeletonData(sk))
}
export async function chimera(name) {
  const dir = KIT + 'PvE/Chimeras/' + name + '/', files = fs.readdirSync(dir), atlas = files.find(f => /\.atlas(\.txt)?$/.test(f))
  let page = null, cur = null
  const pics = {}, list = []
  for (const l of fs.readFileSync(dir + atlas, 'utf8').split(/\r?\n/)) {
    if (!l.trim()) { page = null; continue }
    if (!page) { page = await loadImage(fs.readFileSync(dir + l.trim())); continue }
    const kv = l.match(/^\s*(\w+):\s*(.*)$/)
    if (!kv) list.push(cur = { name: l.trim(), page })
    else if (cur?.page === page) cur[kv[1]] = kv[2].includes(',') ? kv[2].split(',').map(Number) : kv[2]
  }
  for (const r of list) {
    const [w, h] = r.size, [ow, oh] = r.orig, [ox, oy] = r.offset, c = createCanvas(ow, oh), g = c.getContext('2d')
    g.translate(ox, oh - oy - h)
    if (r.rotate === 'true') { g.translate(w, 0); g.rotate(Math.PI / 2); g.drawImage(r.page, r.xy[0], r.xy[1], h, w, 0, 0, h, w) }
    else g.drawImage(r.page, r.xy[0], r.xy[1], w, h, 0, 0, w, h)
    pics[r.name] = c
  }
  const skel = files.find(f => /\.skel(\.bytes)?$/.test(f))
  return ready(new S.SkeletonBinary(loader(pics)).readSkeletonData(new Uint8Array(fs.readFileSync(dir + skel))))
}
function ready(data) {
  for (const s of data.skins) for (const m of s.attachments) for (const a of Object.values(m || {})) if (a instanceof S.RegionAttachment) a.updateOffset()
  return data
}

export const isMesh = a => a instanceof S.MeshAttachment
export const drawable = a => (a instanceof S.RegionAttachment || a instanceof S.MeshAttachment) && !!a.region?.img
/** World points of an attachment, bound to a slot whether or not it is showing now. Axes as in Godot: y down, origin at the feet, facing left. */
export function points(slot, a) {
  const v = new Float32Array(isMesh(a) ? a.worldVerticesLength : 8)
  if (isMesh(a)) a.computeWorldVertices(slot, 0, v.length, v, 0, 2)
  else a.computeWorldVertices(slot.bone, v, 0, 2)
  return v
}
export const uvs = a => isMesh(a) ? a.regionUVs : [0, 1, 0, 0, 1, 0, 1, 1]
export const tris = a => isMesh(a) ? a.triangles : [0, 1, 2, 0, 2, 3]
/** A skeleton posed at time t of an animation, always from the setup pose so frames do not depend on each other. */
export function poser(data) {
  const sk = new S.Skeleton(data)
  return (anim, t) => {
    const a = data.findAnimation(anim)
    if (!a) throw Error('no animation: ' + anim)
    sk.setToSetupPose()
    a.apply(sk, 0, t, false, [], 1, S.MixBlend?.setup ?? 0, S.MixDirection?.mixIn ?? 0)
    sk.updateWorldTransform()
    return sk
  }
}

function tri(g, img, p, t) {
  const [x0, y0, x1, y1, x2, y2] = p, [u0, v0, u1, v1, u2, v2] = t, d = (u1 - u0) * (v2 - v0) - (u2 - u0) * (v1 - v0)
  if (!d) return
  const a = ((x1 - x0) * (v2 - v0) - (x2 - x0) * (v1 - v0)) / d, c = ((x2 - x0) * (u1 - u0) - (x1 - x0) * (u2 - u0)) / d
  const b = ((y1 - y0) * (v2 - v0) - (y2 - y0) * (v1 - v0)) / d, e = ((y2 - y0) * (u1 - u0) - (y1 - y0) * (u2 - u0)) / d
  const cx = (x0 + x1 + x2) / 3, cy = (y0 + y1 + y2) / 3, k = (x, y) => { const q = Math.hypot(x - cx, y - cy) || 1; return [x + (x - cx) / q * 2, y + (y - cy) / q * 2] }
  g.save(); g.beginPath(); g.moveTo(...k(x0, y0)); g.lineTo(...k(x1, y1)); g.lineTo(...k(x2, y2)); g.clip()
  g.transform(a, b, c, e, x0 - a * u0 - c * v0, y0 - b * u0 - e * v0); g.drawImage(img, 0, 0); g.restore()
}
/** The picture multiplied by a slot colour, for hits that turn a Chimera red. */
function dyed(img, [r, g, b]) {
  if (r > .99 && g > .99 && b > .99) return img
  const c = createCanvas(img.width, img.height), q = c.getContext('2d')
  q.drawImage(img, 0, 0); q.globalCompositeOperation = 'multiply'; q.fillStyle = `rgb(${r * 255},${g * 255},${b * 255})`; q.fillRect(0, 0, c.width, c.height)
  q.globalCompositeOperation = 'destination-in'; q.drawImage(img, 0, 0)
  return c
}
/** Reference drawing by the original runtime. Same axes as points(). */
export function draw(sk, g, skip = () => false) {
  for (const s of sk.drawOrder) {
    const a = s.getAttachment()
    if (!drawable(a) || skip(s)) continue
    const img = dyed(a.region.img, [0, 1, 2].map(i => ['r', 'g', 'b'].map(k => sk.color[k] * s.color[k] * a.color[k])[i])), v = points(s, a), uv = uvs(a), ix = tris(a)
    g.globalAlpha = Math.max(0, Math.min(1, sk.color.a * s.color.a * a.color.a))
    if (!isMesh(a)) {
      g.save()  // a flat picture is one affine draw, with no seam between two triangles
      g.transform((v[4] - v[2]) / img.width, (v[5] - v[3]) / img.width, (v[0] - v[2]) / img.height, (v[1] - v[3]) / img.height, v[2], v[3])
      g.drawImage(img, 0, 0); g.restore()
    } else for (let i = 0; i < ix.length; i += 3) {
      const p = [], t = []
      for (let k = 0; k < 3; k++) { const j = ix[i + k] * 2; p.push(v[j], v[j + 1]); t.push(uv[j] * img.width, uv[j + 1] * img.height) }
      tri(g, img, p, t)
    }
  }
  g.globalAlpha = 1
}
