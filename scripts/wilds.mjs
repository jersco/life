// Draws what the wilds are painted with, into wilds/assets: `ground.png`, four textures that repeat (grass, sand, rock, water),
// whose alpha says which parts come first where an edge is ragged; `trees.png`, three firs and the shadow of one; and
// `clouds.png`, the heads of clouds (`life.clouds` says what is in its colours). Run it after a change.
//   node scripts/wilds.mjs
import { dirname, join } from 'node:path'
import { fileURLToPath } from 'node:url'
import { png } from './png.mjs'
const assets = join(dirname(fileURLToPath(import.meta.url)), '..', 'wilds', 'assets')

const dice = (x, y, seed) => { let h = Math.imul(x, 374761393) + Math.imul(y, 668265263) + Math.imul(seed, 1274126177) | 0; h = Math.imul(h ^ (h >>> 13), 1274126177); return ((h ^ (h >>> 16)) >>> 0) / 4294967295 }
const ease = (t) => t * t * (3 - 2 * t), clamp = (t) => Math.max(0, Math.min(1, t)), step = (a, b, t) => ease(clamp((t - a) / (b - a)))
const mix = (a, b, t) => a.map((v, i) => v + (b[i] - v) * t)
// Noise that repeats over 0 to 1, `across` by `down` cells of it; and several laid over each other, each half as large.
const noise = (across, down, seed) => (px, py) => {
    const x = px * across, y = py * down, i = Math.floor(x), j = Math.floor(y), u = ease(x - i), v = ease(y - j)
    const at = (a, b) => dice(((a % across) + across) % across, ((b % down) + down) % down, seed)
    return (at(i, j) * (1 - u) + at(i + 1, j) * u) * (1 - v) + (at(i, j + 1) * (1 - u) + at(i + 1, j + 1) * u) * v
}
const many = (across, down, count, seed) => { const all = Array.from({ length: count }, (_, k) => noise(across << k, down << k, seed + k)); return (x, y) => all.reduce((s, f, k) => s + f(x, y) / 2 ** (k + 1), 0) / (1 - 2 ** -count) }
// How far the nearest of points strewn over the square is, in cells, and its dice: grains, stones, the heads of clouds.
const cells = (count, seed) => (px, py) => {
    const x = px * count, y = py * count, i = Math.floor(x), j = Math.floor(y)
    let near = 9, who = 0
    for (let b = -1; b <= 1; b++) for (let a = -1; a <= 1; a++) {
        const ca = ((i + a) % count + count) % count, cb = ((j + b) % count + count) % count
        const d = Math.hypot(i + a + dice(ca, cb, seed) - x, j + b + dice(ca, cb, seed + 1) - y)
        if (d < near) { near = d; who = dice(ca, cb, seed + 2) }
    }
    return [near, who]
}

const side = 256
const broad = many(3, 3, 4, 1), fine = many(32, 32, 3, 20), blades = many(64, 20, 2, 30), dry = many(4, 4, 4, 40)
const ripples = many(3, 14, 3, 60), beds = many(2, 9, 4, 70), cracks = cells(9, 80), chips = cells(30, 90), waves = many(4, 8, 4, 100)
const textures = [
    (x, y) => {
        const b = blades(x, y)
        let c = mix([62, 88, 36], [104, 126, 56], broad(x, y) * 0.6 + fine(x, y) * 0.4)
        c = mix(c, [146, 140, 82], clamp((dry(x, y) - 0.52) * 1.6))
        c = mix(c, [150, 168, 86], step(0.52, 0.85, b) * 0.55)
        return [...c, 30 + 200 * (fine(x, y) * 0.5 + b * 0.5)]
    },
    (x, y) => {
        const r = ripples(x + 0.04 * broad(x, y), y), g = fine(x, y)
        return [...mix([176, 154, 112], [222, 204, 160], r * 0.6 + g * 0.4), 30 + 200 * g]
    },
    (x, y) => {
        const [d, who] = cracks(x + 0.03 * fine(x, y), y), [e] = chips(x, y), b = beds(x, y)
        let c = mix([96, 92, 88], [172, 166, 156], b * 0.55 + who * 0.25 + fine(x, y) * 0.2)
        c = c.map((v) => v * (0.80 + 0.28 * step(0.75, 0.25, d)) * (0.92 + 0.10 * step(0.6, 0.2, e)))
        return [...c, 30 + 200 * (b * 0.6 + (1 - Math.min(d, 1)) * 0.4)]
    },
    (x, y) => { const k = waves(x, y); return [...mix([46, 92, 118], [96, 152, 172], k), 40 + 180 * k] },
]
const ground = new Float32Array(side * side * 16)
for (let n = 0; n < 4; n++) for (let y = 0; y < side; y++) for (let x = 0; x < side; x++) {
    const at = (((n >> 1) * side + y) * side * 2 + (n & 1) * side + x) * 4
    textures[n](x / side, y / side).forEach((v, i) => { ground[at + i] = v })
}
png(join(assets, 'ground.png'), side * 2, side * 2, 4, ground)

// Firs, 72 by 116 pixels each, lit from the left; their foot is at 36, 110. The fourth is a shadow, 120 by 60, foot at 6, 52.
const W = 72 * 3 + 120, H = 116, trees = new Float32Array(W * H * 4)
const dot = (x, y, color, a) => {
    if (x < 0 || y < 0 || x >= W || y >= H || a <= 0) return
    const at = (y * W + x) * 4, was = trees[at + 3] / 255, now = a + was * (1 - a)
    for (let c = 0; c < 3; c++) trees[at + c] = (color[c] * a + trees[at + c] * was * (1 - a)) / now
    trees[at + 3] = now * 255
}
for (let n = 0; n < 3; n++) {
    const left = n * 72, tall = [100, 84, 92][n], broadest = [25, 27, 21][n], top = 110 - tall
    for (let y = 98; y <= 110; y++) for (let x = -3; x <= 3; x++) dot(left + 36 + x, y, mix([96, 70, 46], [48, 34, 26], (x + 3) / 6), 1)
    // Boughs, from the lowest up: each a skirt with a torn hem, darker under the one over it.
    const boughs = 9
    for (let k = 0; k < boughs; k++) {
        const t = k / (boughs - 1), hem = 102 - t * (tall - 20), high = 24 - 9 * t, half = broadest * (1 - t * 0.80)
        for (let y = Math.max(top, Math.floor(hem - high)); y <= hem + 6; y++) for (let x = -34; x <= 34; x++) {
            const down = (y - (hem - high)) / high, reach = half * Math.pow(Math.max(down, 0), 0.8)
            const torn = 5.5 * dice(Math.floor((x + 40) / 2), k, 200 + n) * Math.abs(x) / half + Math.abs(x) * 0.10
            if (down < 0 || Math.abs(x) > reach || y > hem + 4 - torn) continue
            const lit = 0.5 - 0.5 * x / half, tuft = dice(x + 50, y, 300 + n * 7)
            let c = mix([22, 40, 34], [72, 98, 66], clamp(0.20 + 0.50 * lit + 0.35 * (down - 0.5) + 0.30 * (tuft - 0.5)))
            dot(left + 36 + x, y, c.map((v) => v * (0.72 + 0.28 * t)), 1)
        }
    }
}
for (let y = 0; y < 60; y++) for (let x = 0; x < 120; x++) {
    // It lies away to the right and back, broad at the foot and thin at the top.
    const along = (x - 6) / 108, off = Math.abs(y - (52 - along * 40))
    dot(216 + x, y, [16, 20, 30], along < 0 ? 0 : 0.62 * step(1, 0.45, off / (1.5 + (3 + 13 * Math.sin(Math.min(along * 5, 1.57))) * (1 - along))) * step(1, 0.86, along))
}
png(join(assets, 'trees.png'), W, H, 4, trees)

// Clouds: round heads of three sizes heaped on each other. How high each place is; how bright, as the sun has it from the
// upper left; and a mist that tears their rims.
const big = 256, heads = [[5, 1, 400], [11, 0.5, 410], [23, 0.24, 420]].map(([n, much, seed]) => [cells(n, seed), much]), mist = many(6, 6, 5, 500)
const high = new Float32Array(big * big)
for (let y = 0; y < big; y++) for (let x = 0; x < big; x++) {
    let sum = 0, all = 0
    for (const [f, much] of heads) { const [d] = f(x / big, y / big); sum += much * Math.sqrt(Math.max(0, 1 - d * d)); all += much }
    high[y * big + x] = sum / all
}
const at = (x, y) => high[((y + big) % big) * big + (x + big) % big], clouds = new Float32Array(big * big * 3)
for (let y = 0; y < big; y++) for (let x = 0; x < big; x++) {
    let light = 0
    for (const k of [1, 3, 7]) light += (at(x + k, y + k) - at(x - k, y - k)) / Math.sqrt(k)
    const h = step(0.25, 0.98, at(x, y))
    clouds.set([255 * clamp(0.30 + 0.45 * h + light * 0.42), 255 * h, 255 * mist(x / big, y / big)], (y * big + x) * 3)
}
png(join(assets, 'clouds.png'), big, big, 3, clouds)
