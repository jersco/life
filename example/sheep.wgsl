// The example's sheep. Life's part says where each of a herd is, by the clock alone; how its legs go and how it grazes is
// said here. README.md, "People, herds and heroes".

struct Numbers {
    sun: vec4<f32>,
    sky: vec4<f32>,
    ground: vec4<f32>,
    haze: vec4<f32>,
    how: vec4<f32>,
    sheet: vec4<f32>,  // wide, high, how dark it is 0 to 1, how many lamps
    lamps: array<vec4<f32>, 40>,
    more: vec4<f32>,  // how dark shadows are, and how many of `spots` there are
    spots: array<vec4<f32>, 8>,
}
@group(0) @binding(3) var<uniform> numbers: Numbers;

struct Corner {
    @location(5) p: vec3<f32>,  // metres: across, up, forward
    @location(6) n: vec4<f32>,  // snorm8, the last how open the sky is
    @location(7) c: vec4<f32>,  // unorm8
    @location(8) b: vec4<u32>,  // u8: 0 its body, 1 its head, 2 a leg, 3 its shadow; a leg's turn; how much of the head's bow it takes
    @location(9) q: vec2<f32>,  // what that turns about, up and forward
}
struct Out {
    @builtin(position) place: vec4<f32>,
    @location(0) screen: vec2<f32>,
    @location(1) n: vec4<f32>,
    @location(2) c: vec3<f32>,
    @location(3) own: vec4<f32>,  // where on it; 1 for its shadow
    @location(4) lamp: vec3<f32>,
}

// ---- The light: the same in every shader that has it. Change it in Life's light.part.wgsl.txt and run its scripts/parts.mjs.

const EYE_OPEN: f32 = 1.0; // 0.4..2 how wide the eye is open
const NIGHT_BLUE: f32 = 0.62; // 0..1 how far colour is lost in the dark
const CONTRAST: f32 = 0.14; // 0.02..0.4 how much light white takes
// Toward the sun. x and y run along the tiles, both toward whoever looks; z is up. It comes from the left and from this side.
fn to_sun() -> vec3<f32> { return normalize(vec3<f32>(-0.28, 0.96, max(numbers.sun.w, 0.02))); }

// How much of the sun is over the horizon that a place has: `dark` is how high it must stand, over 2.5.
fn over_ridge(dark: f32) -> f32 {
    let soft = 0.05 + 0.10 * min(numbers.sun.w, 1.0);
    return smoothstep(-soft, soft * 0.6, numbers.sun.w - dark * 2.5);
}

// Amounts of light as a screen shows them: bright things run softly into white, and in the dark the eye loses hue and sees blue.
fn as_seen(light_: vec3<f32>) -> vec3<f32> {
    let light = light_ * EYE_OPEN;
    let much = dot(light, vec3<f32>(0.25, 0.60, 0.15));
    let blind = NIGHT_BLUE * numbers.sky.w * (1.0 - smoothstep(0.03, 0.30, much));
    let x = mix(light, much * vec3<f32>(0.66, 0.96, 1.42), blind);
    let y = clamp((x * (2.51 * x + 0.03)) / (x * (2.43 * x + 0.59) + CONTRAST), vec3<f32>(0.0), vec3<f32>(1.0));
    return pow(y, vec3<f32>(1.0 / 2.2));
}

// What was painted, as amounts of light.
fn as_light(c: vec3<f32>) -> vec3<f32> { return pow(max(c, vec3<f32>(0.0)), vec3<f32>(2.2)); }

// Ground that fingers turn (`door.orbit`) keeps its places; the eye goes round it. Toward the eye, as `to_sun` has it.
fn to_eye() -> vec3<f32> {
    let c = door.orbit.x;
    let s = door.orbit.z * 2.0;
    return vec3<f32>((s + c) * 0.6123724, (c - s) * 0.6123724, 0.5);
}

// A way over the ground as it is before the eye: x to the right, y toward it, and no shorter for that.
fn seen_way(v: vec2<f32>) -> vec2<f32> {
    let s = door.orbit.z * 2.0;
    return vec2<f32>(door.orbit.x * v.x - s * v.y, s * v.x + door.orbit.x * v.y);
}

// The land's numbers are of a picture, whose points down are half as far as those across; the door's ground is flat and
// tilts by itself. A floor that is not tilted is as it is painted.
fn laid(p: vec2<f32>) -> vec2<f32> { return vec2<f32>(p.x, p.y / max(length(door.orbit.zw), 0.01)); }

// The place on the screen of a place of the land.
fn on_screen(p: vec2<f32>) -> vec2<f32> { return door_on_screen(vec3<f32>(laid(p), 0.0)); }

// From where on the screen the sun comes: x to the right, y toward the eye.
fn sun_side() -> vec2<f32> { return seen_way(vec2<f32>(-0.877, 0.481)); }

// How many points of ground, away from the eye, a door with `depth` tells apart: all that shows, and what is hidden by it.
fn how_far() -> f32 { return door.box_rect.w / max(door.zoom, 0.0001) * 1.3 + 1800.0; }

// How deep in it a place of the ground is, `lift` points over it.
fn how_deep(p: vec2<f32>, lift: f32) -> f32 {
    let y = dot(door.orbit.zw, laid(p)) + (door.origin.y - door.box_rect.y - door.box_rect.w * 0.5) / max(door.zoom, 0.0001);
    return clamp(0.5 - (y + lift / 3.0) / how_far(), 0.001, 0.999);
}
// ---- End of the light.

fn lamps_now() -> vec2<f32> { return numbers.sheet.zw; }
// ---- The lamps: the same in every shader that has it. Change it in Life's lamps.part.wgsl.txt and run its scripts/parts.mjs.
// The shader says with `lamps_now()` how dark it is, 0 to 1, and how many of `numbers.lamps` are lit.

// What the lamps throw on a point of the ground, as light to add.
fn lamplight(p: vec2<f32>) -> vec3<f32> {
    var sum = 0.0;
    let now = lamps_now();
    let n = i32(now.y + 0.5);
    for (var i = 0; i < 40; i++) {
        if (i >= n) { break; }
        let l = numbers.lamps[i];
        let d = (p - l.xy) * vec2<f32>(1.0, 2.0);
        let r = dot(d, d) / (l.z * l.z);
        if (r < 1.0) {
            let f = 1.0 - r;
            let flick = 0.93 + 0.07 * sin(door.time * (7.0 + f32(i % 5)) + f32(i) * 1.7) * sin(door.time * 3.1 + f32(i));
            sum += f * f * (0.35 + 0.65 * f) * l.w * flick;
        }
    }
    return vec3<f32>(1.0, 0.43, 0.115) * min(sum, 1.8) * 2.5 * now.x;
}
// ---- End of the lamps.

// ---- The herd: the same in every shader that has it. Change it in Life's herd.part.wgsl.txt and run its scripts/parts.mjs.
// It needs the light (light.part.wgsl.txt) and the numbers of a crowd (README.md). A herd's record:
struct Roamer {
    @location(0) place: vec4<f32>,  // the middle of its home on the ground, how far that is lifted, points to a metre
    @location(1) home: vec4<f32>,   // how far from its herd it keeps, across and down; which herd, 0 to 1; how far the herd roams
    @location(2) more: vec4<f32>,   // which of many it is, 0 to 1; how the ground rises across and down; how high it flies, or 0
    @location(3) tint: vec4<f32>,   // unorm8, over 2
    @location(4) own: vec4<f32>,    // unorm8: how high the sun must stand to be seen from there; how fast it is, over 4 metres a second, or 40 in the air; its stride, over 4 metres; spare
}
// Where one is now: its place on the ground and the way it looks. How far its legs have gone, in rounds; whether it is on
// its way, 0 to 1; and how much it makes off from somebody near, 0 to 1.
struct Roamed { at: vec2<f32>, way: f32, steps: f32, moves: f32, afraid: f32 }

const HERD_ROUND: f32 = 6.2831853;
// Seconds from one going to the next. An hour of the clock is a whole number of them.
const HERD_RESTS: f32 = 24.0;
const HERD_PLACES: f32 = 150.0;

fn herd_chance(p: vec2<f32>) -> vec2<f32> {
    var q = fract(vec3<f32>(p.x, p.y, p.x) * vec3<f32>(0.1031, 0.1030, 0.0973));
    q += dot(q, q.yzx + 33.33);
    return fract((q.xx + q.yz) * q.zy);
}

// The `i`th place a herd goes to, about its home, in points.
fn herd_goes_to(herd: f32, own: f32, i: f32) -> vec2<f32> {
    let k = i - floor(i / HERD_PLACES) * HERD_PLACES;
    let c = herd_chance(vec2<f32>(k + 1.0, herd * 977.0 + 3.0));
    let o = herd_chance(vec2<f32>(k + 211.0, own * 811.0 + 5.0)) - 0.5;
    let r = sqrt(c.x);
    return vec2<f32>(cos(c.y * HERD_ROUND), sin(c.y * HERD_ROUND) * 0.5) * r + o * vec2<f32>(0.30, 0.15);
}

// A way over the ground, in points, as the angle it is to the tiles; and from one to another the shorter way round.
fn way_over(d: vec2<f32>) -> f32 { return atan2(d.x / 48.0 + d.y / 24.0, d.y / 24.0 - d.x / 48.0); }
fn way_between(a: f32, b: f32, k: f32) -> f32 {
    let d = b - a;
    return a + (d - HERD_ROUND * floor(d / HERD_ROUND + 0.5)) * k;
}

// One on foot: with its herd from place to place about its home, resting between. It keeps `shy` points from whoever is
// among the land's `spots`.
fn roamed(s: Roamer, shy: f32) -> Roamed {
    var r: Roamed;
    let seed = s.more.x;
    // The herd sets out together, each a little after another.
    let u = door.time / HERD_RESTS + s.home.z * 31.0;
    let i = floor(u);
    let f = fract(u) * HERD_RESTS - seed * 2.5;
    let a = herd_goes_to(s.home.z, seed, i - 1.0) * s.home.w;
    let b = herd_goes_to(s.home.z, seed, i) * s.home.w;
    let before = herd_goes_to(s.home.z, seed, i - 2.0) * s.home.w;
    let far = length((b - a) * vec2<f32>(1.0, 2.0));
    let speed = s.own.y * 4.0 * s.place.w;
    let long = max(far / speed, 0.5) * 1.25;
    let k = clamp((f - 1.4) / long, 0.0, 1.0);
    // It sets off and stops softly.
    let gone = clamp(k + (sin(k * HERD_ROUND) * -0.10) * step(0.0, k), 0.0, 1.0);
    r.at = s.place.xy + s.home.xy + mix(a, b, gone);
    r.way = way_between(way_over(a - before), way_over(b - a), smoothstep(0.2, 1.8, f));
    r.moves = smoothstep(0.0, 0.06, k) * (1.0 - smoothstep(0.94, 1.0, k));
    r.steps = gone * far / (s.own.z * 4.0 * s.place.w);
    let spots = i32(numbers.more.y + 0.5);
    for (var j = 0; j < 8; j++) {
        if (j >= spots) { break; }
        let d = (r.at - numbers.spots[j].xy) * vec2<f32>(1.0, 2.0);
        let near = max(length(d), 0.5);
        let off = max(shy - near, 0.0);
        if (off > 0.0) {
            r.at += d / near * vec2<f32>(1.0, 0.5) * off * 1.5;
            r.steps += off * 1.5 / (s.own.z * 8.0 * s.place.w);
            let flees = smoothstep(0.0, 14.0, off);
            r.way = way_between(r.way, way_over(d * vec2<f32>(1.0, 0.5)), flees);
            r.afraid = max(r.afraid, flees);
        }
    }
    return r;
}

// One in the air: round and round, wider and narrower, a whole number of rounds to the hour. `steps` says to which side
// it leans, 1 or -1.
fn circled(s: Roamer) -> Roamed {
    var r: Roamed;
    let seed = s.more.x;
    let wide = s.home.w * (0.75 + 0.25 * sin(door.time * HERD_ROUND * 9.0 / 3600.0 * 5.0 + seed * 40.0));
    let speed = s.own.y * 40.0 * s.place.w;
    let turns = floor(speed * 3600.0 / (HERD_ROUND * max(s.home.w, 1.0)) + 1.0);
    let side = select(-1.0, 1.0, fract(s.home.z * 7.0) > 0.5);
    let a = side * (door.time / 3600.0 * turns * HERD_ROUND) + seed * 1.7 + s.home.z * HERD_ROUND;
    r.at = s.place.xy + s.home.xy + vec2<f32>(cos(a), sin(a) * 0.5) * wide;
    r.way = way_over(vec2<f32>(-sin(a), cos(a) * 0.5) * side);
    r.steps = side;
    r.moves = 1.0;
    return r;
}

// Where a place of the ground is that is `t` metres from where one stands, x and y along the tiles; and how high it lies.
fn herd_ground(s: Roamer, at: vec2<f32>, t: vec2<f32>) -> vec3<f32> {
    let m = t * (s.place.w / 33.94);
    let g = at + vec2<f32>((m.x - m.y) * 24.0, (m.x + m.y) * 12.0);
    return vec3<f32>(g, s.place.z + dot(s.more.yz, g - s.place.xy));
}

// A way of its body (across, up, forward) as the light has it: x and y along the tiles, z up.
fn herd_faces(way: f32, n: vec3<f32>) -> vec3<f32> {
    let c = cos(way);
    let z = sin(way);
    return vec3<f32>(n.x * c + n.z * z, n.z * c - n.x * z, n.y);
}

// A point of its body, in metres across, up and forward, `lift` points over the ground: where on the screen, and how deep.
fn herd_place(s: Roamer, r: Roamed, p: vec3<f32>, lift: f32) -> vec3<f32> {
    let g = herd_ground(s, r.at, herd_faces(r.way, p).xy);
    let high = g.z + lift + p.y * s.place.w / 33.94 * 29.394;
    return vec3<f32>(on_screen(g.xy) - vec2<f32>(0.0, high * door.zoom), how_deep(g.xy, high));
}
// ---- End of the herd.

// Turned forward and down about `at`: up is x, forward is y.
fn bowed(p: vec2<f32>, at: vec2<f32>, a: f32) -> vec2<f32> {
    let d = p - at;
    return at + vec2<f32>(d.x * cos(a) - d.y * sin(a), d.y * cos(a) + d.x * sin(a));
}

@vertex
fn vs(s: Roamer, shape: Corner) -> Out {
    let seed = s.more.x;
    let r = roamed(s, 60.0 + 25.0 * seed);
    var p = shape.p;
    var n = shape.n.xyz;
    var out: Out;
    if (shape.b.x == 3u) {
        let g = herd_ground(s, r.at, herd_faces(r.way, vec3<f32>(p.x * 0.34, 0.0, p.z * 0.62)).xy);
        out.screen = on_screen(g.xy) - vec2<f32>(0.0, g.z * door.zoom);
        out.place = door_place(out.screen);
        out.place.z = how_deep(g.xy, g.z + 0.6);
        out.own = vec4<f32>(p, 1.0);
        return out;
    }
    let swing = max(r.moves * 0.45, r.afraid * 0.65);
    if (shape.b.x == 2u) {
        let a = HERD_ROUND * (r.steps + f32(shape.b.y) / 255.0);
        p = vec3<f32>(p.x, bowed(p.yz, shape.q, sin(a) * swing) + vec2<f32>(max(cos(a), 0.0) * swing * 0.12, 0.0));
    }
    if (shape.b.x == 1u) {
        // Resting, most of the time it grazes.
        let grazes = (1.0 - r.moves) * (1.0 - r.afraid) * smoothstep(-0.5, -0.1, sin(door.time * 0.33 + seed * 60.0));
        let bow = f32(shape.b.z) / 255.0 * (1.25 * grazes + 0.06 * sin(HERD_ROUND * r.steps * 2.0) * r.moves + 0.05 * grazes * sin(door.time * 9.0 + seed * 20.0));
        p = vec3<f32>(p.x, bowed(p.yz, shape.q, bow));
        n = vec3<f32>(n.x, bowed(n.yz, vec2<f32>(0.0), bow));
    }
    p.y += abs(sin(HERD_ROUND * r.steps)) * swing * 0.05;
    let at = herd_place(s, r, p, 0.0);
    out.place = door_place(at.xy);
    out.place.z = at.z;
    out.screen = at.xy;
    out.n = vec4<f32>(herd_faces(r.way, n), shape.n.w);
    out.c = as_light(shape.c.rgb) * as_light(s.tint.rgb * 2.0);
    out.own = vec4<f32>(shape.p, 0.0);
    out.lamp = lamplight(r.at);
    return out;
}

@fragment
fn fs(v: Out) -> @location(0) vec4<f32> {
    let k = door_cover(v.screen);
    if (v.own.w > 0.5) { return vec4<f32>(0.0, 0.0, 0.0, 0.42 * (1.0 - smoothstep(0.3, 1.0, length(v.own.xz)))) * k; }
    let n = normalize(v.n.xyz);
    // Its wool is in locks.
    let curl = sin(v.own.x * 46.0 + sin(v.own.z * 31.0) * 1.6) * sin(v.own.z * 43.0 + sin(v.own.y * 37.0) * 1.6);
    let own = v.c * (1.0 + 0.16 * curl * (1.0 - smoothstep(0.01, 0.05, length(fwidth(v.own.xyz)))));
    let face = max(dot(n, to_sun()) * 0.85 + 0.15, 0.0);
    let light = own * (numbers.sun.rgb * face + numbers.sky.rgb * (0.5 + 0.5 * n.z) * v.n.w * 1.15 + numbers.ground.rgb * (0.35 + 0.65 * (1.0 - n.z)) + v.lamp * 0.8);
    return vec4<f32>(as_seen(light), 1.0) * k;
}
