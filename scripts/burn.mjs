// Works out the books of fire that the fires and flares of a land leaf through: `node scripts/burn.mjs [burst|flame] [--look FILE.png]`.
// The fire is Bloodshot's (scripts/pyre.film, a film whose every frame is one leaf): real gas that burns in a box, seen from
// the angle a land is seen from. A leaf keeps no colours but how hot it is (red, over five powers of ten), how lit by the
// sky (green) and how thick (blue), so that the light of the hour can be laid on. BLOODSHOT says where a checkout of
// Bloodshot lies that is set up; PLAYWRIGHT and CHROME where playwright-core and its headless Chrome are; ffmpeg reads.
import { createRequire } from 'node:module'
import { execFileSync, spawn } from 'node:child_process'
import { writeFileSync, copyFileSync, mkdtempSync, rmSync } from 'node:fs'
import { tmpdir } from 'node:os'
import { dirname, join } from 'node:path'
import { fileURLToPath } from 'node:url'
const here = dirname(fileURLToPath(import.meta.url)), shot = process.env.BLOODSHOT
const { chromium } = createRequire(process.env.PLAYWRIGHT ?? import.meta.url)('playwright-core')

// `loop`: that many leaves more are burnt, and the first ones turn out of them, so that the last runs over into the first.
const BOOKS = {
  burst: { frame: [256, 256], across: 8, kept: 64, loop: 0, smokes: true, rim: 0.07 },
  flame: { frame: [128, 256], across: 16, kept: 64, loop: 16, smokes: false, rim: 0.30 },
}
const args = process.argv.slice(2), look = args.includes('--look') ? args[args.indexOf('--look') + 1] : null
const names = args.filter(a => BOOKS[a])

copyFileSync(join(here, 'pyre.film'), join(shot, 'src/examples/flagship/pyre.blood'))
execFileSync('./scripts/bloodshot', ['build', 'pyre'], { cwd: shot, stdio: ['ignore', 'ignore', 'inherit'] })

const burnt = (name, pass, dir, w, n) => new Promise((done, not) => {
  const at = Array.from({ length: n }, (_, k) => `f${k}`).join(',')
  spawn('./target/pyre', ['--size', w.frame.join('x'), '--scale', '1', '--stills', dir, '--at', at], {
    cwd: shot, stdio: ['ignore', 'ignore', 'inherit'],
    env: { ...process.env, FIRE: name, PASS: pass, BLOODSHOT_AOV_DIR: dir, BLOODSHOT_AOV: 'volume,transmittance' },
  }).on('exit', code => code ? not(new Error(`${name} ${pass}: ${code}`)) : done())
})
const half = h => { const e = (h >> 10) & 31, m = h & 1023; return (h >> 15 ? -1 : 1) * (e ? 2 ** (e - 15) * (1 + m / 1024) : 2 ** -14 * (m / 1024)) }
const HALF = Float32Array.from({ length: 65536 }, (_, i) => half(i))
// The brightness of every point of a pass.
const bright = (file, n) => {
  const b = execFileSync('ffmpeg', ['-v', 'error', '-i', file, '-f', 'rawvideo', '-pix_fmt', 'gbrapf16le', '-'], { maxBuffer: 1 << 28 })
  const v = new Uint16Array(b.buffer.slice(b.byteOffset, b.byteOffset + b.length))
  return Float32Array.from({ length: n }, (_, i) => 0.72 * HALF[v[i]] + 0.07 * HALF[v[n + i]] + 0.21 * HALF[v[2 * n + i]])
}
const one = x => Math.min(Math.max(x, 0), 1), step = (a, b, x) => { const t = one((x - a) / (b - a)); return t * t * (3 - 2 * t) }

for (const name of names.length ? names : Object.keys(BOOKS)) {
  const w = BOOKS[name], [W, H] = w.frame, n = W * H, all = w.kept + w.loop, began = Date.now()
  const dir = { heat: mkdtempSync(join(tmpdir(), 'heat-')), sky: mkdtempSync(join(tmpdir(), 'sky-')) }
  await Promise.all(['heat', 'sky'].map(p => burnt(name, p, dir[p], w, all)))
  const leaves = Array.from({ length: all }, (_, k) => {
    const thin = bright(join(dir.heat, `f${k}_transmittance.exr`), n), hot = bright(join(dir.heat, `f${k}_volume.exr`), n)
    const dull = bright(join(dir.sky, `f${k}_transmittance.exr`), n), lit = bright(join(dir.sky, `f${k}_volume.exr`), n)
    const leaf = new Float32Array(n * 3)
    for (let i = 0; i < n; i++) {
      const thick = 1 - thin[i], x = i % W, y = (i / W) | 0
      // Nothing may reach the edge of its leaf; and what is all but nothing has no heat or light of its own.
      const edge = step(0, W * w.rim, Math.min(x, W - 1 - x)) * step(0, H * w.rim * 0.7, Math.min(y, (H - 1 - y) * 6)), some = step(0.004, 0.03, thick)
      leaf[i * 3] = some * one((Math.log2(Math.max(hot[i] / Math.max(thick, 0.004), 1e-9)) + 12.5) / 11)
      // Without its glow the gas goes a little other ways: where there is none of it, it is taken to be half in the light.
      const there = one((1 - dull[i]) / Math.max(thick, 0.004) * 1.4 - 0.4)
      leaf[i * 3 + 1] = some * (0.5 + (one(lit[i] / Math.max(1 - dull[i], 0.004) / 0.056) ** 0.8 - 0.5) * there)
      // What glows covers what is behind it, however thin it is; a fire that is to burn on has no smoke in its book.
      leaf[i * 3 + 2] = Math.max(thick * (w.smokes ? 1 : step(0.12, 0.45, leaf[i * 3])), 1 - Math.exp(-hot[i] * 30)) * edge
    }
    return leaf
  })
  for (const d of Object.values(dir)) rmSync(d, { recursive: true })
  // The first leaves are those that would have come after the last, more and more turning into themselves.
  for (let k = 0; k < w.loop; k++) { const a = leaves[k], b = leaves[w.kept + k], t = (k + 0.5) / w.loop; for (let i = 0; i < a.length; i++) a[i] = b[i] * (1 - t) + a[i] * t }

  const SW = W * w.across, SH = H * Math.ceil(w.kept / w.across), sheet = Buffer.alloc(SW * SH * 3)
  for (let k = 0; k < w.kept; k++) for (let y = 0; y < H; y++) for (let x = 0; x < W; x++) for (let c = 0; c < 3; c++)
    sheet[((Math.floor(k / w.across) * H + y) * SW + (k % w.across) * W + x) * 3 + c] = Math.round(255 * leaves[k][(y * W + x) * 3 + c])
  if (look) {
    // As it would be seen over the ground by day.
    const seen = Buffer.alloc(sheet.length), RAMP = [[.03, .01, .005], [.15, .04, .01], [.32, .10, .02], [.55, .24, .06], [.78, .45, .16], [.95, .72, .38], [1, .94, .78]]
    for (let i = 0; i < sheet.length; i += 3) {
      const h = sheet[i] / 255 * 5.999, l = sheet[i + 1] / 255, a = sheet[i + 2] / 255, k = Math.floor(h)
      for (let c = 0; c < 3; c++) { const glow = RAMP[k][c] + (RAMP[k + 1][c] - RAMP[k][c]) * (h - k); seen[i + c] = 255 * one([.33, .30, .22][c] * (1 - a) + a * (glow + [.20, .18, .165][c] * l * (1 - one(h / 3)))) }
    }
    const raw = join(tmpdir(), `${name}.${process.pid}.rgb`)
    writeFileSync(raw, seen)
    execFileSync('ffmpeg', ['-v', 'error', '-y', '-f', 'rawvideo', '-pix_fmt', 'rgb24', '-s', `${SW}x${SH}`, '-i', raw, '-frames:v', '1', look])
    rmSync(raw)
  }
  const browser = await chromium.launch({ executablePath: process.env.CHROME }), page = await browser.newPage()
  const made = await page.evaluate(([text, W, H]) => {
    const c = Object.assign(document.createElement('canvas'), { width: W, height: H }), x = c.getContext('2d'), d = x.createImageData(W, H), b = atob(text)
    for (let i = 0, k = 0; i < b.length; i += 3, k += 4) { d.data[k] = b.charCodeAt(i); d.data[k + 1] = b.charCodeAt(i + 1); d.data[k + 2] = b.charCodeAt(i + 2); d.data[k + 3] = 255 }
    x.putImageData(d, 0, 0)
    return c.toDataURL('image/webp', 0.93)
  }, [sheet.toString('base64'), SW, SH])
  await browser.close()
  writeFileSync(join(here, '..', 'assets', `${name}.webp`), Buffer.from(made.split(',')[1], 'base64'))
  console.log(name, `${SW}x${SH}`, w.kept, 'leaves', ((Date.now() - began) / 1000).toFixed(1) + ' s')
}
