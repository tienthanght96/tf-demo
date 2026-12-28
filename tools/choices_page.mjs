// The page where a person picks effects: everything moves, a click chooses, the list below is copied back to the chat.
import fs from 'node:fs'
import { ROOT, readJson, loadImage, createCanvas } from './spine.mjs'
const OUT = ROOT + '/build/effect-choices/', all = readJson(import.meta.dirname + '/choices.json')
const CLASS = { aquatic: 'Aquatic', plant: 'Plant', bird: 'Bird', beast: 'Beast', bug: 'Bug', reptile: 'Reptile' }, PART = { back: 'Back', horn: 'Horn', mouth: 'Mouth', tail: 'Tail', ult: 'Ultimate' }
const data = Object.assign({}, ...Object.keys(all).map(c => readJson(`${OUT}data-${c}.json`)))
const list = Object.entries(all).flatMap(([cls, parts]) => Object.entries(parts).flatMap(([part, ids]) => ids.map((id, i) => ({ cls, part, id, best: i === 0, name: data[`${cls}-${id}`].name }))))
// ground to judge the effects on: a piece of the island itself
const art = await loadImage(ROOT + '/game/art/arena.webp'), at = readJson(ROOT + '/game/art/arena.json'), g0 = createCanvas(302, 192), g = g0.getContext('2d')
const a = at['forest_ground_base_ground5'], b = at['forest_ground_base_ground1']
for (let y = -1; y < 5; y++) for (let x = -1; x < 3; x++) { const t = (y & 1) ? a : b; g.drawImage(art, t[0] + 1, t[1] + 1, 149, 95, x * 151 + (y & 1 ? 75.5 : 0) - 1, y * 48 - 1, 153, 98) }
g.fillStyle = 'rgba(28,34,84,.42)'; g.fillRect(0, 0, 302, 192)   // as dark as the island gets while a skill plays
fs.writeFileSync(OUT + 'san.webp', g0.toBuffer('image/webp', 90))
fs.writeFileSync(OUT + 'index.html', `<!doctype html><html lang="en"><meta charset="utf-8"><meta name="viewport" content="width=device-width"><title>Pick effects</title>
<style>
@font-face{font-family:Rounded;src:url(font.ttf)}
*{box-sizing:border-box}body{margin:0;background:#2f7d4b;color:#fff3d6;font:600 17px/1.4 Rounded,sans-serif;padding:20px 24px 150px}
h1{font-size:32px;line-height:1.1;margin:0 0 6px;font-weight:800}p{margin:0 0 14px;max-width:70ch}h2{font-size:27px;font-weight:800;margin:30px 0 4px}
.part{display:inline-block;vertical-align:top;margin:8px 34px 8px 0}.part>b{display:block;font-weight:800;margin-bottom:4px}.row{display:flex;gap:14px;flex-wrap:wrap}
button.pick{all:unset;cursor:pointer;width:214px;background:#cf9152;border:4px solid #4a2a18;border-radius:16px;overflow:hidden;box-shadow:inset 0 -8px #a96a38}
button.pick:focus-visible{outline:4px solid #fff}button.pick canvas{display:block;width:100%;aspect-ratio:1;background:url(san.webp);border-bottom:4px solid #4a2a18}
button.pick.on{border-color:#ffe27a;box-shadow:inset 0 -8px #a96a38,0 0 0 4px #ffe27a}button.pick span{display:block;padding:5px 12px 12px;line-height:1.2}button.pick small{font-size:14px;color:#4a2a18}
footer{position:fixed;inset:auto 0 0 0;background:#cf9152;border-top:4px solid #4a2a18;padding:12px 24px;display:flex;gap:16px;align-items:center}
footer output{flex:1;font-size:13px;line-height:1.3;columns:2;color:#3a2014}footer button{font:800 18px Rounded,sans-serif;color:#fff3d6;background:#4a2a18;border:0;border-radius:12px;padding:12px 20px;cursor:pointer}
</style><h1>Pick effects for the six classes</h1><p>Click a box to pick it, one per part. The gold frame marks the pick; it starts on the suggested one. When done, press “Copy list”.</p><main></main>
<footer><output></output><button id="copy">Copy list</button></footer>
<script>
const LIST=${JSON.stringify(list)},CLASS=${JSON.stringify(CLASS)},PART=${JSON.stringify(PART)},N=22,C=11,S=300,main=document.querySelector('main'),picked={},cells=[]
for(const cls in CLASS){const h=document.createElement('h2');h.textContent=CLASS[cls];main.append(h)
 for(const part in PART){const box=document.createElement('div');box.className='part';box.innerHTML='<b>'+PART[part]+'</b><div class=row></div>';main.append(box)
  for(const x of LIST.filter(x=>x.cls===cls&&x.part===part)){const b=document.createElement('button'),c=document.createElement('canvas');b.className='pick';c.width=c.height=S;b.append(c);b.insertAdjacentHTML('beforeend','<span>'+x.name+'<br><small>'+x.id+(x.best?' · suggested':'')+'</small></span>')
   const img=new Image();img.src=cls+'-'+x.id+'.webp';cells.push({c,g:c.getContext('2d'),img,b,key:cls+'-'+part,x,last:-1});if(x.best)picked[cls+'-'+part]=x;b.onclick=()=>{picked[cls+'-'+part]=x;show()};box.lastChild.append(b)}}}
const text=()=>Object.keys(CLASS).map(c=>CLASS[c]+': '+Object.keys(PART).map(p=>PART[p]+' '+picked[c+'-'+p].id).join(', ')).join('\\n')
function show(){for(const o of cells){const on=picked[o.key]===o.x;o.b.classList.toggle('on',on);o.b.setAttribute('aria-pressed',on)}document.querySelector('output').innerText=text()}
document.querySelector('#copy').onclick=async e=>{try{await navigator.clipboard.writeText(text())}catch{const t=document.createElement('textarea');t.value=text();document.body.append(t);t.select();document.execCommand('copy');t.remove()}e.target.textContent='Copied';setTimeout(()=>e.target.textContent='Copy list',1500)}
const seen=new IntersectionObserver(l=>{for(const e of l)e.target.live=e.isIntersecting});cells.forEach(o=>seen.observe(o.c))
requestAnimationFrame(function draw(t){const f=Math.floor(t/1000*14)%(N+5);for(const o of cells)if(o.c.live&&o.last!==f&&o.img.complete){o.last=f;o.g.clearRect(0,0,S,S);if(f<N)o.g.drawImage(o.img,f%C*S,Math.floor(f/C)*S,S,S,0,0,S,S)}requestAnimationFrame(draw)})
show()
</script></html>`)
fs.copyFileSync(ROOT + '/game/art/MPlusRounded-ExtraBold.ttf', OUT + 'font.ttf')
// the same choices as still pictures, one sheet per class
for (const cls of Object.keys(all)) {
  const mine = list.filter(x => x.cls === cls), W = 190, K = 6, cv = createCanvas(W * K * 2 + 20, Math.ceil(mine.length / 2) * (W + 34)), c = cv.getContext('2d')
  c.fillStyle = '#2f7d4b'; c.fillRect(0, 0, cv.width, cv.height)
  for (const [i, x] of mine.entries()) {
    const X = i % 2 * (W * K + 20), Y = Math.floor(i / 2) * (W + 34), img = await loadImage(`${OUT}${cls}-${x.id}.webp`)
    c.fillStyle = '#fff3d6'; c.font = 'bold 19px sans-serif'; c.fillText(`${PART[x.part]}  ${x.id}  ${x.name}${x.best ? '  (suggested)' : ''}`, X + 6, Y + 24)
    for (let k = 0; k < K; k++) { const f = 2 + Math.round(k * 17 / (K - 1)); c.drawImage(g0, 0, 0, 190, 190, X + k * W, Y + 32, W, W); c.drawImage(img, f % 11 * 300, Math.floor(f / 11) * 300, 300, 300, X + k * W, Y + 32, W, W) }
  }
  fs.writeFileSync(`${OUT}bang-${cls}.png`, cv.toBuffer('image/png'))
}
console.log(`page: ${list.length} effects, build/effect-choices/index.html`)
