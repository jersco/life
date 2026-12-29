// What grows, as a shape: how large it is from so far off, which way round it stands, how the wind and the axe take it.
// `kind` is the first of a record's last four: 2 it stands for those beside it from afar, 3 it is not there from afar,
// 4 it always stays; under 2 nothing grows.

const TOPPLE: f32 = 1.05;  // seconds a felled one takes to the ground
const LIES: f32 = 1.55;    // when it begins to go into it
const SUNK: f32 = 2.10;    // and when it is gone

// By the eye of this very frame, so that a zoom takes them along: `LEFT_OUT` in land.blood.
fn grown_to(kind: f32, far: f32) -> f32 {
    if (kind < 1.5 || kind > 3.5 || far <= 0.0) { return 1.0; }
    let nearby = clamp((door.zoom / far - 0.40) / 0.10, 0.0, 1.0);
    return select(nearby, 1.25 - 0.25 * nearby, kind < 2.5);
}

// Each is turned its own way, by where it stands, so that a few shapes make a wood.
fn turned_by(place: vec2<f32>) -> vec2<f32> {
    let a = fract(sin(dot(place, vec2<f32>(0.129898, 0.78233))) * 43758.5453) * 6.2831853;
    return vec2<f32>(cos(a), sin(a));
}
fn turned_so(p: vec3<f32>, by: vec2<f32>) -> vec3<f32> { return vec3<f32>(p.x * by.x + p.z * by.y, p.y, p.z * by.x - p.x * by.y); }

// All of it leans with the wind, the more the higher, and its leaves tremble. A `blade` of grass bows to gusts that run over the
// meadow one after another, and comes up again. `p` in tiles, y up.
fn in_wind(p: vec3<f32>, place: vec2<f32>, leaf: bool, blade: bool) -> vec3<f32> {
    if (door.time <= 0.0) { return p; }
    let high = max(p.y, 0.0);
    if (blade) {
        let at = place.x + 2.0 * place.y;
        let gust = 0.55 + 0.45 * sin(door.time * 0.9 - at * 0.012);
        let bow = min(high * high * 1.6, high * 0.6) * (0.35 * gust + 0.16 * sin(door.time * 2.3 - at * 0.045 + p.x * 4.0) + 0.05 * sin(door.time * 6.1 + p.z * 21.0 + place.x));
        return p + vec3<f32>(bow, -0.35 * bow * bow / max(high, 0.02), -bow * 0.6);
    }
    let lean = high * high * (0.0085 * sin(door.time * 1.3 + place.x * 0.021 + place.y * 0.013) + 0.0045 * sin(door.time * 3.1 + place.x * 0.11));
    var q = p + vec3<f32>(lean, 0.0, -lean * 0.6);
    if (leaf) { q.y += 0.010 * sin(door.time * 4.1 + p.x * 9.0 + p.z * 13.0 + place.x) * min(high, 1.0); }
    return q;
}

// How far over a felled one is, `age` seconds after the last blow: slowly, then all at once, and once up from the ground.
fn felled_by(age: f32) -> f32 {
    let t = clamp(age / TOPPLE, 0.0, 1.0);
    let after = clamp((age - TOPPLE) / 0.26, 0.0, 1.0);
    return 1.47 * t * t * t - 0.09 * sin(3.1415927 * after) * (1.0 - after);
}
// Turned about its foot toward `way` over the ground.
fn toppled(p: vec3<f32>, way: vec2<f32>, by: f32) -> vec3<f32> {
    let along = p.x * way.x + p.z * way.y;
    let more = along * cos(by) + p.y * sin(by) - along;
    return vec3<f32>(p.x + way.x * more, p.y * cos(by) - along * sin(by), p.z + way.y * more);
}
fn sunk_by(age: f32) -> f32 { let t = clamp((age - LIES) / (SUNK - LIES), 0.0, 1.0); return t * t * 0.9; }

// What a leaf shows: `bright` is its own mark over 255, `grain` how light its stuff is there against the whole of it.
fn leaf_tone(tint: vec3<f32>, bright: f32, grain: f32) -> vec3<f32> {
    let k = bright * 1.45;
    // The light ones are yellower, the dark ones cooler.
    return tint * k * mix(vec3<f32>(0.86, 0.96, 1.16), vec3<f32>(1.12, 1.04, 0.86), clamp(bright * 1.25, 0.0, 1.0)) * mix(1.0, grain, 0.85);
}

// Snow that lies on what stands, by how much lies on the plain: on whatever looks up under an open sky, thinner where it is
// steep, and broken by its own roughness (`rough`, 0 to 1). It needs the numbers of a land.
fn snowed(own: vec3<f32>, up: f32, open: f32, rough: f32) -> vec3<f32> {
    let much = smoothstep(0.10, 0.70, numbers.hour.how.y);
    if (much <= 0.0) { return own; }
    let lies = smoothstep(0.34, 0.66, up + (rough - 0.5) * 0.42) * smoothstep(0.30, 0.75, open) * much;
    return mix(own, vec3<f32>(0.36, 0.39, 0.445) * (0.88 + 0.24 * rough), lies * 0.94);
}
