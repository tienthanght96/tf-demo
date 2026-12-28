// Plays battles of the real core headless, side by side, and sums them up: node tools/balance.mjs [battles of each way] [way...]
// Ways: random (any team on any lane), counter (lanes set well), against (set badly).
import os from 'node:os'
import { spawn } from 'node:child_process'
import { ROOT, readJson } from './spine.mjs'
const [many = 160, ...asked] = process.argv.slice(2), ways = asked.length ? asked : ['random', 'counter', 'against'], N = Math.min(16, os.cpus().length - 2), each = Math.ceil(many / N)
const parts = await Promise.all([...Array(N).keys()].map(i => new Promise(ok => {
  const c = spawn('godot', ['--headless', '--path', ROOT + '/game', '-s', 'res://tests/balance.gd', '--', String(1 + i * each), String(each), ...ways]); let s = ''
  c.stdout.on('data', d => s += d); c.stderr.on('data', d => s += d)
  c.on('close', () => { const m = s.match(/^RESULT (.*)$/m); if (!m || /SCRIPT ERROR/.test(s)) { console.log(s.slice(0, 3000)); process.exit(1) } ok(JSON.parse(m[1])) })
})))
const pct = x => Math.round(x * 100) + '%', mean = a => a.reduce((s, x) => s + x, 0) / Math.max(1, a.length), cls = new Map(readJson(ROOT + '/game/data/axies.json').map(a => [a.id, a.cls]))
const at = (a, q) => [...a].sort((x, y) => x - y)[Math.floor(q * (a.length - 1))]
for (const way of ways) {
  const all = parts.flatMap(p => p[way]), won = all.filter(f => f.won)
  console.log(`${way.padEnd(14)} ${all.length} battles: won ${pct(won.length / all.length)}; seconds ${[.05, .5, .95].map(q => Math.round(at(all.map(f => f.t), q))).join(' / ')}; ultimates ${mean(all.map(f => f.ults)).toFixed(1)}; lost in wave ${[0, 1, 2, 3, 4].map(w => all.filter(f => !f.won && f.wave === w).length).join(' ')}; boss had ${pct(mean(all.filter(f => !f.won && f.wave === 4).map(f => f.boss)))} left; team at its lowest when it won ${pct(mean(won.map(f => f.low)))}; waves start ${[0, 1, 2, 3, 4].map(w => Math.round(mean(all.filter(f => f.marks[w]).map(f => f.marks[w])))).join(' ')}`)
  if (won.length) console.log(`               stars of the won: ${[1, 2, 3].map(n => `${n}★ ${pct(won.filter(f => f.stars.reduce((s, x) => s + x, 0) === n).length / won.length)}`).join('  ')}; falls ${[.1, .25, .5, .75, .9].map(q => at(won.map(f => f.falls), q)).join(' ')}; seconds ${[.1, .25, .5, .75, .9].map(q => Math.round(at(won.map(f => f.t), q))).join(' ')} (10, 25, 50, 75, 90%)`)
  if (way !== ways[0]) continue
  const rows = {}
  for (const f of all) f.team.forEach((id, i) => { const r = rows[id] ??= { n: 0, won: 0, s: [0, 0, 0, 0, 0], hero: 0 }; r.n++; r.won += f.won; f.sums[i].forEach((v, k) => r.s[k] += v); r.hero += f.hero === id })
  for (const [id, r] of Object.entries(rows).sort((a, b) => b[1].won / b[1].n - a[1].won / a[1].n)) console.log(`  ${id.padEnd(9)} ${cls.get(id).padEnd(8)} won ${pct(r.won / r.n).padStart(4)} of ${String(r.n).padStart(3)}  damage ${Math.round(r.s[0] / r.n)}  heal ${Math.round(r.s[1] / r.n)}  shield ${Math.round(r.s[2] / r.n)}  taken ${Math.round(r.s[3] / r.n)}  fell ${(r.s[4] / r.n).toFixed(1)}  last blow ${r.hero}`)
}
