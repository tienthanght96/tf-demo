// Packs the terrarium tiles and objects named in game/data/arena.json into one picture: game/art/arena.webp and arena.json.
// The sheets are Sky Mavis art from the terrarium site; they are kept in ~/.cache/axie-build/terrarium.
import fs from 'node:fs'
import { ROOT, readJson, createCanvas, loadImage } from './spine.mjs'

const SHEETS = process.env.HOME + '/.cache/axie-build/terrarium/', OUT = ROOT + '/game/art/', WIDTH = 1024, PAD = 2
const plan = readJson(ROOT + '/game/data/arena.json'), land = readJson(SHEETS + 'terrain.json'), things = readJson(SHEETS + 'objects.json').frames
const [landImg, thingImg] = await Promise.all(['terrain.webp', 'objects.webp'].map(f => loadImage(SHEETS + f)))
const tiles = [...new Set(Object.values(plan.map.legend))], objects = [...new Set([...plan.props, ...plan.flat].map(p => p[0]))]
const items = [
  ...tiles.map(name => { const i = land.names.indexOf(name); if (i < 0) throw Error('no tile ' + name); return { name, img: landImg, x: i % land.columns * land.tilewidth, y: Math.floor(i / land.columns) * land.tileheight, w: land.tilewidth, h: land.tileheight } }),
  ...objects.map(name => { const f = things[name]; if (!f) throw Error('no object ' + name); return { name, img: thingImg, ...f } })
].sort((a, b) => b.h - a.h)
let x = PAD, y = PAD, row = 0
for (const it of items) { if (x + it.w + PAD > WIDTH) { x = PAD; y += row + PAD * 2; row = 0 } it.at = [x, y]; x += it.w + PAD * 2; row = Math.max(row, it.h) }
const cv = createCanvas(WIDTH, y + row + PAD), g = cv.getContext('2d')
for (const it of items) g.drawImage(it.img, it.x, it.y, it.w, it.h, ...it.at, it.w, it.h)
fs.mkdirSync(OUT, { recursive: true })
fs.writeFileSync(OUT + 'arena.webp', cv.toBuffer('image/webp', 92))
// An object stands `foot` pixels above the lower edge of its picture: the sheet gives how far the picture hangs below the tile centre.
fs.writeFileSync(OUT + 'arena.json', JSON.stringify(Object.fromEntries(items.map(it => [it.name, [...it.at, it.w, it.h]]))).replace(/\],/g, '],\n') + '\n')
console.log(`arena: ${tiles.length} tiles, ${objects.length} objects, ${cv.width}x${cv.height}, ${Math.round(fs.statSync(OUT + 'arena.webp').size / 1024)} KB`)
