// Draws assets/soil.png: the chance that `shader/surface.blood` reads, worked out ahead, so that a pixel reads once what it would
// have to mix out of ten. Three layers, one under the other, 512 pixels square, that repeat. Run it after a change.
//   node scripts/soil.mjs
// The first covers 768 points of the land: how its borders wander, its meadow's patches, its snow's drifts, light and dark.
// The second covers 128: the grit of bare earth as light falls on it, blades of grass, the glitter of snow; and in its
// alpha a number of chance for each pixel, for what moves or is larger than a layer (`grain` there).
// The third covers 256: the waves of water, how high they are and how they lean across and down, and where foam is torn.
import { dirname, join } from 'node:path'
import { fileURLToPath } from 'node:url'
import { png } from './png.mjs'

const side = 512
const hash = (i, j, seed) => {
    let h = (Math.imul(i, 0x27d4eb2d) ^ Math.imul(j, 0x165667b1) ^ Math.imul(seed + 1, 0x9e3779b1)) | 0
    h = Math.imul(h ^ (h >>> 15), 0x85ebca6b)
    h = Math.imul(h ^ (h >>> 13), 0xc2b2ae35)
    return ((h ^ (h >>> 16)) >>> 0) / 4294967296
}
const ease = (t) => t * t * (3 - 2 * t)
const step = (a, b, x) => { const t = Math.max(0, Math.min(1, (x - a) / (b - a))); return ease(t) }
// Soft chance on a grid that lies turned: `a` and `b` are how many of its cells one side of the picture crosses along the
// one and along the other, so that it repeats all the same.
const turned = (a, b, seed) => {
    const n = a * a + b * b
    const at = (i, j) => { const p = Math.floor((a * i + b * j) / n), q = Math.floor((a * j - b * i) / n); return hash(i - p * a + q * b, j - p * b - q * a, seed) }
    return (x, y) => {
        const u = a * x - b * y, v = b * x + a * y, i = Math.floor(u), j = Math.floor(v), s = ease(u - i), t = ease(v - j)
        return (at(i, j) * (1 - s) + at(i + 1, j) * s) * (1 - t) + (at(i, j + 1) * (1 - s) + at(i + 1, j + 1) * s) * t
    }
}
const mod = (a, n) => ((a % n) + n) % n
// Chance along a line, `cells` of them to a side, another line for each `row`.
const along = (cells, seed) => (x, row) => { const u = x * cells, i = Math.floor(u), s = ease(u - i); return hash(mod(i, cells), row, seed) * (1 - s) + hash(mod(i + 1, cells), row, seed) * s }

const edge = [[turned(31, 23, 1), 0.52], [turned(30, 103, 2), 0.26], [turned(-145, 288, 3), 0.09]]
const field = [[turned(8, 27, 4), 0.65], [turned(-57, 115, 5), 0.35]]
const drift = [[turned(18, 14, 6), 0.5], [turned(18, 63, 7), 0.3], [turned(-107, 213, 8), 0.2]]
const patch = [[turned(22, 17, 9), 1]]
const grit = [[turned(112, 85, 10), 0.5], [turned(97, 331, 11), 0.3], [turned(-229, 457, 12), 0.2]]
const waves = [[turned(17, 13, 18), 0.79], [turned(-60, 119, 19), 0.21]]
const torn = [[turned(33, 25, 20), 0.6], [turned(30, 103, 21), 0.4]]
const sum = (parts, x, y) => parts.reduce((s, [f, w]) => s + f(x, y) * w, 0)
const spark = turned(236, 176, 13), lean = along(115, 14), blades = along(294, 15), ROWS = 27

const data = new Float64Array(side * side * 3 * 4)
for (let j = 0; j < side; j++) for (let i = 0; i < side; i++) {
    const x = (i + 0.5) / side, y = (j + 0.5) / side
    data.set([sum(edge, x, y) / 0.87, sum(field, x, y), sum(drift, x, y), sum(patch, x, y)].map((v) => v * 255), (j * side + i) * 4)
    // The light comes over the grit from the upper right: what is higher than its neighbour there shines.
    const here = sum(grit, x, y), there = sum(grit, x - 0.24 / 128, y + 0.20 / 128)
    const earth = (here - 0.5) * 0.45 + Math.max(-0.45, Math.min(0.45, (here - there) * 2.6))
    // Strokes from the root up, light at the tip, in rows that wander.
    const row = y * ROWS + lean(x, 0), k = Math.floor(row), up = row - k
    const blade = (blades(x + hash(mod(k, ROWS), 0, 16) + up * 0.7 / 294, mod(k, ROWS)) - 0.5) * (1 - 0.6 * up)
    data.set([(earth / 1.35 + 0.5) * 255, (blade + 0.5) * 255, step(0.93, 0.985, spark(x, y)) * 255, hash(i, j, 17) * 255], ((j + side) * side + i) * 4)
    // How much higher a wave is 1.3 points on, as `water` has it.
    const high = sum(waves, x, y), on = 1.3 / 256
    data.set([high, (sum(waves, x + on, y) - high) * 2 + 0.5, (sum(waves, x, y + on) - high) * 2 + 0.5, sum(torn, x, y)].map((v) => v * 255), ((j + side * 2) * side + i) * 4)
}
png(join(dirname(fileURLToPath(import.meta.url)), '..', 'assets', 'soil.png'), side, side * 3, 4, data)
