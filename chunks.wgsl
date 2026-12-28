// Broken pieces that fly and lie about: a rough block for each record, made from the number of its corner. No two are alike,
// and none is a box: its corners are knocked in by its own chance, so that its sides are bent and each half of a side takes
// the light by itself. Solid, lit by the hour, and hidden by what is nearer.
struct Numbers {
    sun: vec4<f32>,
    sky: vec4<f32>,
    ground: vec4<f32>,
    haze: vec4<f32>,
    how: vec4<f32>,
    mood: vec4<f32>,
    sheet: vec4<f32>,             // z, w: how dark it is 0 to 1, how many lamps
    lamps: array<vec4<f32>, 40>,  // where, how far they reach, how strong
    stands: array<vec4<f32>, 24>,
    hides: array<vec4<f32>, 10>,
    carried: array<vec4<f32>, 8>,
    grid: vec4<f32>,
    near: array<vec4<f32>, 144>,
}
@group(0) @binding(3) var<uniform> numbers: Numbers;

#include "light.part.wgsl"
fn lamps_now() -> vec2<f32> { return numbers.sheet.zw; }
#include "lamps.part.wgsl"
#include "chunk.part.wgsl"

struct Varying {
    @builtin(position) position: vec4<f32>,
    @location(0) on: vec3<f32>,   // where on it, along its own axes, in points
    @location(1) @interpolate(flat) n: vec4<f32>,     // which way this part of it looks; of what it is
    @location(2) @interpolate(flat) turn: vec4<f32>,
    @location(3) @interpolate(flat) tint: vec4<f32>,  // as light; which one it is
    @location(4) @interpolate(flat) side: vec4<f32>,  // of its own axes, which one this side is across; whether it broke here
    @location(5) at: vec3<f32>,   // on the screen; how high over the ground
    @location(6) @interpolate(flat) lamp: vec3<f32>,
    @location(7) edge: vec3<f32>, // how far from each edge of this triangle
}

fn lit(c: vec3<f32>) -> vec3<f32> {
    return select(c / 12.92, pow((c + vec3<f32>(0.055)) / 1.055, vec3<f32>(2.4)), c > vec3<f32>(0.04045));
}

fn dice(p: vec3<i32>) -> f32 {
    var h = u32(p.x) * 374761393u + u32(p.y) * 668265263u + u32(p.z) * 2147483647u;
    h = (h ^ (h >> 13u)) * 1274126177u;
    h = h ^ (h >> 16u);
    return f32(h & 65535u) / 65535.0;
}

// Smooth noise, 0 to 1.
fn grain(p: vec3<f32>) -> f32 {
    let i = vec3<i32>(floor(p));
    let f = fract(p);
    let u = f * f * (3.0 - 2.0 * f);
    let a = mix(mix(dice(i), dice(i + vec3<i32>(1, 0, 0)), u.x), mix(dice(i + vec3<i32>(0, 1, 0)), dice(i + vec3<i32>(1, 1, 0)), u.x), u.y);
    let b = mix(mix(dice(i + vec3<i32>(0, 0, 1)), dice(i + vec3<i32>(1, 0, 1)), u.x), mix(dice(i + vec3<i32>(0, 1, 1)), dice(i + vec3<i32>(1, 1, 1)), u.x), u.y);
    return mix(a, b, u.z);
}

// One of its eight corners, `s` saying which: knocked in as its stuff breaks.
fn corner(s: vec3<f32>, half: vec3<f32>, what: i32, own: i32) -> vec3<f32> {
    let k = i32(s.x + 1.0) * 2 + i32(s.y + 1.0) + i32(s.z + 1.0) / 2;
    let r = vec3<f32>(dice(vec3<i32>(own, k, 1)), dice(vec3<i32>(own, k, 2)), dice(vec3<i32>(own, k, 3)));
    // The corner that was broken off, and one more that lost less.
    let lost = i32(dice(vec3<i32>(own, 9, 4)) * 7.99);
    var in_ = r * 0.22 + 0.02;
    var s_ = s;
    if (what == 1) {
        // Timber is sawn along and torn across, at one end more than at the other.
        let torn = select(0.5, 2.6, s.x > 0.0) * half.y / max(half.x, 0.001);
        in_ = vec3<f32>(min(r.x * torn, 0.7), 0.10 * r.y, 0.10 * r.z);
    } else if (what == 2 || what == 3) {
        in_ = 0.12 + r * 0.38;
    } else if (what == 4) {
        // A splinter: it runs to a point.
        in_ = vec3<f32>(r.x * 0.25, 0.1 + 0.2 * r.y, 0.1 + 0.2 * r.z) + select(vec3<f32>(0.0), vec3<f32>(0.0, 0.62, 0.62), s.x > 0.0);
    } else {
        // Stone breaks wedgelike: one end of it is narrower, and whole corners are off.
        let thin = vec2<f32>(dice(vec3<i32>(own, 9, 5)), dice(vec3<i32>(own, 9, 6))) * 0.26;
        if (s.x > 0.0) { s_ = vec3<f32>(s.x, s.y * (1.0 - thin.x), s.z * (1.0 - thin.y)); }
        if (k == lost) { in_ += vec3<f32>(0.40, 0.34, 0.32) * (0.5 + 0.6 * r.yzx); }
        else if (k == (lost + 5) % 8) { in_ += vec3<f32>(0.16, 0.34, 0.26); }
    }
    return s_ * half * (1.0 - min(in_, vec3<f32>(0.9)));
}

@vertex
fn vs(s: Chunk, @builtin(vertex_index) i: u32) -> Varying {
    var out: Varying;
    let far = length(s.half.xyz);
    let mid = on_screen(s.at.xy) - vec2<f32>(0.0, (s.at.z + s.at.w) * door.zoom);
    if (s.half.w <= 0.0 || far * door.zoom * door.scale < 0.4 || beside(mid, far * 1.2)) { out.position = nowhere(); return out; }
    let what = i32(s.what.x + 0.5);
    let own = i32(s.what.y * 8191.0);
    let half = s.half.xyz * s.half.w;
    // Side by side, two triangles each: from which corner to which.
    let k = i % 3u;
    let tri = (i / 3u) % 2u;
    let side = i / 6u;
    let axis = side / 2u;
    let way = select(1.0, -1.0, side % 2u == 1u);
    var p: array<vec3<f32>, 3>;
    for (var j = 0u; j < 3u; j++) {
        // 0 1 2 and 2 1 3, or the other way across the side: a side is bent along either of its two diagonals.
        var c = select(j, 3u - j, tri == 1u);
        if (dice(vec3<i32>(own, i32(side), 6)) > 0.5) { c = c ^ 1u; }
        let a = f32(c & 1u) * 2.0 - 1.0;
        let b = f32(c >> 1u) * 2.0 - 1.0;
        var t = vec3<f32>(way, a, b);
        if (axis == 1u) { t = vec3<f32>(a, way, b); }
        if (axis == 2u) { t = vec3<f32>(a, b, way); }
        p[j] = corner(t, half, what, own);
    }
    var n = normalize(cross(p[1] - p[0], p[2] - p[0]) + vec3<f32>(0.0, 0.0, 1e-9));
    if (dot(n, p[0] + p[1] + p[2]) < 0.0) { n = -n; }
    let look = turned_by_(s.turn, n);
    // What looks away from the eye is hidden by the rest of it.
    if (dot(look, to_eye()) <= 0.0) { out.position = nowhere(); return out; }
    let here = select(select(p[2], p[1], k == 1u), p[0], k == 0u);
    let g = as_ground(turned_by_(s.turn, here));
    let flat_ = s.at.xy + g.xy;
    let lift = s.at.z + s.at.w + g.z;
    let at = on_screen(flat_) - vec2<f32>(0.0, lift * door.zoom);
    out.position = door_place(at);
    out.position.z = how_deep(flat_, lift);
    out.at = vec3<f32>(at, max(s.at.w + g.z, 0.0));
    out.on = here;
    out.n = vec4<f32>(look, f32(what));
    out.turn = s.turn;
    out.tint = vec4<f32>(lit(s.tint.rgb), s.what.y);
    // The end of a beam, or a side of a stone that broke just now, is paler than what the weather had.
    var fresh = 0.0;
    if (what == 1) { fresh = f32(axis == 0u); }
    if (what == 0) { fresh = step(0.62, dice(vec3<i32>(own, i32(side * 2u + tri), 5))); }
    out.side = vec4<f32>(f32(axis == 0u), f32(axis == 1u), f32(axis == 2u), fresh);
    // How far each corner is from the edge across from it, in points.
    let area = length(cross(p[1] - p[0], p[2] - p[0]));
    out.edge = vec3<f32>(0.0);
    if (k == 0u) { out.edge.x = area / max(distance(p[1], p[2]), 0.001); }
    if (k == 1u) { out.edge.y = area / max(distance(p[2], p[0]), 0.001); }
    if (k == 2u) { out.edge.z = area / max(distance(p[0], p[1]), 0.001); }
    out.lamp = vec3<f32>(0.0);
    if (numbers.sheet.w > 0.5) {
        out.lamp = lamps_at_corner(s.at.xy, max(s.at.w, 0.0), look);
    }
    return out;
}

@fragment
fn fs(v: Varying) -> @location(0) vec4<f32> {
    let cover = door_cover(v.at.xy);
    let what = i32(v.n.w + 0.5);
    let px = door.zoom * door.scale;  // pixels to a point: finer than those nothing is worked out
    let fine = smoothstep(1.5, 4.0, px);
    let own = v.tint.w * 91.7;
    var c = v.tint.rgb;
    var n = v.n.xyz;
    var shine = 0.0;
    let on = v.on + vec3<f32>(own, own * 0.7, own * 1.3);
    if (what == 1) {
        // The grain runs along it; across the torn end there are only splinters.
        let along = grain(vec3<f32>(on.x * 0.16, on.y * 2.4, on.z * 2.4));
        let fibre = grain(vec3<f32>(on.x * 0.5, on.y * 6.0, on.z * 6.0));
        let across = v.side.w;
        c *= mix(0.55 + 0.62 * along + 0.28 * (fibre - 0.5) * fine, 1.35 + 0.8 * (fibre - 0.45), across);
        c = mix(c, c * vec3<f32>(1.10, 1.0, 0.82), across);
        n = normalize(n + turned_by_(v.turn, vec3<f32>(0.0, along - 0.5, fibre - 0.5)) * 0.55 * fine);
    } else if (what == 4) {
        let vein = grain(on * 0.9);
        let rim = pow(1.0 - max(dot(n, to_eye()), 0.0), 2.0);
        c *= 0.55 + 0.6 * vein + 0.9 * rim;
        shine = 1.0;
    } else {
        let broad = grain(on * 0.42);
        let mid = grain(on * 1.15);
        let small = mix(0.5, grain(on * 3.1), fine);
        let rough = broad * 0.42 + mid * 0.36 + small * 0.22;
        let hewn = vec3<f32>(mid - 0.5, grain(on.yzx * 1.15 + 31.0) - 0.5, small - 0.5);
        n = normalize(n + turned_by_(v.turn, hewn) * mix(0.35, 0.85, fine));
        if (what == 0) {
            // Lichen and soot on the old sides, the grey of the quarry where it broke. In its pits it is dark.
            c *= mix(vec3<f32>(0.66, 0.66, 0.62), vec3<f32>(1.16, 1.13, 1.08), v.side.w) * (0.58 + 0.84 * rough);
            c *= 1.0 - 0.45 * smoothstep(0.34, 0.20, mid) * fine;
        } else if (what == 2) {
            c *= 0.55 + 0.9 * rough;
        } else {
            c *= 0.45 + 1.0 * broad;
            shine = 0.55;
        }
    }
    // Edges are chipped, and catch the light.
    let edge = min(v.edge.x, min(v.edge.y, v.edge.z));
    if (what == 0) { c *= 1.0 + 0.34 * (1.0 - smoothstep(0.0, 0.45, edge)) * fine * step(0.35, grain(on * 0.8)); }
    // Little of the sky reaches what lies close to the ground, and nothing its underside.
    let open = (0.50 + 0.50 * smoothstep(-0.7, 0.6, n.z)) * (0.66 + 0.34 * smoothstep(0.0, 5.0, v.at.z));
    let sun_dir = to_sun();
    let sun_ = over_ridge(0.0);
    let face = max(dot(n, sun_dir), 0.0);
    var light = c * (numbers.sun.rgb * sun_ * (face * 0.97 + 0.03) + numbers.sky.rgb * (0.50 + 0.50 * n.z) * open * 1.15 + numbers.ground.rgb * (0.35 + 0.65 * (1.0 - n.z)) * (0.25 + 0.75 * open));
    light += c * v.lamp * (0.40 + 0.60 * open);
    if (shine > 0.0) {
        // Wet, or of ice: the sky and the sun lie on it.
        let eye = to_eye();
        let glint = pow(max(dot(n, normalize(eye + sun_dir)), 0.0), 34.0);
        let away = pow(1.0 - max(dot(n, eye), 0.0), 4.0);
        light += (numbers.sun.rgb * sun_ * glint * 0.45 + numbers.sky.rgb * (away * 0.5 + 0.05)) * shine;
    }
    return vec4<f32>(as_seen(light), 1.0) * cover;
}
