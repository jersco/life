// Draws the example's hero and its sheep: example/assets/hero.v, hero.i, sheep.v, sheep.i and sheep.s.i. Both are rings, one over (or
// behind) another, with a skin between them. shader/hero.blood and shader/sheep.blood say what a corner has. Run it after a change.
//   node scripts/folk.mjs
import { writeFileSync } from 'node:fs'
import { dirname, join } from 'node:path'
import { fileURLToPath } from 'node:url'
const to = join(dirname(fileURLToPath(import.meta.url)), '..', 'example', 'assets')

// `rings`: { at: [x, y, z], r: [across, along], c: [r, g, b], own: what a corner of it has besides }. `up` when they lie
// flat, one over another; else they stand, one before another. `put(point, normal, ring)` gives a corner's bytes.
function body(put) {
    const corners = [], triangles = []
    let count = 0, last = Infinity
    return {
        skin(rings, up, sides = 10) {
            const first = count
            rings.forEach((ring, k) => {
                const [a, b] = [rings[Math.max(k - 1, 0)], rings[Math.min(k + 1, rings.length - 1)]]
                const axis = up ? 1 : 2, along = b.at[axis] - a.at[axis] || 1e-3
                for (let i = 0; i < sides; i++) {
                    const t = i / sides * 2 * Math.PI, [c, s] = [Math.cos(t), Math.sin(t)]
                    const p = up ? [ring.at[0] + c * ring.r[0], ring.at[1], ring.at[2] + s * ring.r[1]] : [ring.at[0] + c * ring.r[0], ring.at[1] + s * ring.r[1], ring.at[2]]
                    const slope = -((b.r[0] + b.r[1]) - (a.r[0] + a.r[1])) / 2 / Math.abs(along) * Math.sign(along)
                    const n = up ? [c / Math.max(ring.r[0], 1e-3), 0, s / Math.max(ring.r[1], 1e-3)] : [c / Math.max(ring.r[0], 1e-3), s / Math.max(ring.r[1], 1e-3), 0]
                    const l = Math.hypot(...n); n.forEach((_, j) => (n[j] /= l)); n[axis] = slope
                    // At its ends a skin is closed and looks outward.
                    if (k === 0) n[axis] = -Math.sign(along) * 3; if (k === rings.length - 1) n[axis] = Math.sign(along) * 3
                    const m = Math.hypot(...n)
                    corners.push(put(p, n.map((x) => x / m), ring)); count++
                }
            })
            const ring = (k, i) => first + k * sides + (i % sides)
            const turned = up === (rings.at(-1).at[up ? 1 : 2] > rings[0].at[up ? 1 : 2])
            const add = (a, b, c) => triangles.push(...(turned ? [a, b, c] : [a, c, b]))
            for (let k = 0; k + 1 < rings.length; k++) for (let i = 0; i < sides; i++) { add(ring(k, i), ring(k + 1, i), ring(k, i + 1)); add(ring(k, i + 1), ring(k + 1, i), ring(k + 1, i + 1)) }
            for (let i = 2; i < sides; i++) { add(ring(0, 0), ring(0, i - 1), ring(0, i)); add(ring(rings.length - 1, 0), ring(rings.length - 1, i), ring(rings.length - 1, i - 1)) }
        },
        // What follows is its shadow, whose triangles have a file of their own.
        shadow() { last = triangles.length },
        save(name) {
            const file = (end, list) => writeFileSync(join(to, `${name}.${end}`), Buffer.from(Uint16Array.from(list).buffer))
            writeFileSync(join(to, `${name}.v`), Buffer.concat(corners)); file('i', triangles.slice(0, last)); if (last < Infinity) file('s.i', triangles.slice(last))
            console.log(name, count, 'corners,', triangles.length / 3, 'triangles')
        },
    }
}
const floats = (out, at, list) => list.forEach((x, k) => out.writeFloatLE(x, at + k * 4))
const ways = (out, at, n, open) => { n.forEach((x, k) => out.writeInt8(Math.round(x * 127), at + k)); out.writeInt8(Math.round(open * 127), at + 3) }

// The hero: 24 bytes a corner. `on`: the bone it hangs on, another, and how much of it is the other's, 0 to 1.
const hero = body((p, n, ring) => {
    const out = Buffer.alloc(24), [a, b = a, w = 0] = ring.on
    floats(out, 0, p); ways(out, 12, n, Math.min(1, 0.55 + p[1] * 0.4)); ring.c.forEach((x, k) => (out[16 + k] = x)); out[19] = 255
    out[20] = a; out[21] = b; out[22] = Math.round(w * 255)
    return out
})
const [SKIN, TUNIC, BELT, HOSE, BOOT, HAIR, HOOD] = [[224, 172, 132], [168, 44, 38], [70, 46, 28], [92, 84, 74], [58, 38, 26], [84, 52, 28], [196, 152, 62]]
const [HIP, CHEST, HEAD, ARM, LEG] = [0, 1, 2, 3, 9]
hero.skin([
    { at: [0, 0.72, 0], r: [0.20, 0.155], c: TUNIC, on: [HIP] }, { at: [0, 0.90, 0], r: [0.165, 0.125], c: TUNIC, on: [HIP] },
    { at: [0, 1.00, 0], r: [0.145, 0.108], c: BELT, on: [HIP, CHEST, 0.3] }, { at: [0, 1.05, 0], r: [0.145, 0.108], c: BELT, on: [HIP, CHEST, 0.6] },
    { at: [0, 1.06, 0], r: [0.142, 0.105], c: TUNIC, on: [CHEST] }, { at: [0, 1.28, 0], r: [0.185, 0.125], c: TUNIC, on: [CHEST] },
    { at: [0, 1.42, 0], r: [0.170, 0.100], c: HOOD, on: [CHEST] }, { at: [0, 1.49, 0], r: [0.075, 0.070], c: HOOD, on: [CHEST, HEAD, 0.3] },
    { at: [0, 1.53, 0], r: [0.055, 0.055], c: SKIN, on: [HEAD] },
], true, 14)
hero.skin([
    { at: [0, 1.52, 0.02], r: [0.050, 0.055], c: SKIN, on: [HEAD] }, { at: [0, 1.57, 0.02], r: [0.078, 0.088], c: SKIN, on: [HEAD] },
    { at: [0, 1.66, 0.01], r: [0.092, 0.104], c: SKIN, on: [HEAD] }, { at: [0, 1.70, 0.00], r: [0.098, 0.110], c: HAIR, on: [HEAD] },
    { at: [0, 1.77, -0.01], r: [0.082, 0.094], c: HAIR, on: [HEAD] }, { at: [0, 1.81, -0.02], r: [0.030, 0.036], c: HAIR, on: [HEAD] },
], true, 12)
for (const [side, more] of [[1, 0], [-1, 3]]) {
    const [arm, leg] = [ARM + more, LEG + more]
    hero.skin([
        { at: [side * 0.170, 1.44, 0], r: [0.045, 0.050], c: TUNIC, on: [CHEST, arm, 0.5] }, { at: [side * 0.190, 1.38, 0], r: [0.058, 0.060], c: TUNIC, on: [arm] },
        { at: [side * 0.228, 1.16, 0], r: [0.046, 0.048], c: TUNIC, on: [arm, arm + 1, 0.3] }, { at: [side * 0.236, 1.10, 0], r: [0.043, 0.045], c: TUNIC, on: [arm, arm + 1, 0.7] },
        { at: [side * 0.262, 0.91, 0.02], r: [0.038, 0.040], c: TUNIC, on: [arm + 1] }, { at: [side * 0.262, 0.90, 0.02], r: [0.027, 0.030], c: SKIN, on: [arm + 1, arm + 2, 0.5] },
        { at: [side * 0.268, 0.82, 0.03], r: [0.026, 0.044], c: SKIN, on: [arm + 2] }, { at: [side * 0.268, 0.75, 0.035], r: [0.014, 0.024], c: SKIN, on: [arm + 2] },
    ], true, 8)
    hero.skin([
        { at: [side * 0.080, 0.93, 0], r: [0.080, 0.095], c: HOSE, on: [HIP, leg, 0.5] }, { at: [side * 0.082, 0.80, 0], r: [0.080, 0.090], c: HOSE, on: [leg] },
        { at: [side * 0.088, 0.56, 0.01], r: [0.056, 0.062], c: HOSE, on: [leg, leg + 1, 0.3] }, { at: [side * 0.088, 0.48, 0.01], r: [0.054, 0.058], c: HOSE, on: [leg, leg + 1, 0.7] },
        { at: [side * 0.090, 0.37, 0], r: [0.056, 0.062], c: HOSE, on: [leg + 1] }, { at: [side * 0.090, 0.36, 0], r: [0.064, 0.070], c: BOOT, on: [leg + 1] },
        { at: [side * 0.092, 0.14, -0.01], r: [0.046, 0.052], c: BOOT, on: [leg + 1, leg + 2, 0.5] }, { at: [side * 0.092, 0.07, 0.03], r: [0.050, 0.105], c: BOOT, on: [leg + 2] },
        { at: [side * 0.092, 0.00, 0.05], r: [0.052, 0.140], c: BOOT, on: [leg + 2] },
    ], true, 8)
}
hero.save('hero')

// A sheep: 32 bytes a corner. `part` 0 its body, 1 its head, 2 a leg, 3 its shadow; `about` what that turns about (up,
// forward); `when` a leg's turn, 0 to 1.
const sheep = body((p, n, ring) => {
    const out = Buffer.alloc(32)
    floats(out, 0, p); ways(out, 12, n, Math.min(1, 0.35 + p[1])); ring.c.forEach((x, k) => (out[16 + k] = x)); out[19] = 255
    out[20] = ring.part ?? 0; out[21] = Math.round((ring.when ?? 0) * 255); out[22] = Math.round((ring.takes ?? 1) * 255); floats(out, 24, ring.about ?? [0, 0])
    return out
})
const [WOOL, FACE] = [[226, 220, 204], [52, 44, 40]]
sheep.skin([[-0.52, 0.04, 0.70], [-0.48, 0.15, 0.69], [-0.36, 0.24, 0.67], [-0.12, 0.27, 0.65], [0.14, 0.27, 0.66], [0.34, 0.23, 0.70], [0.46, 0.14, 0.74], [0.50, 0.04, 0.75]].map(([z, r, y]) => ({ at: [0, y, z], r: [r, r * 1.02], c: WOOL })), false, 12)
const head = { part: 1, about: [0.76, 0.40] }
sheep.skin([[0.34, 0.09, 0.80, WOOL, 0.3], [0.44, 0.115, 0.87, WOOL, 1], [0.54, 0.10, 0.91, WOOL, 1], [0.55, 0.075, 0.90, FACE, 1], [0.66, 0.060, 0.84, FACE, 1], [0.74, 0.030, 0.80, FACE, 1]].map(([z, r, y, c, takes]) => ({ at: [0, y, z], r: [r, r * 1.05], c, takes, ...head })), false, 10)
for (const s of [1, -1]) sheep.skin([[0.09, 0.012], [0.13, 0.034], [0.19, 0.012]].map(([x, r]) => ({ at: [s * x, 0.93 - x * 0.2, 0.50], r: [0.028, r], c: FACE, ...head })).map((r, k) => ({ ...r, at: [r.at[0], r.at[1], 0.49 + k * 0.012] })), false, 6)
for (const [x, z, when] of [[0.12, 0.30, 0], [-0.12, 0.30, 0.5], [0.12, -0.32, 0.5], [-0.12, -0.32, 0]]) {
    const leg = { part: 2, when, about: [0.52, z] }
    sheep.skin([[0.50, 0.055, WOOL], [0.36, 0.036, FACE], [0.04, 0.026, FACE], [0.0, 0.032, FACE]].map(([y, r, c]) => ({ at: [x, y, z], r: [r, r], c, ...leg })), true, 6)
}
sheep.shadow()
sheep.skin([{ at: [0, 0, 0], r: [1, 1], c: [0, 0, 0], part: 3 }, { at: [0, 0.001, 0], r: [0.001, 0.001], c: [0, 0, 0], part: 3 }], true, 14)
sheep.save('sheep')
