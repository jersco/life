// Where one of a herd is.
// It needs the light (light.part.wgsl) and the numbers of a crowd (README.md). A herd's record:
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
    // A little nearer than the ground it stands on, which is painted after it.
    return vec3<f32>(on_screen(g.xy) - vec2<f32>(0.0, high * door.zoom), how_deep(g.xy, high + 0.3));
}
