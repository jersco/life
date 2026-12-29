// Fire as a body in space, for `flames.wgsl` and `flares.wgsl`: how a ray of the eye goes through it, and what burns and smokes at
// a place. Lengths are in heights of the flames, x and y over the flat ground, z up. It reads `drift` (drift.part.wgsl).

// How much of the depth of the ground is seen, the sine of the angle that the eye looks down at. A picture that is not tilted
// was painted at that of a land.
fn eye_slant() -> f32 { let s = length(door.orbit.zw); return select(s, 0.5, s > 0.98); }
// How the eye has gone round the land: cosine and sine.
fn eye_side() -> vec2<f32> { return vec2<f32>(door.orbit.x, door.orbit.z / max(length(door.orbit.zw), 0.01)); }
// A place about a foot, as the eye has it: to the right, up on the screen, and how far on along the ray.
fn before_eye(p: vec3<f32>, side: vec2<f32>, slant: f32) -> vec3<f32> {
    let up = sqrt(1.0 - slant * slant);
    let near = side.y * p.x + side.x * p.y;
    return vec3<f32>(side.x * p.x - side.y * p.y, up * p.z - slant * near, 0.0 - up * near - slant * p.z);
}

// The one wind over the land goes this way, as leaves and cloth have it.
const BLOWS: vec2<f32> = vec2<f32>(0.970, 0.243);
// How far the fire's own draught and the wind have carried what is `z` up.
fn carried(z: f32, t: f32, seed: f32) -> vec2<f32> {
    let gust = 0.10 + 0.06 * sin(t * 0.7 + seed) + 0.03 * sin(t * 1.9 + seed * 2.3);
    let curl = vec2<f32>(sin(z * 4.1 - t * 3.3 + seed * 5.0) + 0.6 * sin(z * 7.3 - t * 5.7 + seed), sin(z * 3.7 - t * 2.9 + seed * 3.0) + 0.6 * sin(z * 6.7 - t * 6.1 + seed * 7.0));
    return BLOWS * gust * z * z + curl * 0.035 * min(z, 1.4);
}

// How far to each side anything of a fire goes at a height.
fn wide_at(z: f32, broad: f32) -> f32 { return 0.44 * broad + 0.08 + 0.48 * max(z - 0.7, 0.0); }

// How far a place is from a fire's bed: a point, or a line that goes as far as `run` to both sides.
fn off_bed(q: vec2<f32>, run: vec2<f32>) -> f32 {
    let long = dot(run, run);
    if (long < 0.0001) { return length(q); }
    return length(q - run * clamp(dot(q, run) / long, -1.0, 1.0));
}

// What burns at a place: how thick, and how hot, 0 to 1.
fn burns_at(p: vec3<f32>, t: f32, seed: f32, broad: f32, run: vec2<f32>, fine: bool) -> vec2<f32> {
    let z = p.z;
    let q = p.xy - carried(z, t, seed);
    let r = off_bed(q, run) / broad;
    if (r > 0.42 + 0.10 * z) { return vec2<f32>(0.0); }
    // Two winds of chance at paces that never come round together: great tongues, and what frays them. They are drawn out
    // upward, the more the higher, as the flames run faster there.
    var n = drift(vec3<f32>(q * 1.05 + seed * vec2<f32>(0.37, 0.61) + t * 0.023, z * 0.40 - t * 0.66)) - 0.5;
    if (fine) { n = n * 0.80 + 0.46 * (drift(vec3<f32>(q.yx * 2.0 - t * 0.037 + seed, z * 0.72 - t * 1.13)) - 0.5); }
    // Wide over its bed, then drawn together by the air that it sucks in; and its height is another on every side of it.
    let many = drift(vec3<f32>(q * 0.62 + seed * 0.71, t * 0.23)) - 0.5;
    var tall = 1.10 + 0.55 * many;
    var body = 0.315;
    if (dot(run, run) > 0.0001) {
        // Along a line it is several fires that wander: high where there is much to burn, all but out between them.
        let lit = smoothstep(-0.15, 0.13, many);
        tall = 0.42 + 0.95 * lit;
        body *= 0.40 + 0.72 * lit;
    }
    body *= smoothstep(-0.16, 0.14, z) * pow(max(1.0 - z / tall, 0.0), 0.85);
    let edge = body - r + n * (0.17 + 0.52 * z) - 0.10 * max(z - 0.45, 0.0);
    let thick = smoothstep(0.0, 0.07, edge) * (1.0 - smoothstep(1.2, 1.7, z));
    // Hollow over the wood, where nothing burns yet.
    let hollow = 1.0 - 0.70 * smoothstep(0.24, 0.02, z) * smoothstep(0.26, 0.05, r);
    // Redder where it only just comes out of what it burns.
    return vec2<f32>(thick * hollow, clamp(edge * 5.0 + 0.38 - 0.50 * z - 0.30 * smoothstep(0.10, -0.12, z), 0.0, 1.0));
}

// From where over the flat ground the sun comes (`to_sun` runs along the tiles).
fn to_sun_over() -> vec2<f32> { let s = to_sun(); return vec2<f32>(s.x - s.y, s.x + s.y) * 0.7071068; }

// Smoke at a place, of a fire that gives so `much` of it: over 1 it goes up as many times as high. How thick, and how much its heaps there look up and to the sun, -1 to 1.
fn smokes_at(p: vec3<f32>, t: f32, seed: f32, broad: f32, run: vec2<f32>, much: f32, sun: vec2<f32>) -> vec2<f32> {
    let z = p.z;
    let q = p.xy - carried(z, t, seed);
    let wide = 0.10 * broad + 0.04 + 0.19 * z;
    // Over a long bed it draws together to one column.
    let off = off_bed(q, run * max(1.0 - 0.45 * z, 0.0));
    let r = off * off / (wide * wide);
    if (r > 2.2) { return vec2<f32>(0.0); }
    let great = drift(vec3<f32>(q * 0.55 + seed * 0.43, z * 0.26 - t * 0.20)) - 0.5;
    // The great heaps push the small ones aside, so that they roll.
    let small = drift(vec3<f32>(q.yx * 1.35 - seed + great * 0.30, z * 0.62 - t * 0.43 + great * 0.12)) - 0.5;
    let n = 0.5 + great * 0.65 + small * 0.42;
    let thick = smoothstep(0.46, 1.00, n + 0.36 - r * 0.40) * smoothstep(0.60, 1.20, z) * (1.0 - smoothstep(0.4, 1.0, z / (2.75 * max(much, 1.0))));
    return vec2<f32>(thick, clamp(dot(q, sun) / wide * 0.8 + small * 1.6 + great * 0.6, -1.0, 1.0));
}

// Of a fire, as it is followed along a ray.
struct Fire { t: f32, seed: f32, broad: f32, strong: f32, smoke: f32, run: vec2<f32> }

// What the eye sees of a fire along a ray from `a` to `b`, in `n` steps, each ray begun `first` of a step on. The ray passes
// `across` from the fire's foot and `foot` over it; `side` is how the eye has gone round (`eye_side`).
fn through_fire(of_: Fire, across: f32, foot: f32, a: f32, b: f32, n: f32, first: f32, side: vec2<f32>, slant: f32, fine: bool) -> vec4<f32> {
    let up = sqrt(1.0 - slant * slant);
    let step_ = (b - a) / n;
    let seen = as_seen(vec3<f32>(0.050, 0.044, 0.038) * (numbers.hour.sun.rgb + numbers.hour.sky.rgb * 1.5) / (0.4 + 0.6 * max(of_.smoke, 1.0)));
    // Soot is grey by night too: blue before flames would make them green.
    let sky = mix(seen, vec3<f32>(dot(seen, vec3<f32>(0.30, 0.55, 0.15))) * vec3<f32>(1.06, 1.0, 0.98), 0.75);
    let sun = to_sun_over();
    var out = vec4<f32>(0.0);
    var through = 1.0;
    for (var i = 0; i < STEPS; i++) {
        if (f32(i) >= n || through < 0.03) { break; }
        let s = a + (f32(i) + first) * step_;
        let near = 0.0 - up * s;
        let at = vec3<f32>(side.x * across + side.y * near, side.x * near - side.y * across, foot - slant * s);
        if (at.z < 1.7 * of_.strong) {
            let f = burns_at(at / vec3<f32>(1.0, 1.0, max(of_.strong, 0.15)), of_.t, of_.seed, of_.broad, of_.run, fine);
            if (f.x > 0.0) {
                let hides = 1.0 - exp(-f.x * step_ * 8.0);
                // Blue at the root, where it burns clean.
                let root = smoothstep(0.20, 0.0, at.z) * (1.0 - f.y);
                let c = fire_light(fire_heat(f.y) * mix(0.6, 1.0, min(of_.strong, 1.0))) + vec3<f32>(0.01, 0.03, 0.14) * root;
                out += vec4<f32>(c, 1.0) * hides * through;
                through *= 1.0 - hides;
            }
        }
        if (of_.smoke > 0.0 && at.z > 0.55) {
            let heap = smokes_at(at, of_.t, of_.seed, of_.broad, of_.run, of_.smoke, sun);
            if (heap.x > 0.0) {
                let hides = 1.0 - exp(-heap.x * min(of_.smoke, 1.0) * step_ * 4.5);
                // Orange from below, as long as the flames are near.
                let under = max(1.45 - at.z, 0.0);
                out += vec4<f32>(sky * (1.0 + 0.55 * heap.y) + vec3<f32>(0.40, 0.115, 0.026) * under * (0.25 + under) * (1.0 - 0.6 * heap.y), 1.0) * hides * through;
                through *= 1.0 - hides;
            }
        }
    }
    return out;
}

// The colour of so much light of a fire on its way to the eye: dull red where it is thin, orange, then all but white.
fn fire_light(much: vec3<f32>) -> vec3<f32> { return vec3<f32>(1.0) - exp(-much); }
// How much of each colour what is so hot gives, 0 to 1: five steps of it, as coals and flames have them.
fn fire_heat(h: f32) -> vec3<f32> {
    var c = mix(vec3<f32>(0.30, 0.022, 0.003), vec3<f32>(1.15, 0.14, 0.012), clamp(h * 3.6, 0.0, 1.0));
    c = mix(c, vec3<f32>(3.0, 0.62, 0.06), clamp(h * 3.6 - 1.0, 0.0, 1.0));
    c = mix(c, vec3<f32>(5.5, 1.70, 0.30), clamp(h * 3.6 - 2.0, 0.0, 1.0));
    return mix(c, vec3<f32>(8.0, 3.40, 1.15), clamp(h * 6.0 - 5.0, 0.0, 1.0));
}
