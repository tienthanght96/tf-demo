// Fetches the Axie Classic card of every part of the team into game/art/cards/ and writes game/data/cards.json.
// A part without a card of its own (Summer, Japan, Nightmare...) borrows one of the same class and kind.
import fs from 'node:fs'
import { ROOT, KIT, readJson, createCanvas, loadImage, cached } from './spine.mjs'

const CACHE = process.env.HOME + '/.cache/axie-build/cards/'
const OUT = ROOT + '/game/art/cards/'
export const KINDS = ['back', 'horn', 'mouth', 'tail']
const NUMBERS = { mouth: ['02', '04', '08', '10'], other: ['02', '04', '06', '08', '10', '12'] }
/** The three secret classes have no parts of their own: each counts as one of the two it is bred from. */
export const PLAIN = { dawn: 'bird', dusk: 'reptile', mech: 'bug' }
/** Card of part `i` of an Axie, such as aquatic-back-06. */
export function cardOf(a, i) {
  const kind = KINDS[i], [, cls, no] = a[kind].match(/^(beast|aquatic|plant|bird|bug|reptile)-(?:mystic-)?(\d\d)/) ?? [], list = NUMBERS[kind] ?? NUMBERS.other
  return cls ? `${cls}-${kind}-${no}` : `${PLAIN[a.cls] ?? a.cls}-${kind}-${list[(Number(a.id) + i) % list.length]}`
}
if (process.argv[1] === import.meta.filename) {
fs.mkdirSync(CACHE, { recursive: true })
const names = new Map(Object.values(readJson(KIT + '/Catalogs/cards.json').items).filter(c => c.stage === 1).map(c => [c.abilityId, c.name]))
const cards = {}, hands = {}
for (const a of readJson(ROOT + '/game/data/axies.json')) hands[a.id] = KINDS.map((kind, i) => {
  const id = cardOf(a, i)
  cards[id] ??= { name: names.get(id) ?? id, cls: id.split('-')[0], part: kind }
  return id
})
fs.mkdirSync(OUT, { recursive: true })
await Promise.all(Object.keys(cards).map(async id => {
  const img = await loadImage(await cached(`https://classic.axieinfinity.com/art/cards/${id}.png`, CACHE + id + '.png')), cv = createCanvas(img.width, img.height)
  cv.getContext('2d').drawImage(img, 0, 0)
  fs.writeFileSync(OUT + id + '.webp', cv.toBuffer('image/webp', 84))
  fs.writeFileSync(OUT + id + '.webp.import', '[remap]\n\nimporter="keep"\n')
}))
const lines = o => '{\n' + Object.entries(o).map(([k, v]) => `\t${JSON.stringify(k)}: ${JSON.stringify(v)}`).join(',\n') + '\n}'
fs.writeFileSync(ROOT + '/game/data/cards.json', `{\n"cards": ${lines(cards)},\n"hands": ${lines(hands)}\n}\n`)
console.log(`cards: ${Object.keys(cards).length} for ${Object.keys(hands).length} axies, ${Math.round(fs.readdirSync(OUT).reduce((s, f) => s + fs.statSync(OUT + f).size, 0) / 1024)} KB`)
}
