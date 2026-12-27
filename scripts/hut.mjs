// Draws the example's hut: its shape, example/assets/hut.0.v and hut.0.i (and the same as hut.1, from far), and its
// stuffs, example/assets/stuff.png: plaster, thatch and wood, 128 pixels square, with how high each place is in the
// alpha. README.md, "A shape's file", says what the numbers are. Run it after a change.
//   node scripts/hut.mjs
import { writeFileSync } from 'node:fs'
import { dirname, join } from 'node:path'
import { fileURLToPath } from 'node:url'
import { crc32, deflateSync } from 'node:zlib'
const to = join(dirname(fileURLToPath(import.meta.url)), '..', 'example', 'assets')

const corners = [], triangles = []
const sub = (a, b) => a.map((x, k) => x - b[k])
const cross = (a, b) => [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]]
const TALL = 1.5
// A flat face, its corners anticlockwise from outside; `of` its stuff, `what` what else it is, `piece` which piece it is of.
function face(points, of, what, piece, open = 1) {
    const n = cross(sub(points[1], points[0]), sub(points[2], points[0])), long = Math.hypot(...n), first = corners.length / 20
    const high = Math.max(0, Math.min(1, points.reduce((s, p) => s + p[1], 0) / points.length / TALL))
    points.forEach((p) => {
        const one = Buffer.alloc(20)
        p.forEach((x, k) => one.writeInt16LE(Math.round(x * 4096), k * 2))
        one.writeUInt16LE(Math.round(high * 255) * 128 + (piece * 47) % 128, 6)
        n.forEach((x, k) => one.writeInt8(Math.round(x / long * 127), 8 + k))
        one.writeInt8(Math.round((p[1] < 0.05 ? 0.55 : 1) * open * 127), 11)
        const along = Math.abs(n[0]) > Math.abs(n[2]) ? p[2] : p[0]
        one.writeInt16LE(Math.round(along * 2048), 12)
        one.writeInt16LE(Math.round(-p[1] * 2048), 14)
        one[16] = of; one[17] = 0; one[18] = what
        corners.push(...one)
    })
    for (let k = 2; k < points.length; k++) triangles.push(first, first + k - 1, first + k)
}
// x goes down to the right of the picture, z down to the left, y up; a tile is 1.
function box(x0, x1, y0, y1, z0, z1, of, what, piece) {
    face([[x0, y0, z1], [x1, y0, z1], [x1, y1, z1], [x0, y1, z1]], of, what, piece)
    face([[x1, y0, z1], [x1, y0, z0], [x1, y1, z0], [x1, y1, z1]], of, what, piece)
    face([[x1, y0, z0], [x0, y0, z0], [x0, y1, z0], [x1, y1, z0]], of, what, piece)
    face([[x0, y0, z0], [x0, y0, z1], [x0, y1, z1], [x0, y1, z0]], of, what, piece)
    face([[x0, y1, z1], [x1, y1, z1], [x1, y1, z0], [x0, y1, z0]], of, what, piece)
}
const [PLASTER, THATCH, WOOD] = [0, 1, 2]
box(-0.6, 0.6, 0, 0.62, -0.45, 0.45, PLASTER, 0, 1)
for (const x of [-0.6, 0.6]) for (const z of [-0.45, 0.45]) box(x - 0.05, x + 0.05, 0, 0.64, z - 0.05, z + 0.05, WOOD, 0, 2)
box(-0.13, 0.13, 0, 0.42, 0.45, 0.48, WOOD, 0, 3)
for (const x of [-0.38, 0.38]) box(x - 0.09, x + 0.09, 0.24, 0.42, 0.45, 0.47, WOOD, 1, 4)
box(0.6, 0.62, 0.24, 0.42, -0.1, 0.1, WOOD, 1, 4)
const [e, y, r, w] = [0.70, 0.58, 1.22, 0.56]
face([[-e, y, w], [e, y, w], [e, r, 0], [-e, r, 0]], THATCH, 0, 5)
face([[e, y, -w], [-e, y, -w], [-e, r, 0], [e, r, 0]], THATCH, 0, 6)
for (const s of [1, -1]) {
    const x = s * 0.6, a = [x, 0.62, s * 0.45], b = [x, 0.62, -s * 0.45], c = [x, 1.14, 0]
    face([a, b, c], PLASTER, 0, 7)
}
box(0.26, 0.42, 0.95, 1.42, -0.2, -0.04, PLASTER, 0, 8)
for (const far of [0, 1]) {
    writeFileSync(join(to, `hut.${far}.v`), Buffer.from(corners))
    writeFileSync(join(to, `hut.${far}.i`), Buffer.from(Uint16Array.from(triangles).buffer))
}

const side = 128
const noise = (cells, seed) => {
    const at = (x, y) => { const n = Math.sin(((x + cells) % cells) * 127.1 + ((y + cells) % cells) * 311.7 + seed * 74.7) * 43758.5453; return n - Math.floor(n) }
    const ease = (t) => t * t * (3 - 2 * t)
    return (px, py) => {
        const x = px / side * cells, y = py / side * cells, i = Math.floor(x), j = Math.floor(y), u = ease(x - i), v = ease(y - j)
        return (at(i, j) * (1 - u) + at(i + 1, j) * u) * (1 - v) + (at(i, j + 1) * (1 - u) + at(i + 1, j + 1) * u) * v
    }
}
const broad = noise(6, 1), fine = noise(32, 2), straw = noise(64, 3)
const stuffs = [
    (x, y) => { const k = 0.6 * broad(x, y) + 0.4 * fine(x, y); return [188 + 40 * k, 176 + 40 * k, 150 + 36 * k, 90 + 120 * k] },
    (x, y) => { const k = 0.65 * straw(x, Math.floor(y / 16) * 16) + 0.35 * (1 - (y % 16) / 16); return [120 + 80 * k, 96 + 66 * k, 52 + 38 * k, 40 + 200 * k] },
    (x, y) => { const k = 0.7 * straw(x, 3) + 0.3 * fine(x, y); return [74 + 46 * k, 52 + 34 * k, 34 + 24 * k, 60 + 150 * k] },
    () => [128, 128, 128, 128],
]
const wide = side * stuffs.length
const rows = Buffer.alloc((wide * 4 + 1) * side)
for (let y = 0; y < side; y++) for (let x = 0; x < wide; x++) {
    const color = stuffs[Math.floor(x / side)](x % side, y)
    for (let c = 0; c < 4; c++) rows[y * (wide * 4 + 1) + 1 + x * 4 + c] = Math.round(color[c])
}
const chunk = (name, data) => {
    const body = Buffer.concat([Buffer.from(name), data]), all = Buffer.alloc(body.length + 8)
    all.writeUInt32BE(data.length, 0); body.copy(all, 4); all.writeUInt32BE(crc32(body), body.length + 4)
    return all
}
const head = Buffer.alloc(13)
head.writeUInt32BE(wide, 0); head.writeUInt32BE(side, 4); head[8] = 8; head[9] = 6
writeFileSync(join(to, 'stuff.png'), Buffer.concat([Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]), chunk('IHDR', head), chunk('IDAT', deflateSync(rows, { level: 9 })), chunk('IEND', Buffer.alloc(0))]))
