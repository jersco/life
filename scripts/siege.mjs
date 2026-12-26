// Draws the siege's ground, siege/assets/ground.png: grass and trodden earth side by side, 512 pixels square, each of
// which repeats. Their alpha says which parts come first where a layer's edge is ragged. Run it after a change.
//   node scripts/siege.mjs
import { writeFileSync } from 'node:fs'
import { dirname, join } from 'node:path'
import { fileURLToPath } from 'node:url'
import { crc32, deflateSync } from 'node:zlib'

const side = 512
const dice = (x, y, seed) => { let h = Math.imul(x, 374761393) + Math.imul(y, 668265263) + Math.imul(seed, 1274126177) | 0; h = Math.imul(h ^ (h >>> 13), 1274126177); return ((h ^ (h >>> 16)) >>> 0) / 4294967295 }
const ease = (t) => t * t * (3 - 2 * t)
// Noise that repeats over `side`, `across` by `down` cells of it.
const noise = (across, down, seed) => (px, py) => {
    const x = px / side * across, y = py / side * down, i = Math.floor(x), j = Math.floor(y), u = ease(x - i), v = ease(y - j)
    const at = (a, b) => dice(((a % across) + across) % across, ((b % down) + down) % down, seed)
    return (at(i, j) * (1 - u) + at(i + 1, j) * u) * (1 - v) + (at(i, j + 1) * (1 - u) + at(i + 1, j + 1) * u) * v
}
const many = (from, count, seed) => { const all = Array.from({ length: count }, (_, k) => noise(from << k, from << k, seed + k)); return (x, y) => all.reduce((s, f, k) => s + f(x, y) / 2 ** (k + 1), 0) / (1 - 2 ** -count) }
// Marks strewn over the square: how near the middle of the nearest one a pixel is, 1 there and 0 outside, and its dice.
const strewn = (count, wide, high, seed) => {
    const near = new Float32Array(side * side), whose = new Float32Array(side * side)
    for (let n = 0; n < count; n++) {
        const x = dice(n, 1, seed) * side, y = dice(n, 2, seed) * side, big = 0.5 + dice(n, 3, seed), lean = (dice(n, 4, seed) - 0.5) * 1.2, w = wide * big, h = high * big
        for (let j = -Math.ceil(h); j <= h; j++) for (let i = -Math.ceil(w + h); i <= w + h; i++) {
            const d = 1 - Math.hypot((i - lean * j) / w, j / h); if (d <= 0) continue
            const k = ((Math.floor(y + j) + side) % side) * side + ((Math.floor(x + i) + side) % side)
            if (d > near[k]) { near[k] = d; whose[k] = dice(n, 5, seed) }
        }
    }
    return (x, y) => [near[y * side + x], whose[y * side + x]]
}
const broad = many(3, 5, 1), fine = many(24, 4, 20), dry = many(4, 4, 40), clods = many(10, 5, 60), blades = strewn(26000, 1.1, 5.5, 7), stones = strewn(420, 4.2, 3.0, 9)
const mix = (a, b, t) => a.map((v, i) => v + (b[i] - v) * t)
const textures = [
    (x, y) => {
        const [b, who] = blades(x, y), up = Math.min(b * 1.6, 1)
        let c = mix([58, 82, 34], [98, 118, 52], broad(x, y) * 0.7 + fine(x, y) * 0.3)
        c = mix(c, [142, 136, 78], Math.max(0, dry(x, y) - 0.52) * 1.6)
        c = mix(c, mix([66, 96, 38], [150, 162, 84], who), up * 0.62)
        return [...c, 30 + 200 * (fine(x, y) * 0.55 + up * 0.45)]
    },
    (x, y) => {
        const [s, who] = stones(x, y), k = clods(x, y)
        let c = mix([98, 80, 58], [156, 134, 100], k * 0.75 + fine(x, y) * 0.25)
        if (s > 0) c = mix(c, mix([128, 118, 104], [176, 168, 152], who), Math.min(s * 4, 1) * 0.9).map((v) => v * (0.82 + 0.3 * s))
        return [...c, 30 + 200 * k]
    },
]
const wide = side * textures.length
const rows = Buffer.alloc((wide * 4 + 1) * side)
for (let y = 0; y < side; y++) for (let x = 0; x < wide; x++) {
    const color = textures[Math.floor(x / side)](x % side, y)
    for (let c = 0; c < 4; c++) rows[y * (wide * 4 + 1) + 1 + x * 4 + c] = Math.max(0, Math.min(255, Math.round(color[c])))
}
const chunk = (name, data) => {
    const body = Buffer.concat([Buffer.from(name), data]), all = Buffer.alloc(body.length + 8)
    all.writeUInt32BE(data.length, 0)
    body.copy(all, 4)
    all.writeUInt32BE(crc32(body), body.length + 4)
    return all
}
const head = Buffer.alloc(13)
head.writeUInt32BE(wide, 0)
head.writeUInt32BE(side, 4)
head[8] = 8
head[9] = 6
writeFileSync(join(dirname(fileURLToPath(import.meta.url)), '..', 'siege', 'assets', 'ground.png'),
    Buffer.concat([Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]), chunk('IHDR', head), chunk('IDAT', deflateSync(rows, { level: 9 })), chunk('IEND', Buffer.alloc(0))]))
