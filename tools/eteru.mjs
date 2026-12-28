// Opens the pinned Eteru-ThreeJS-VFX checkout in headless Chrome with the real GPU and draws its effects.
// Eteru is Apache-2.0: https://github.com/SunneV/Eteru-ThreeJS-VFX. Its sources stay outside this repo, in ~/.cache/axie-build/repos/eteru.
import fs from 'node:fs'
import os from 'node:os'
import path from 'node:path'
import http from 'node:http'
import { spawn, execFileSync } from 'node:child_process'

export const ETERU = path.join(process.env.HOME, '.cache/axie-build/repos/eteru'), PIN = 'a97ab4e24a1271d50e88bcffe0e766b4805c3331'
const MIME = { '.html': 'text/html', '.js': 'text/javascript', '.mjs': 'text/javascript', '.json': 'application/json', '.png': 'image/png', '.webp': 'image/webp', '.woff2': 'font/woff2' }
const HTML = '<!doctype html><meta charset=utf-8><style>html,body{margin:0;background:transparent}canvas{display:block;width:960px;height:540px}</style><script type=importmap>{"imports":{"three":"/vendor/three.module.min.js"}}</script><canvas id=view></canvas><script type=module src=/battle/page.js></script>'

/** The checkout, cloned on first use and always at the pinned commit. */
export function checkout() {
  const git = (...a) => execFileSync('git', a, { cwd: fs.existsSync(ETERU) ? ETERU : undefined, encoding: 'utf8' }).trim()
  if (!fs.existsSync(ETERU)) git('clone', '-q', 'https://github.com/SunneV/Eteru-ThreeJS-VFX', ETERU)
  if (git('rev-parse', 'HEAD') !== PIN) git('checkout', '-q', PIN)
}

export async function open() {
  checkout()
  const server = http.createServer((q, r) => {
    const name = decodeURIComponent(new URL(q.url, 'http://x').pathname)
    if (name === '/') return r.writeHead(200, { 'Content-Type': 'text/html' }).end(HTML)
    const file = name === '/battle/page.js' ? import.meta.dirname + '/eteru_page.js' : path.join(ETERU, path.normalize(name))
    if (!file.startsWith(ETERU + '/') && name !== '/battle/page.js' || !fs.existsSync(file)) return r.writeHead(404).end()
    r.writeHead(200, { 'Content-Type': MIME[path.extname(file)] || 'application/octet-stream' }).end(fs.readFileSync(file))
  })
  await new Promise(ok => server.listen(0, '127.0.0.1', ok))
  const prof = fs.mkdtempSync(path.join(os.tmpdir(), 'eteru-')), at = 'http://127.0.0.1:' + server.address().port + '/'
  const chrome = spawn('flatpak', ['run', '--filesystem=' + prof, 'com.google.Chrome', '--headless=new', '--use-angle=gl', '--enable-gpu', '--ignore-gpu-blocklist', '--no-first-run', '--mute-audio',
    '--disable-extensions', '--disable-background-networking', '--user-data-dir=' + prof, '--remote-debugging-port=0', at], { stdio: 'ignore' })
  const wait = ms => new Promise(ok => setTimeout(ok, ms)), portFile = prof + '/DevToolsActivePort'
  let page
  for (let i = 0; i < 100 && !page; i++) { await wait(100); try { const port = fs.readFileSync(portFile, 'utf8').split('\n')[0]; page = (await (await fetch(`http://127.0.0.1:${port}/json`)).json()).find(p => p.type === 'page') } catch {} }
  if (!page) { chrome.kill(); throw Error('Chrome did not open') }
  const ws = new WebSocket(page.webSocketDebuggerUrl), calls = new Map()
  await new Promise(ok => { ws.onopen = ok })
  let n = 0
  ws.onmessage = e => { const m = JSON.parse(e.data); calls.get(m.id)?.(m); calls.delete(m.id) }
  const send = (method, params = {}) => new Promise(ok => { calls.set(++n, ok); ws.send(JSON.stringify({ id: n, method, params })) })
  const run = async code => {
    const { result } = await send('Runtime.evaluate', { expression: code, returnByValue: true, awaitPromise: true })
    if (result.exceptionDetails) throw Error(result.exceptionDetails.exception?.description ?? result.exceptionDetails.text)
    return result.result.value
  }
  for (let i = 0; ; i++) { if (await run('window.__fx?.ready === true').catch(() => false)) break; if (i > 200) throw Error('Eteru did not load'); await wait(100) }
  return {
    call: (name, ...args) => run(`__fx.${name}(...${JSON.stringify(args)})`),
    async close() {
      await Promise.race([send('Browser.close'), wait(1500)]); ws.close(); server.close(); server.closeAllConnections()
      await wait(300); chrome.kill(); fs.rmSync(prof, { recursive: true, force: true, maxRetries: 8, retryDelay: 200 })
    }
  }
}
