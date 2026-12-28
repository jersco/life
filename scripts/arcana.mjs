// Works out the books of light and ice that a land's spells are drawn from: `node scripts/arcana.mjs [--look FILE.png]`.
// Both are Bloodshot's (scripts/arcana.film, a film whose every frame is one leaf). They keep no colours: a point says how
// bright it is, as its root, so that the faint is not lost, and three pictures lie over each other in red, green and blue.
//   assets/arcana.webp, 2048 by 2304: 32 leaves of 256, 8 beside each other: a spirit (red), light that winds up (green),
//   light drawn into a ball (blue); under them 8 squares of 512: the three rings of six circles, then frost and a burn, how
//   bright (red) and when it comes (green); under them 8 strips of 512 by 128 with three strokes of lightning in each.
//   assets/ice.webp, 2048 by 1024: four nests of spikes in eight leaves each: how bright (red), how much is hidden (green).
// The environment says where things are, as for burn.mjs: BLOODSHOT, PLAYWRIGHT, CHROME; ffmpeg reads.
import { createRequire } from 'node:module'
import { execFileSync, spawn } from 'node:child_process'
import { writeFileSync, copyFileSync, mkdtempSync, rmSync } from 'node:fs'
import { tmpdir } from 'node:os'
import { dirname, join } from 'node:path'
import { fileURLToPath } from 'node:url'
const here = dirname(fileURLToPath(import.meta.url)), shot = process.env.BLOODSHOT
const { chromium } = createRequire(process.env.PLAYWRIGHT ?? import.meta.url)('playwright-core')
const args = process.argv.slice(2), look = args.includes('--look') ? args[args.indexOf('--look') + 1] : null
const began = Date.now()

copyFileSync(join(here, 'arcana.film'), join(shot, 'src/examples/flagship/arcana.blood'))
execFileSync('./scripts/bloodshot', ['build', 'arcana'], { cwd: shot, stdio: ['ignore', 'ignore', 'inherit'] })
const dir = mkdtempSync(join(tmpdir(), 'arcana-'))
const LINEAR = Float32Array.from({ length: 256 }, (_, i) => { const x = i / 255; return x <= 0.04045 ? x / 12.92 : ((x + 0.055) / 1.055) ** 2.4 })
// The leaves of one picture, each point's light, from twice as large ones.
const taken = (what, n, w, h, pass = 'seen') => new Promise((done, not) => {
  const to = join(dir, what + pass)
  spawn('./target/arcana', ['--size', `${w * 2}x${h * 2}`, '--scale', '1', '--stills', to, '--at', Array.from({ length: n }, (_, k) => `f${k}`).join(',')],
    { cwd: shot, stdio: ['ignore', 'ignore', 'inherit'], env: { ...process.env, ARCANA: what, PASS: pass } }).on('exit', code => {
    if (code) return not(new Error(`${what}: ${code}`))
    done(Array.from({ length: n }, (_, k) => {
      const b = execFileSync('ffmpeg', ['-v', 'error', '-i', join(to, `f${k}.png`), '-f', 'rawvideo', '-pix_fmt', 'gray', '-'], { maxBuffer: 1 << 28 }), out = new Float32Array(w * h)
      for (let y = 0; y < h; y++) for (let x = 0; x < w; x++) { const i = y * 2 * w * 2 + x * 2; out[y * w + x] = (LINEAR[b[i]] + LINEAR[b[i + 1]] + LINEAR[b[i + w * 2]] + LINEAR[b[i + w * 2 + 1]]) / 4 }
      return out
    }))
  })
})
// Light shines about itself: a leaf blurred over `far` points.
const about = (leaf, w, h, far) => {
  const r = Math.ceil(far * 2.5), k = Array.from({ length: 2 * r + 1 }, (_, i) => Math.exp(-((i - r) ** 2) / (2 * far * far))), all = k.reduce((a, b) => a + b), pass = (from, dx, dy) => {
    const out = new Float32Array(w * h)
    for (let y = 0; y < h; y++) for (let x = 0; x < w; x++) { let s = 0; for (let i = -r; i <= r; i++) { const u = x + i * dx, v = y + i * dy; if (u >= 0 && v >= 0 && u < w && v < h) s += from[v * w + u] * k[i + r] } out[y * w + x] = s / all }
    return out
  }
  return pass(pass(leaf, 1, 0), 0, 1)
}
const shines = (leaf, w, h, most, near = 1.6, wide = 7, glow = 1) => { const a = about(leaf, w, h, near), b = about(leaf, w, h, wide); return leaf.map((x, i) => (x + (a[i] * 0.9 + b[i] * 0.8) * glow) * most * Math.min(1, Math.min(i % w, w - 1 - i % w, (i / w) | 0, h - 1 - ((i / w) | 0)) / 6)) }
// Sixty four steps are enough, and half as much to keep.
const byte = x => Math.round(Math.round(63 * Math.sqrt(Math.min(Math.max(x, 0), 1))) * 255 / 63)

const [wraith, threads, orb, sigil, fern, bolt, ice, there] = await Promise.all([taken('wraith', 32, 256, 256), taken('threads', 32, 256, 256), taken('orb', 32, 256, 256), taken('sigil', 18, 512, 512), taken('fern', 4, 512, 512), taken('bolt', 24, 512, 128), taken('ice', 32, 256, 256), taken('ice', 32, 256, 256, 'there')])
rmSync(dir, { recursive: true })
const W = 2048, H = 2304, sheet = Buffer.alloc(W * H * 3), cold = Buffer.alloc(W * 1024 * 3)
const lay = (to, leaf, w, h, x0, y0, c) => { for (let y = 0; y < h; y++) for (let x = 0; x < w; x++) to[((y0 + y) * W + x0 + x) * 3 + c] = byte(leaf[y * w + x]) }
for (let k = 0; k < 32; k++) [[wraith, 0.62, 0.35], [threads, 1.0, 0.7], [orb, 0.75, 0.5]].forEach(([l, most, glow], c) => lay(sheet, shines(l[k], 256, 256, most, 1.6, 7, glow), 256, 256, (k % 8) * 256, (k >> 3) * 256, c))
for (let k = 0; k < 18; k++) lay(sheet, shines(sigil[k], 512, 512, 1.1, 1.5, 5), 512, 512, ((k / 3) | 0) % 4 * 512, 1024 + ((k / 12) | 0) * 512, k % 3)
for (let k = 0; k < 4; k++) lay(sheet, k % 2 ? fern[k].map(x => x * x) : shines(fern[k], 512, 512, 0.8, 1.3, 4), 512, 512, 1024 + (k >> 1) * 512, 1536, k % 2)
for (let k = 0; k < 24; k++) lay(sheet, shines(bolt[k], 512, 128, 0.9, 1.8, 7), 512, 128, ((k / 3) | 0) % 4 * 512, 2048 + ((k / 12) | 0) * 128, k % 3)
for (let k = 0; k < 32; k++) { lay(cold, ice[k].map((x, i) => x * 1.7 * there[k][i]), 256, 256, (k % 8) * 256, (k >> 3) * 256, 0); lay(cold, there[k].map(x => x * x), 256, 256, (k % 8) * 256, (k >> 3) * 256, 1) }

if (look) {
  const TINTS = [[.35, 1, .5], [1, .8, .35], [.5, .6, 1]], seen = Buffer.alloc(sheet.length)
  for (let i = 0; i < sheet.length; i += 3) for (let c = 0; c < 3; c++) { let s = 0.04; for (let e = 0; e < 3; e++) { const m = (sheet[i + e] / 255) ** 2; s += TINTS[e][c] * m + Math.max(m - 0.5, 0) * 0.8 } seen[i + c] = 255 * Math.min(s, 1) ** (1 / 2.2) }
  const png = (raw, h, to) => { const f = join(tmpdir(), `arcana.${process.pid}.rgb`); writeFileSync(f, raw); execFileSync('ffmpeg', ['-v', 'error', '-y', '-f', 'rawvideo', '-pix_fmt', 'rgb24', '-s', `${W}x${h}`, '-i', f, '-frames:v', '1', to]); rmSync(f) }
  png(seen, H, look); png(cold, 1024, look.replace('.png', '.ice.png'))
}
const browser = await chromium.launch({ executablePath: process.env.CHROME }), page = await browser.newPage()
for (const [name, raw, h] of [['arcana', sheet, H], ['ice', cold, 1024]]) {
  const made = await page.evaluate(([text, W, H]) => {
    const c = Object.assign(document.createElement('canvas'), { width: W, height: H }), x = c.getContext('2d'), d = x.createImageData(W, H), b = atob(text)
    for (let i = 0, k = 0; i < b.length; i += 3, k += 4) { d.data[k] = b.charCodeAt(i); d.data[k + 1] = b.charCodeAt(i + 1); d.data[k + 2] = b.charCodeAt(i + 2); d.data[k + 3] = 255 }
    x.putImageData(d, 0, 0)
    // All of it is kept: three pictures lie in the three colours, and must not run into each other.
    return c.toDataURL('image/webp', 1.0)
  }, [raw.toString('base64'), W, h])
  const out = Buffer.from(made.split(',')[1], 'base64')
  writeFileSync(join(here, '..', 'assets', `${name}.webp`), out)
  console.log(name, `${W}x${h}`, (out.length / 1024).toFixed(0) + ' KB', ((Date.now() - began) / 1000).toFixed(1) + ' s')
}
await browser.close()
