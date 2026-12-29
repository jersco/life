// The lamps of a land.
// The shader says with `lamps_now()` how dark it is, 0 to 1, and how many of `numbers.lit.lamps` are lit.
const LAMP_HANGS: f32 = 22.0; // points over the ground that a flame burns
const LAMP_CORE: f32 = 700.0; // square points: how far the hot middle of its light goes
const LAMP_GAIN: f32 = 26.0; // how strong it is in that middle
const LAMP_NEAR: vec3<f32> = vec3<f32>(1.0, 0.78, 0.46); // its colour right at the flame, pale and hot
const LAMP_MID: vec3<f32> = vec3<f32>(1.0, 0.50, 0.21); // amber about it, in which things keep their own colours
const LAMP_FAR: vec3<f32> = vec3<f32>(0.86, 0.36, 0.14); // and brown where it ends
const LAMP_LEAST: f32 = 0.0022; // light too faint to be seen: it is taken off, and where nothing is left nothing more is asked
const LAMP_LOW: f32 = 9.0; // and how high over it the flame is that water shows: its foot more than its tip
const LAMP_GLINT: f32 = 1.0; // how strongly what is wet or of metal throws it back

// A lamp where it is now: the first few may be carried.
fn lamp_at(i: i32) -> vec4<f32> {
    let l = numbers.lit.lamps[i];
    if (i >= 8) { return l; }
    let c = numbers.lit.carried[i];
    let gone = door.time - c.z;
    let there = abs(c.w);
    // Fire that is thrown (below 0) flares up where it comes down, and goes out within a second.
    let after = max(gone - there, 0.0);
    let burns = select(1.0, select(0.7, 1.8 * pow(max(1.0 - after, 0.0), 2.0), after > 0.0), c.w < 0.0);
    return vec4<f32>(l.xy + c.xy * clamp(gone, 0.0, there), l.z, l.w * burns);
}

// The lamps that reach the patch of land at `p`, and the one that is numbered `k` among them: below 0 after the last.
fn lamps_near(p: vec2<f32>) -> vec4<f32> {
    let c = floor((p - numbers.lit.grid.xy) * numbers.lit.grid.zw);
    if (c.x < 0.0 || c.y < 0.0 || c.x > 11.0 || c.y > 11.0) { return vec4<f32>(0.0); }
    return numbers.lit.near[i32(c.y) * 12 + i32(c.x)];
}
fn lamp_near(near: vec4<f32>, k: i32) -> i32 {
    let four = u32(near[k / 4]);
    return i32((four >> (6u * u32(k % 4))) & 63u) - 1;
}

// What the lamps throw on a point of the ground, as light to add.
fn lamplight(p: vec2<f32>) -> vec3<f32> {
    var sum = 0.0;
    let near = lamps_near(p);
    if (near.x <= 0.0) { return vec3<f32>(0.0); }
    for (var k = 0; k < 16; k++) {
        let i = lamp_near(near, k);
        if (i < 0) { break; }
        let l = lamp_at(i);
        let d = (p - l.xy) * vec2<f32>(1.0, 2.0);
        let r = dot(d, d) / (l.z * l.z);
        if (r < 1.0) {
            let f = 1.0 - r;
            sum += f * f * (0.35 + 0.65 * f) * l.w * (0.86 + 0.14 * flicker(l.xy));
        }
    }
    return vec3<f32>(1.0, 0.365, 0.085) * min(sum, 1.8) * 2.5 * lamps_now().x;
}

// ---- The light of `Sky.mood`: each lamp stands somewhere, so that what faces it is lit, what is wet glints and what is
// behind a house is in its shadow. Places are measured along the tiles, in points, as `to_sun` has them. ----
struct Glow {
    on: vec3<f32>,  // what falls on it
    glint: vec3<f32>,  // what a smooth thing throws back into the eye
}
fn along(p: vec2<f32>) -> vec2<f32> { return vec2<f32>(p.x + 2.0 * p.y, 2.0 * p.y - p.x) * 0.70710678; }

// How dark it is for lamps: they are seen to burn from early dusk on.
fn lamps_lit() -> f32 { return sqrt(lamps_now().x); }

// How much of the lamp numbered `i` at `there` reaches `here`, past what stands about it (`numbers.lit.stands`, `numbers.lit.hides`):
// a shadow is sharp at the foot of what throws it and softer the farther it falls. High up walls stand over it.
fn unhidden(i: i32, here: vec2<f32>, there: vec2<f32>, high: f32) -> f32 {
    let four = numbers.lit.hides[i / 4];
    let bits = u32(four[i % 4] + 0.5);
    // The cheap way asks at corners, which are too far apart for the edge of a shadow.
    if (bits == 0u || numbers.hour.mood.w <= 0.5) { return 1.0; }
    let way = there - here;
    let long = length(way);
    let by = select(way, vec2<f32>(0.01), abs(way) < vec2<f32>(0.01));
    var open = 1.0;
    for (var k = 0u; k < 24u; k++) {
        let left = bits >> k;
        if (left == 0u) { break; }
        if ((left & 1u) == 0u) { continue; }
        let b = numbers.lit.stands[k];
        let one = (b.xy - here) / by;
        let two = (b.zw - here) / by;
        let comes = max(max(min(one.x, two.x), min(one.y, two.y)), 0.0);
        let goes = min(min(max(one.x, two.x), max(one.y, two.y)), 1.0);
        open *= 1.0 - smoothstep(0.0, 9.0 + 0.45 * comes * long, (goes - comes) * long);
    }
    return mix(open, 1.0, smoothstep(26.0, 60.0, high));
}

// What the lamps throw on a place `high` points over the ground at `p` that faces along `n`; `narrow` is how small the
// glint on it is, and `smooth_` the way what glints faces: water lies flatter than the stone under it.
fn lamps_on(p: vec2<f32>, high: f32, n: vec3<f32>, smooth_: vec3<f32>, narrow: f32) -> Glow {
    var out: Glow;
    out.on = vec3<f32>(0.0);
    out.glint = vec3<f32>(0.0);
    let near = lamps_near(p);
    let here = along(p);
    let eye = to_eye();
    for (var k = 0; k < 16; k++) {
        let i = lamp_near(near, k);
        if (i < 0) { break; }
        let l = lamp_at(i);
        let d = (l.xy - p) * vec2<f32>(1.0, 2.0);
        let r = dot(d, d) / (l.z * l.z);
        if (r >= 1.0 || l.w <= 0.0) { continue; }
        let f = 1.0 - r;
        let most = f * f * l.w * LAMP_CORE / (LAMP_CORE + dot(d, d)) - LAMP_LEAST;
        if (most <= 0.0) { continue; }
        // The flame sways, and all shadows with it; as it does, it burns brighter and lower.
        let sways = sin(vec2<f32>(door.time * 5.3 + l.x, door.time * 2.9 + l.y));
        let there = along(l.xy) + sways * 1.1;
        let way = vec3<f32>(there - here, LAMP_HANGS - high * 1.1547);
        let far = dot(way, way);
        let toward = way / sqrt(far + 0.01);
        let square = (dot(n, toward) + 0.10) / 1.10;
        if (square <= 0.0) { continue; }
        let near_ = LAMP_CORE / (LAMP_CORE + far);
        let much = max(f * f * near_ * l.w - LAMP_LEAST, 0.0) * (0.85 + 0.08 * sways.y + 0.09 * sways.x * sways.y) * unhidden(i, here, there, high);
        let own = mix(mix(LAMP_FAR, LAMP_MID, smoothstep(0.0, 0.30, near_)), LAMP_NEAR, smoothstep(0.30, 0.95, near_)) * much;
        out.on += own * square;
        let shown = normalize(vec3<f32>(way.xy, LAMP_LOW));
        out.glint += own * LAMP_MID * pow(max(dot(smooth_, normalize(shown + eye)), 0.0), narrow);
    }
    let much = LAMP_GAIN * lamps_lit();
    out.on *= much;
    out.glint *= much * LAMP_GLINT;
    return out;
}

// What `lamps_on` throws on a corner, for a tenth of its work: no glint, no shadow, and flames that do not sway. A weak
// machine asks it hundreds of thousands of times a frame.
fn lamps_lightly(p: vec2<f32>, high: f32, n: vec3<f32>) -> vec3<f32> {
    let near = lamps_near(p);
    if (near.x <= 0.0) { return vec3<f32>(0.0); }
    let here = along(p);
    let up = LAMP_HANGS - high * 1.1547;
    var sum = vec3<f32>(0.0);
    for (var k = 0; k < 16; k++) {
        let i = lamp_near(near, k);
        if (i < 0) { break; }
        let l = lamp_at(i);
        let way = vec3<f32>(along(l.xy) - here, up);
        let far = dot(way, way);
        let f = 1.0 - (far - up * up) / (l.z * l.z);
        if (f <= 0.0) { continue; }
        let near_ = LAMP_CORE / (LAMP_CORE + far);
        let much = f * f * near_ * l.w - LAMP_LEAST;
        let square = dot(n, way) * inverseSqrt(far + 0.01) + 0.10;
        if (much <= 0.0 || square <= 0.0) { continue; }
        sum += mix(LAMP_FAR, LAMP_NEAR, clamp(near_ * 1.15, 0.0, 1.0)) * (much * square * 0.86);
    }
    return sum * (LAMP_GAIN * lamps_lit() / 1.10);
}

// What the lamps throw on a corner `high` points over the ground at `p` that faces along `n`, by day and in a mood.
fn lamps_at_corner(p: vec2<f32>, high: f32, n: vec3<f32>) -> vec3<f32> {
    if (numbers.hour.mood.x <= 0.0) { return lamplight(p); }
    if (numbers.hour.mood.w > 0.5) { return mix(lamplight(p), lamps_on(p, high, n, n, 1.0).on, numbers.hour.mood.x); }
    let own = lamps_lightly(p, high, n);
    if (numbers.hour.mood.x >= 1.0) { return own; }
    return mix(lamplight(p), own, numbers.hour.mood.x);
}

// Which way over the ground the light of the lamps goes at `p`, y counted twice, and how strong it is: for the shadow of
// somebody who stands there.
fn lamps_from(p: vec2<f32>) -> vec3<f32> {
    var way = vec2<f32>(0.0);
    var sum = 0.0;
    let near = lamps_near(p);
    for (var k = 0; k < 16; k++) {
        let i = lamp_near(near, k);
        if (i < 0) { break; }
        let l = lamp_at(i);
        let d = (p - l.xy) * vec2<f32>(1.0, 2.0);
        let far = dot(d, d);
        let r = far / (l.z * l.z);
        if (r >= 1.0) { continue; }
        let much = (1.0 - r) * (1.0 - r) * LAMP_CORE / (LAMP_CORE + far) * l.w;
        way += d / sqrt(far + 1.0) * much * much;
        sum += much;
    }
    return vec3<f32>(way / max(length(way), 0.00001), sum * lamps_lit());
}
