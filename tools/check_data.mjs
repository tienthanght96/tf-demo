// Nothing private and nothing from the kit's effects may enter game/. Owners and given names stay in .local/axie-json.
import fs from 'node:fs'
import path from 'node:path'
import { ROOT, readJson, axieList, combo } from './spine.mjs'
import { FOES } from './rig.mjs'
import { cardOf, KINDS } from './cards.mjs'
const files = fs.readdirSync(ROOT + '/game', { recursive: true, withFileTypes: true }).filter(f => f.isFile() && !f.parentPath.includes('.godot')).map(f => path.join(f.parentPath, f.name))
const dir = ROOT + '/.local/axie-json/', secret = new Set()
if (fs.existsSync(dir)) for (const f of fs.readdirSync(dir)) for (const a of readJson(dir + f)) { if (a.owner) secret.add(a.owner.toLowerCase()); if (a.name && !/^Axie #\d+$/.test(a.name) && a.name.length > 5) secret.add(a.name.toLowerCase()) }
let bad = 0
const say = m => { bad++; console.log('WRONG', m) }
for (const f of files) {
  const n = path.relative(ROOT, f), text = fs.readFileSync(f, 'latin1').toLowerCase()
  if (/skill-vfx|web-vfx|originskit/.test(text) && !n.endsWith('.md')) say(n + ' refers to effects of the Origins kit')
  if (/0x[0-9a-f]{40}(?![0-9a-f])/.test(text)) say(n + ' holds what looks like a wallet address')
  if (/\.(json|gd|tscn|md|cfg)$/.test(n)) for (const s of secret) if (text.includes(s)) { say(n + ' holds an owner or a given name'); break }
}
const list = readJson(ROOT + '/game/data/axies.json'), KEYS = 'back,body,cls,gene,horn,id,mouth,tail'
for (const a of list) if (Object.keys(a).sort().join() !== KEYS) say(`axie ${a.id} carries other fields`)
if (new Set(list.map(a => a.cls)).size !== 6) say('the team does not cover six classes')

// Every name the rules use exists for the view and in both languages, and nothing is left over.
const B = ROOT + '/game/data/', rules = readJson(B + 'rules.json'), skills = readJson(B + 'skills.json'), looks = readJson(B + 'looks.json'), vi = readJson(B + 'text.vi.json'), en = readJson(B + 'text.en.json'), cards = readJson(B + 'cards.json')
const classes = Object.keys(rules.classes), same = (what, a, b) => { const x = a.filter(k => !b.includes(k)), y = b.filter(k => !a.includes(k)); if (x.length || y.length) say(`${what}: only on one side ${[...x, ...y].join(', ')}`) }
const every = [...Object.keys(rules.skills), ...Object.keys(rules.ults).map(c => c + '-ult')]
same('skills with rules and skills with a look', every, Object.keys(skills))
same('skills', Object.keys(rules.skills), classes.flatMap(c => KINDS.map(k => c + '-' + k)))
same('classes with an ultimate', classes, Object.keys(rules.ults))
same('foes', Object.keys(rules.foes), Object.keys(looks.foes)); same('foes baked', Object.keys(rules.foes), Object.keys(FOES))
same('words', Object.keys(vi), Object.keys(en))
for (const k of [...every, ...classes.map(c => 'cls.' + c), ...Object.keys(rules.foes).map(f => 'foe.' + f)]) if (!vi[k]) say('no words for ' + k)
for (const k in vi) if ([vi, en].some(t => !t[k].trim()) || (vi[k].match(/{\w+}/g) ?? []).join() !== (en[k].match(/{\w+}/g) ?? []).join()) say('the two languages of ' + k + ' do not match')
for (const [k, s] of Object.entries(skills)) if (!looks.beats[s.anim]) say(`${k}: no moment of impact for ${s.anim}`)
for (const [n, f] of Object.entries(rules.foes)) { same(n + ' moves', f.moves.map(m => m.name), Object.keys(looks.foes[n].moves)); if (!classes.includes(f.cls)) say(n + ' has no class') }
for (const [i, w] of rules.waves.entries()) for (const [n, lane] of w.foes) if (!rules.foes[n] || !(lane >= 0 && lane < 5)) say(`wave ${i + 1}: ${n} on lane ${lane}`)
if (rules.waves.filter(w => w.boss).length !== 1 || !rules.waves.at(-1).boss) say('the boss belongs in the last wave, once')
// Every picture the interface asks for is on its sheet, and nothing on the sheet is left over. A name chosen at run time is a class, a state, or stands in quotes somewhere.
const sheet = readJson(ROOT + '/game/art/ui.json'), code = files.filter(f => f.endsWith('.gd') && !f.includes('/tests/')).map(f => fs.readFileSync(f, 'utf8')).join('\n')
const asked = new Set([...classes, ...[...code.matchAll(/Look\.(?:icon|spot|sign_|_long)\([^"\n]*?"([^"]+)"(?:[^"\n]*? else "([^"]+)")?/g)].flatMap(m => m.slice(1)), ...[...code.matchAll(/InkButton\.(?:bowl\(|plate\([^,]*, )"([^"]+)"/g)].map(m => m[1])].filter(Boolean))
for (const n of asked) if (!sheet[n]) say(`the interface asks for a picture "${n}" that is not in ui.json`)
for (const n in sheet) if (!asked.has(n) && !code.includes(`"${n}"`) && !new RegExp(`\\b${n} =`).test(code)) say(`nobody uses the picture "${n}" in ui.json`)
// Every sound that is asked for exists, every file is asked for, every line of the mix belongs to one.
const heard = readJson(ROOT + '/game/sound/index.json'), mixed = readJson(ROOT + '/game/data/sounds.json')
const oggs = fs.readdirSync(ROOT + '/game/sound').filter(f => f.endsWith('.ogg')).map(f => f.slice(0, -4)), named = Object.entries(heard).flatMap(([k, [, n]]) => n === 1 ? [k] : Array.from({ length: n }, (_, i) => `${k}_${i + 1}`))
same('sound files', oggs, named); same('sounds of the skills', every, Object.keys(heard).filter(k => /^(aquatic|plant|bird|beast|bug|reptile)-/.test(k)))
for (const k of [...Object.keys(mixed.sounds), ...mixed.ui, ...mixed.heard]) if (!heard[k]) say(`sounds.json mixes "${k}", which does not exist`)
for (const k in heard) if (!every.includes(k) && !/^star-\d$/.test(k) && !code.includes(`"${k}"`)) say(`nobody plays the sound "${k}"`)
for (const m of code.matchAll(/(?:Sound\.play|_sound)\("([^"%]+)"[),]/g)) if (!heard[m[1]]) say(`"${m[1]}" is played and does not exist`)
const mine = fs.readdirSync(ROOT + '/game/core').filter(f => f.endsWith('.gd')).map(f => [f, fs.readFileSync(ROOT + '/game/core/' + f, 'utf8').replace(/#.*$/gm, '')])
for (const [f, text] of mine) for (const m of text.matchAll(/(?<![.\w])(randf|randi|randf_range|randi_range|randomize|Time|Engine|Input|Node|Node2D|Control|get_tree|preload|load|await)\b/g)) say(`core/${f} uses ${m[1]}`)
// Any Axie at all, not only the twelve, ends up with four skills the battle knows.
const world = fs.existsSync(dir) ? axieList() : list      // a clone without the private folder checks the twelve
for (const a of world) { const c = combo(a.gene); for (const [i, k] of KINDS.entries()) { const id = cardOf({ id: a.id, cls: a.cls, back: c.back, horn: c.horn, mouth: c.mouth, tail: c.tail }, i); if (!rules.skills[id.replace(/-\d+$/, '')]) say(`axie ${a.id}: ${id} is no skill`) } }
for (const a of list) if (KINDS.some((k, i) => cards.hands[a.id][i] !== cardOf(a, i))) say(`axie ${a.id}: cards.json is out of date`)
console.log(`data: ${files.length} files, ${secret.size} private strings looked for, ${list.length} axies to pick, ${world.length} axies find their four skills, ${every.length} skills and ${Object.keys(rules.foes).length} foes have rules, looks and words in two languages, ${Object.keys(sheet).length} pictures of the interface and ${oggs.length} sounds all found and used`)
process.exit(bad ? 1 : 0)
