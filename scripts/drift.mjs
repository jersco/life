// Makes assets/drift.png, the chance that fire and smoke are torn by (shader/drift.blood): `node scripts/drift.mjs`.
// A block of soft noise, 64 x 64 x 32, that goes on into itself on every side. Its 32 layers lie 8 beside each other, each with a
// rim of one point of its other side. Red is a layer and green the one over it, so that one read finds a place between two.
import { dirname, join } from 'node:path'
import { fileURLToPath } from 'node:url'
import { png } from './png.mjs'
const SIDE = 64, HIGH = 32, ACROSS = 8, TILE = SIDE + 2
// Which way it rises at each knot: twelve ways, by chance that is the same every time.
const ways = [[1, 1, 0], [-1, 1, 0], [1, -1, 0], [-1, -1, 0], [1, 0, 1], [-1, 0, 1], [1, 0, -1], [-1, 0, -1], [0, 1, 1], [0, -1, 1], [0, 1, -1], [0, -1, -1]]
const chance = (x, y, z, own) => { let h = (x * 374761393 + y * 668265263 + z * 2147483647 + own * 1274126177) | 0; h = Math.imul(h ^ (h >>> 13), 1274126177); h = Math.imul(h ^ (h >>> 16), 2246822519); return (h ^ (h >>> 13)) >>> 0 }
const eased = t => t * t * t * (t * (t * 6 - 15) + 10), mix = (a, b, t) => a + (b - a) * t
const rises = (x, y, z, nx, nz, own) => {
  const [i, j, k] = [x, y, z].map(Math.floor), [f, g, h] = [x - i, y - j, z - k], [u, v, w] = [f, g, h].map(eased)
  const at = (a, b, c) => { const d = ways[chance((i + a) % nx, (j + b) % nx, (k + c) % nz, own) % 12]; return d[0] * (f - a) + d[1] * (g - b) + d[2] * (h - c) }
  return mix(mix(mix(at(0, 0, 0), at(1, 0, 0), u), mix(at(0, 1, 0), at(1, 1, 0), u), v), mix(mix(at(0, 0, 1), at(1, 0, 1), u), mix(at(0, 1, 1), at(1, 1, 1), u), v), w)
}
const all = new Float32Array(SIDE * SIDE * HIGH)
let [low, high] = [9, -9]
for (let z = 0; z < HIGH; z++) for (let y = 0; y < SIDE; y++) for (let x = 0; x < SIDE; x++) {
  let sum = 0
  for (const [n, m, much, own] of [[4, 4, 1, 1], [8, 8, 0.5, 2], [16, 8, 0.25, 3]]) sum += much * rises(x / SIDE * n, y / SIDE * n, z / HIGH * m, n, m, own)
  all[(z * SIDE + y) * SIDE + x] = sum
  low = Math.min(low, sum); high = Math.max(high, sum)
}
// Evenly spread: as much of it is under a half as over it, and all of 0 to 1 is used.
const order = Array.from(all.keys()).sort((a, b) => all[a] - all[b]), even = new Float32Array(all.length)
order.forEach((at, rank) => { even[at] = mix((all[at] - low) / (high - low), rank / all.length, 0.6) })
const wide = ACROSS * TILE, tall = HIGH / ACROSS * TILE, out = new Float32Array(wide * tall * 3)
for (let z = 0; z < HIGH; z++) for (let y = 0; y < TILE; y++) for (let x = 0; x < TILE; x++) {
  const from = l => 255 * even[(l % HIGH * SIDE + (y + SIDE - 1) % SIDE) * SIDE + (x + SIDE - 1) % SIDE]
  const to = ((Math.floor(z / ACROSS) * TILE + y) * wide + z % ACROSS * TILE + x) * 3
  out[to] = from(z); out[to + 1] = from(z + 1)
}
png(join(dirname(fileURLToPath(import.meta.url)), '../assets/drift.png'), wide, tall, 3, out)
