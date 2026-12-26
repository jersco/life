// Draws the example's ground, example/assets/ground.png: two textures side by side that each repeat, grass and water,
// 128 pixels square. Their alpha says which parts come first where a layer's edge is ragged. Run it after a change.
//   node scripts/ground.mjs
import { writeFileSync } from 'node:fs'
import { dirname, join } from 'node:path'
import { fileURLToPath } from 'node:url'
import { crc32, deflateSync } from 'node:zlib'

const side = 128
// Noise that repeats over `side`: values on a grid of `cells`, smoothed between.
const noise = (cells, seed) => {
    const at = (x, y) => { const n = Math.sin(((x + cells) % cells) * 127.1 + ((y + cells) % cells) * 311.7 + seed * 74.7) * 43758.5453; return n - Math.floor(n) }
    const ease = (t) => t * t * (3 - 2 * t)
    return (px, py) => {
        const x = px / side * cells, y = py / side * cells, i = Math.floor(x), j = Math.floor(y), u = ease(x - i), v = ease(y - j)
        return (at(i, j) * (1 - u) + at(i + 1, j) * u) * (1 - v) + (at(i, j + 1) * (1 - u) + at(i + 1, j + 1) * u) * v
    }
}
const coarse = noise(8, 1), fine = noise(32, 2), edge = noise(16, 3), wave = noise(6, 4)
const textures = [
    (x, y) => { const k = 0.6 * coarse(x, y) + 0.4 * fine(x, y); return [70 + 50 * k, 125 + 60 * k, 55 + 25 * k, 40 + 200 * edge(x, y)] },
    (x, y) => { const k = 0.7 * wave(x, y * 2 % side) + 0.3 * fine(x, y); return [45 + 40 * k, 105 + 60 * k, 165 + 60 * k, 40 + 200 * edge(x, y)] },
]
const wide = side * textures.length
const rows = Buffer.alloc((wide * 4 + 1) * side)
for (let y = 0; y < side; y++) for (let x = 0; x < wide; x++) {
    const color = textures[Math.floor(x / side)](x % side, y)
    for (let c = 0; c < 4; c++) rows[y * (wide * 4 + 1) + 1 + x * 4 + c] = Math.round(color[c])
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
writeFileSync(join(dirname(fileURLToPath(import.meta.url)), '..', 'example', 'assets', 'ground.png'),
    Buffer.concat([Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]), chunk('IHDR', head), chunk('IDAT', deflateSync(rows, { level: 9 })), chunk('IEND', Buffer.alloc(0))]))
