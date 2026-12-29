// Light that is thrown, laid and raised. Each is drawn on a plate before the eye, but what is on it is worked out in space
// (spells.part.wgsl), along the ray that goes through every point of it, so that it is right from every side. One record goes
// through its whole life by the clock, and begins again if it is to.
struct Flare {
    @location(0) at: vec4<f32>,   // where in the world, how far lifted; what it is: 0 a bolt, 1 a dome, 2 a circle, 3 wisps, 5 a sweep, 6 a shock, 7 a spray, 8 fury, 9 embers, 10 an arrow, 11 a pool, 12 a puff, 13 a drop
    @location(1) to: vec4<f32>,   // where a bolt strikes or a spray goes, how far lifted (a sweep: the angle it begins at, how far round it goes, how
                                  // much of the depth of its plane is seen); how large it is in points
    @location(2) when: vec4<f32>, // from when on, after how long again (0: never), how long it lasts, which it is
    @location(3) tint: vec4<f32>, // its colour; how far off a bolt may strike (a sweep: how its plane is rolled)
}

struct Numbers {
    sun: vec4<f32>,
    sky: vec4<f32>,
    ground: vec4<f32>,
    haze: vec4<f32>,
    how: vec4<f32>,
    mood: vec4<f32>,  // how the hour is felt (`Sky.mood`)
    dark: vec4<f32>,  // z, w: how dark it is 0 to 1, how many lamps
    lamps: array<vec4<f32>, 40>,
    stands: array<vec4<f32>, 24>,
    hides: array<vec4<f32>, 10>,
    carried: array<vec4<f32>, 8>,  // of the first lamps, how they go in a second, from when and for how long
    grid: vec4<f32>,  // the patches of land that `near` is for: where the first begins, and how many there are to a point
    near: array<vec4<f32>, 144>,  // for each of 12 by 12 patches the lamps that reach it, four to a number
}
@group(0) @binding(3) var<uniform> numbers: Numbers;

#include "light.part.wgsl"
fn lamps_now() -> vec2<f32> { return numbers.dark.zw; }
#include "lamps.part.wgsl"
@group(0) @binding(4) var drift_block: texture_2d_array<f32>;
@group(0) @binding(5) var signs: texture_2d_array<f32>; // eight squares of what is drawn on the ground (scripts/signs.mjs), each point's root
#include "drift.part.wgsl"
#include "blaze.part.wgsl"
#include "spells.part.wgsl"
const STEPS: i32 = 16;
// The `n`th square, at `g` from -1 to 1.
fn sign_square(n: f32, g: vec2<f32>) -> vec3<f32> {
    if (any(abs(g) > vec2<f32>(0.995))) { return vec3<f32>(0.0); }
    let part = vec2<f32>(0.25, 0.5);
    let uv = (vec2<f32>(n - floor(n / 4.0) * 4.0, floor(n / 4.0)) + g * 0.5 + 0.5) * part;
    let c = textureSampleLevel(signs, door_round, uv, 0, clamp(level_of(textureDimensions(signs), dpdx(g) * 0.5 * part, dpdy(g) * 0.5 * part) - 0.3, 0.0, 4.0)).rgb;
    return c * c;
}
fn turned(g: vec2<f32>, a: f32) -> vec2<f32> { return vec2<f32>(g.x * cos(a) - g.y * sin(a), g.x * sin(a) + g.y * cos(a)); }

struct Varying {
    @builtin(position) position: vec4<f32>,
    @location(0) at: vec2<f32>,  // on the plate, in its own sizes
    @location(1) @interpolate(flat) how: vec4<f32>,  // what it is (4: a bolt that has struck), how far through its life, which it is, how strong
    @location(2) @interpolate(flat) tint: vec3<f32>,
    @location(3) on: vec2<f32>,  // on the screen
    @location(4) @interpolate(flat) more: vec4<f32>, // a sweep's four numbers; the way a spray goes
}

const BURST: f32 = 0.70; // how long a bolt burns where it struck, in seconds
const LOW: f32 = 0.5;     // how much of the depth of the ground is seen
const TALL: f32 = 0.8660254;

fn dice(i: vec2<f32>) -> f32 {
    let p = fract(i * vec2<f32>(0.1031, 0.1030));
    let q = p + dot(p, p.yx + 33.33);
    return fract((q.x + q.y) * q.x * 7.13);
}
fn soft(p: vec2<f32>) -> f32 {
    let i = floor(p);
    let f = p - i;
    let u = f * f * (3.0 - 2.0 * f);
    return mix(mix(dice(i), dice(i + vec2<f32>(1.0, 0.0)), u.x), mix(dice(i + vec2<f32>(0.0, 1.0)), dice(i + vec2<f32>(1.0, 1.0)), u.x), u.y);
}

@vertex
fn vs(flare: Flare, @builtin(vertex_index) i: u32) -> Varying {
    var out: Varying;
    let every = flare.when.y;
    // The clock of shaders is within the hour.
    var gone = door.time - flare.when.x;
    if (every <= 0.0 && gone < -1800.0) { gone += 3600.0; }
    var turn = 0.0;
    if (every > 0.0) { turn = floor(gone / every); gone -= turn * every; }
    let kind = i32(flare.at.w + 0.5);
    let whole = flare.when.z + select(select(0.0, BURST, kind == 0), flare.tint.w, kind == 10);
    if (gone < 0.0 || gone > whole) { out.position = nowhere(); return out; }
    let corner = vec2<f32>(f32(i == 1u || i == 3u || i == 4u), f32(i == 2u || i == 4u || i == 5u)) * 2.0 - 1.0;
    let size = flare.to.w;
    var spot = flare.at.xyz;
    var p = corner;
    var ahead = vec2<f32>(1.0, 0.0);
    var how = vec4<f32>(f32(kind), gone / flare.when.z, flare.when.w + turn * 0.37, 1.0);
    var reach = size;
    var place_ = vec2<f32>(0.0);  // how far off its foot it is, in its own sizes, up counted up
    var more = vec4<f32>(0.0);
    if (kind == 0) {
        let off = (vec2<f32>(dice(vec2<f32>(turn + 3.0, flare.when.w * 91.0)), dice(vec2<f32>(turn + 11.0, flare.when.w * 57.0))) - 0.5) * 2.0 * flare.tint.w;
        let end = flare.to.xyz + vec3<f32>(off.x, off.y * 0.5, 0.0);
        if (gone < flare.when.z) {
            let t = gone / flare.when.z;
            let far = distance(flare.at.xy * vec2<f32>(1.0, 2.0), end.xy * vec2<f32>(1.0, 2.0));
            let arc = far * 0.16;
            spot = mix(flare.at.xyz, end, t) + vec3<f32>(0.0, 0.0, arc * 4.0 * t * (1.0 - t));
            let u = t + 0.02;
            let next = mix(flare.at.xyz, end, u) + vec3<f32>(0.0, 0.0, arc * 4.0 * u * (1.0 - u));
            let way = (on_screen(next.xy) - on_screen(spot.xy)) - vec2<f32>(0.0, (next.z - spot.z) * door.zoom);
            ahead = way / max(length(way), 0.0001);
            // Its tail is as long as four of it, and no longer than it has come.
            p = vec2<f32>(corner.x * 3.0 - 2.0, corner.y);
            how.y = t;
        } else {
            spot = end;
            how.x = 4.0;
            how.y = (gone - flare.when.z) / BURST;
            reach = size * 3.4;
        }
    } else if (kind == 10) {
        // Up and over, and where it comes down it stays as it came.
        let t = min(gone / flare.when.z, 1.0);
        let end = flare.to.xyz;
        let arc = distance(flare.at.xy * vec2<f32>(1.0, 2.0), end.xy * vec2<f32>(1.0, 2.0)) * 0.13;
        spot = mix(flare.at.xyz, end, t) + vec3<f32>(0.0, 0.0, arc * 4.0 * t * (1.0 - t));
        let u = min(t, 0.98) + 0.02;
        let from_ = mix(flare.at.xyz, end, u - 0.02) + vec3<f32>(0.0, 0.0, arc * 4.0 * (u - 0.02) * (1.02 - u));
        let next = mix(flare.at.xyz, end, u) + vec3<f32>(0.0, 0.0, arc * 4.0 * u * (1.0 - u));
        let way = (on_screen(next.xy) - on_screen(from_.xy)) - vec2<f32>(0.0, (next.z - from_.z) * door.zoom);
        ahead = way / max(length(way), 0.0001);
        // Its head is at the place, what is behind that follows; it is never drawn thinner than can be seen.
        let thick = max(0.055, 0.8 / max(size * door.zoom, 0.1));
        p = vec2<f32>(corner.x * 0.55 - 0.45, corner.y * thick);
        how.y = t;
        more = vec4<f32>(thick, select(0.0, clamp((gone - flare.when.z) / max(flare.tint.w, 0.01), 0.0, 1.0), t >= 1.0), 0.0, 0.0);
    } else if (kind == 17) {
        // As long as it is seen from here, and never thinner than can be seen.
        let back = (on_screen(flare.to.xy) - on_screen(spot.xy)) - vec2<f32>(0.0, (flare.to.z - spot.z) * door.zoom);
        let long = length(back);
        ahead = select(vec2<f32>(1.0, 0.0), 0.0 - back / max(long, 0.0001), long > 0.0001);
        let thick = max(0.055, 0.8 / max(size * door.zoom, 0.1));
        p = vec2<f32>(mix(-1.0 - flare.tint.w, 0.12, corner.x * 0.5 + 0.5), corner.y * thick);
        more = vec4<f32>(thick, max(long / max(size * door.zoom, 0.001), 0.10), flare.tint.w, 0.0);
    } else if (kind == 18) {
        let back = (on_screen(flare.to.xy) - on_screen(spot.xy)) - vec2<f32>(0.0, (flare.to.z - spot.z) * door.zoom);
        ahead = 0.0 - back / max(length(back), 0.0001);
        p = vec2<f32>(corner.x * 3.0 - 2.0, corner.y);
        how.x = 0.0;
        how.y = flare.tint.w;
    } else if (kind == 11) {
        // Longer the way it was thrown.
        let way = on_screen(flare.to.xy) - on_screen(spot.xy);
        let long = length(way);
        let to = select(vec2<f32>(1.0, 0.0), vec2<f32>(way.x, way.y / LOW) / max(length(vec2<f32>(way.x, way.y / LOW)), 0.0001), long > 0.0001);
        more = vec4<f32>(to, max(flare.tint.w, 1.0), smoothstep(0.0, 1.0, sqrt(clamp(gone / max(flare.to.z, 0.02), 0.0, 1.0))));
        p = corner * vec2<f32>(1.0, 0.55) * max(flare.tint.w, 1.0);
    } else if (kind == 12) {
        let u = 1.0 - (1.0 - how.y) * (1.0 - how.y);
        spot = mix(flare.at.xyz, flare.to.xyz, u);
        reach = size * (0.45 + 0.55 * u);
    } else if (kind == 14) {
        p = corner * vec2<f32>(1.06, 1.0) + vec2<f32>(0.0, 0.46);
    } else if (kind == 16) {
        p = vec2<f32>(corner.x * 1.15, corner.y * 1.1 + 0.75);
    } else if (kind == 15) {
        p = corner * vec2<f32>(1.0, LOW);
    } else if (kind == 13) {
        // From where it is back to where it was, never thinner than can be seen.
        let back = (on_screen(flare.to.xy) - on_screen(spot.xy)) - vec2<f32>(0.0, (flare.to.z - spot.z) * door.zoom);
        let long = length(back);
        ahead = select(vec2<f32>(1.0, 0.0), 0.0 - back / max(long, 0.0001), long > 0.0001);
        reach = max(size, 0.55 / max(door.zoom, 0.1));
        let tail = min(long / door.zoom / reach, 9.0);
        more = vec4<f32>(tail, flare.tint.w, 0.0, 0.0);
        p = vec2<f32>(mix(-1.0 - tail, 1.0, corner.x * 0.5 + 0.5), corner.y);
    } else if (kind == 1) {
        p = corner * vec2<f32>(1.08, 0.80) + vec2<f32>(0.0, 0.27);
    } else if (kind == 2 || kind == 22) {
        // It turns with the ground.
        let east = on_screen(spot.xy + vec2<f32>(10.0, 0.0)) - on_screen(spot.xy);
        more = vec4<f32>(atan2(east.y / LOW, east.x), flare.tint.w, 0.0, 0.0);
        p = corner * vec2<f32>(1.04, 0.52);
    } else if (kind == 19) {
        // Slow out of the ground, and on.
        let u = how.y * how.y * (3.0 - 2.0 * how.y);
        spot = mix(flare.at.xyz, flare.to.xyz, u);
        let over = laid(flare.to.xy) - laid(flare.at.xy);
        more = vec4<f32>(select(vec2<f32>(0.7, 0.7), over / max(length(over), 0.001), length(over) > 0.001), 0.0, 0.0);
        p = corner * vec2<f32>(1.25, 1.05) + vec2<f32>(0.0, 0.95);
    } else if (kind == 20 || kind == 24) {
        p = corner * select(vec2<f32>(1.0, 1.0), vec2<f32>(1.0, 0.26), kind == 24);
        if (kind == 24) { reach = max(size, 7.0 / max(door.zoom, 0.1)); more = vec4<f32>(flare.to.xy, flare.to.z, flare.tint.w); }
    } else if (kind == 21) {
        // From one place to the other, as wide as it is long.
        let a = on_screen(flare.at.xy) - vec2<f32>(0.0, flare.at.z * door.zoom);
        let b = on_screen(flare.to.xy) - vec2<f32>(0.0, flare.to.z * door.zoom);
        let long = max(length(b - a), 0.001);
        ahead = (b - a) / long;
        reach = long * 0.5 / door.zoom;
        spot = mix(flare.at.xyz, flare.to.xyz, 0.5);
        p = corner * vec2<f32>(1.04, 0.34);
        // To two sides of its line in space it is jagged: how much of each is seen across the line from here.
        let rise = max(sqrt(1.0 - eye_slant() * eye_slant()), 0.1);
        let line = normalize(vec3<f32>(laid(flare.to.xy) - laid(flare.at.xy), (flare.to.z - flare.at.z) / rise) + vec3<f32>(0.0, 0.0, 0.0001));
        let one = normalize(cross(line, select(vec3<f32>(0.0, 0.0, 1.0), vec3<f32>(1.0, 0.0, 0.0), abs(line.z) > 0.9)));
        let a1 = before_eye(one, eye_side(), eye_slant());
        let a2 = before_eye(cross(line, one), eye_side(), eye_slant());
        more = vec4<f32>(reach, flare.tint.w, dot(vec2<f32>(a1.x, -a1.y), vec2<f32>(-ahead.y, ahead.x)), dot(vec2<f32>(a2.x, -a2.y), vec2<f32>(-ahead.y, ahead.x)));
    } else if (kind == 23) {
        p = corner * vec2<f32>(1.0, 0.92) + vec2<f32>(0.0, 0.42);
    } else if (kind == 5) {
        // Its angle is one on the ground, so it goes round with the camera.
        let far = spot.xy + vec2<f32>(cos(flare.to.x), sin(flare.to.x) * LOW) * 10.0;
        let way = on_screen(far) - on_screen(spot.xy);
        more = vec4<f32>(atan2(way.y / LOW, way.x), flare.to.y, flare.to.z, flare.tint.w);
        p = corner * 1.06;
    } else if (kind == 6) {
        p = corner * vec2<f32>(1.05, 0.85) + vec2<f32>(0.0, 0.30);
    } else if (kind == 7) {
        let way = laid(flare.to.xy) - laid(spot.xy);
        more = vec4<f32>(way / max(length(way), 0.001), 0.0, 0.0);
        p = corner * vec2<f32>(1.1, 1.0);
    } else if (kind == 8) {
        p = corner * vec2<f32>(0.72, 0.78) + vec2<f32>(0.0, 0.50);
    } else if (kind == 9) {
        // One ember that a fire lets go, the `to.x`th: it rises, sways, is carried off by the wind and dies. Each has its own
        // small plate, for most of the air over a fire is empty.
        let k = flare.to.x;
        let own = k * 2.39996 + flare.when.w * 11.0;
        let run = door.time * (0.16 + 0.10 * dice(vec2<f32>(k, 3.0))) + k * 0.381;
        let life_ = fract(run);
        let turn_ = dice(vec2<f32>(floor(run), k + 9.0));
        let over = vec2<f32>(cos(own * 2.0), sin(own * 2.0)) * (0.04 + 0.12 * turn_) + vec2<f32>(sin(own + life_ * 7.0), cos(own + life_ * 6.0)) * 0.07 * (0.3 + life_) + BLOWS * life_ * life_ * 0.42;
        let s = before_eye(vec3<f32>(over, life_ * (0.85 + 0.45 * turn_)), eye_side(), eye_slant()).xy;
        let dot_ = clamp(0.9 / max(size * door.zoom * door.scale, 1.0), 0.0055, 0.0145);  // no bigger than need be to be seen
        how.w = (1.0 - life_ * life_) * smoothstep(0.0, 0.08, life_) * (0.6 + 0.4 * sin(door.time * 11.0 + own * 3.0));
        p = corner;
        place_ = s;
        reach = size * dot_ * 3.4;
    } else {
        p = corner * 1.025 + vec2<f32>(0.0, 0.80);
        reach = size / 1.75;
    }
    if (kind == 0 || how.x == 4.0 || kind == 12 || kind == 14 || kind == 16 || kind == 18 || kind == 8 || kind == 19 || kind == 20) {
        // Into how many steps its ray is cut, by how large it is seen.
        more.w = clamp(4.0 + reach * door.zoom * door.scale * 0.045, select(4.0, 8.0, kind == 16), 14.0);
    }
    if (kind == 21) { how.w = 1.0 / max(reach * door.zoom * door.scale, 1.0); }
    out.more = more;
    if (kind == 23) { how.w = flare.when.z; }
    if (kind == 24) { how.w = reach * door.zoom * door.scale; }
    // What is there for good is in the middle of its life, and comes in at once.
    if (flare.when.z > 600.0) { how.y = 0.5; }
    let foot = on_screen(spot.xy) - vec2<f32>(0.0, spot.z * door.zoom);
    if (beside(foot, max(reach, size * 0.4) * 5.0)) { out.position = nowhere(); return out; }
    var q = vec2<f32>(p.x, -p.y);
    if (kind == 10 || kind == 13 || kind == 17 || kind == 18 || kind == 21 || kind == 0 && how.x < 1.0) { q = ahead * p.x * select(1.0, more.y, kind == 17) + vec2<f32>(-ahead.y, ahead.x) * p.y; }
    out.at = p;
    out.how = how;
    out.tint = flare.tint.rgb;
    // Dust is lit by the fires near it.
    if (kind == 12) { out.more = vec4<f32>(lamps_at_corner(spot.xy, 0.0, vec3<f32>(0.0, 0.0, 1.0)), more.w); }
    out.on = foot + (q * reach + vec2<f32>(place_.x, -place_.y) * size) * door.zoom;
    out.position = door_place(out.on);
    // What stands about it is in the light, not before it.
    let before = select(select(select(10.0, size * 0.9, kind == 1), size * 0.25, kind == 14 || kind == 23), 400.0, kind == 24);
    out.position.z = clamp(how_deep(spot.xy, spot.z) - before / how_far(), 0.001, 0.999);
    if (kind == 2 || kind == 6 || kind == 11 || kind == 15 || kind == 22) {
        // They lie on the ground: each of their corners is as deep as the ground is there.
        out.position.z = clamp(how_deep(spot.xy, spot.z) - (q.y * reach + 1.5 + reach * 0.15) / how_far(), 0.001, 0.999);
    }
    if (kind == 14 || kind == 16 || kind == 23 || kind == 8 || kind == 19 || kind == 3 || how.x == 4.0) {
        // Of what stands on the ground, what is under its foot on the screen is nearer than that.
        out.position.z = clamp(out.position.z - max(q.y, 0.0) * reach / how_far(), 0.001, 0.999);
    }
    return out;
}

// From its own colour to white, the hotter it is.
fn glowing(tint: vec3<f32>, much: f32) -> vec3<f32> {
    return mix(tint * min(much * 1.5, 1.0), vec3<f32>(1.0, 0.98, 0.94), smoothstep(0.62, 1.25, much));
}

// A circle drawn at `r` that is `thin`.
fn line_(x: f32, r: f32, thin: f32) -> f32 { return exp(-(x - r) * (x - r) / (thin * thin)); }

// Lines of six sided cells, 1 on a line.
fn cells(p: vec2<f32>) -> f32 {
    let s = vec2<f32>(1.0, 1.7320508);
    let a = (fract(p / s) - 0.5) * s;
    let b = (fract(p / s + 0.5) - 0.5) * s;
    let g = select(b, a, dot(a, a) < dot(b, b));
    let q = abs(g);
    let d = 0.5 - max(dot(q, vec2<f32>(0.5, 0.8660254)), q.x);
    return exp(-d * d * 420.0);
}

@fragment
fn fs(v: Varying) -> @location(0) vec4<f32> {
    let p = v.at;
    let kind = i32(v.how.x + 0.5);
    let t = v.how.y;
    let seed = v.how.z;
    let clock = door.time;
    // By day light needs more to be seen, and takes a little of what is behind it.
    let night = numbers.sky.w;
    var much = 0.0;
    var solid_ = 0.0;
    let slant = eye_slant();
    let up_ = sqrt(1.0 - slant * slant);
    let side_ = eye_side();
    let first = 0.3 + 0.4 * fract(52.9829189 * fract(dot(v.position.xy, vec2<f32>(0.06711056, 0.00583715))));
    if (kind == 0 && v.tint.r > v.tint.b * 3.0) {
        // A thing that burns: its flames blow back from it.
        let grown = smoothstep(0.0, 0.10, t);
        let fire = through_comet(p, clock + seed * 17.0, seed, 5.0, v.more.w, first, v.tint, false) * grown;
        let halo = pow(max(1.0 - length(p) * 0.9, 0.0), 2.0) * mix(0.25, 0.55, night) * grown;
        return vec4<f32>(min(fire.rgb + vec3<f32>(1.0, 0.42, 0.12) * halo, vec3<f32>(1.0)), fire.a) * door_cover(v.on);
    }
    if (kind == 0) {
        // The head of it, and a tail that is torn by the air.
        let back = max(-p.x, 0.0) / 5.0;
        let grown = smoothstep(0.0, 0.12, t);
        let rag = soft(vec2<f32>(p.x * 1.6 + clock * 9.0, p.y * 3.2 + seed * 9.0)) - 0.5;
        let wide = 0.62 * pow(max(1.0 - back, 0.0), 0.8) * (0.6 + 0.4 * grown);
        let y = p.y + rag * 0.9 * back;
        let tail = exp(-y * y / max(wide * wide * 0.32, 0.0004)) * (1.0 - smoothstep(0.35, 1.0, back)) * (0.75 + 0.9 * rag * back);
        let r = length(p);
        much = tail * 0.85 * step(p.x, 0.2) + exp(-r * r * 9.0) * 1.5 + 0.22 * max(1.0 - r, 0.0);
        solid_ = tail * 0.5;
        // Sparks that stay behind.
        for (var k = 0; k < 5; k++) {
            let own = f32(k) * 1.9 + seed * 7.0;
            let fall = fract(clock * 2.3 + own);
            let s = vec2<f32>(-0.4 - fall * 4.0, (dice(vec2<f32>(own, floor(clock * 2.3 + own))) - 0.5) * 1.5 * (0.3 + fall));
            much += smoothstep(0.10, 0.02, length(p - s)) * (1.0 - fall);
        }
        much *= grown;
    } else if (kind == 4) {
        // It tears open where it struck: a small burst, of fire or of its own light.
        let spell = !(v.tint.r > v.tint.b * 3.0);
        let c = through_burst(p.x, (p.y + 0.22) / up_, t * 0.95, seed, v.more.w, first, side_, slant, v.tint, spell) * (1.0 - smoothstep(0.55, 1.0, t));
        let r = length(p);
        let halo = pow(max(1.0 - r, 0.0), 2.0) * (1.0 - t) * mix(0.25, 0.55, night);
        return vec4<f32>(min(c.rgb + v.tint * halo, vec3<f32>(1.0)), c.a) * door_cover(v.on);
    } else if (kind == 1) {
        // The half of a ball that stands on the ground: where the look goes in, and where it goes out.
        let rr = dot(p, p);
        let grown = smoothstep(0.0, 0.06, t) * (1.0 - smoothstep(0.90, 1.0, t));
        // It flares up when it is raised, and is hardly there after but where it is struck: who is under it must be seen.
        let calm = mix(1.0, 0.30, smoothstep(0.05, 0.22, t));
        if (rr < 1.0) {
            let k = sqrt(1.0 - rr);
            for (var side = 0; side < 2; side++) {
                let e = select(k, -k, side == 1);
                let n = vec3<f32>(p.x, -LOW * p.y + TALL * e, TALL * p.y + LOW * e);
                if (n.z < 0.0) { continue; }
                let strength = select(1.0, 0.35, side == 1);
                let ball = vec2<f32>(atan2(n.x, n.y + 0.001), n.z) * vec2<f32>(3.2, 4.4);
                let shine = 0.5 + 0.5 * sin(n.z * 9.0 - clock * 2.4 + seed * 6.0);
                let edge = pow(1.0 - abs(e), 3.0);
                // Where something strikes it, it rings.
                let hit = floor(clock * 1.7 + seed * 5.0);
                let since = fract(clock * 1.7 + seed * 5.0);
                let spot = normalize(vec3<f32>(dice(vec2<f32>(hit, 3.0)) - 0.5, 0.5, 0.25 + 0.6 * dice(vec2<f32>(hit, 7.0))));
                let away = distance(n, spot);
                let wave = line_(away, since * 0.9, 0.07) * (1.0 - since);
                // Two bands of writing go round it against each other.
                let turn = atan2(n.x, n.y + 0.001);
                var writ = 0.0;
                for (var band = 0; band < 2; band++) {
                    let up = (n.z - select(0.30, 0.66, band == 1)) / 0.13;
                    if (abs(up) > 1.0) { continue; }
                    let at = turn * select(1.0, -0.62, band == 1) + clock * select(0.22, 0.30, band == 1) + seed * 6.0;
                    let c = textureSampleLevel(signs, door_round, (vec2<f32>(2.0, 0.0) + vec2<f32>(cos(at), sin(at)) * (0.845 + up * 0.095) * 0.5 / 1.02 + 0.5) * vec2<f32>(0.25, 0.5), 0, 1.0).r;
                    writ += c * c;
                }
                much += strength * (edge * 0.75 * calm + writ * (0.30 + 0.70 * calm) * (0.6 + 0.4 * shine) + cells(ball * 1.5) * 0.9 * wave + wave * 0.35 + 0.05 * calm * calm);
                // The rim on the ground.
                much += strength * exp(-n.z * n.z * 260.0) * 0.55 * calm;
            }
        }
        much *= grown;
    } else if (kind == 2) {
        // Laid on the ground: its rings turn against each other about the sign in the middle, and it writes itself round.
        let g = vec2<f32>(p.x, p.y / LOW);
        let r = length(g);
        let a = atan2(g.y, g.x);
        let grown = smoothstep(0.0, 0.16, t);
        let ends = 1.0 - smoothstep(0.80, 1.0, t);
        let base = v.more.x + seed * 6.2831853;
        let which = floor(v.more.y + 0.5);
        let round = turned(g, base + clock * 0.32);
        let outer = sign_square(which, round).r * smoothstep(0.0, 0.08, grown * 1.1 - fract(atan2(round.y, round.x) / 6.2831853 + 0.5));
        let star = sign_square(which, turned(g, base - clock * 0.21) / mix(0.35, 1.0, grown)).g * grown;
        let sign_ = sign_square(which, turned(g, v.more.x)).b * smoothstep(0.35, 1.0, grown);
        let beat = 0.78 + 0.22 * sin(clock * 3.4 + seed * 9.0);
        much = (outer + star * 0.85 + sign_ * 1.1 * beat) * 1.05;
        // The ground under it shines, and what falls away goes from the rim inward.
        much += (0.10 * smoothstep(1.0, 0.75, r) + 0.24 * pow(max(1.0 - r, 0.0), 2.0)) * grown * beat;
        much *= ends * smoothstep(-0.05, 0.15, r + 0.02 + ends * 1.2 - 0.6 * (1.0 - ends)) ;
    } else if (kind == 5) {
        // The way an edge has gone through the air: bright where it is, thinner and darker the longer ago it was there.
        let c = cos(v.more.w);
        let s = sin(v.more.w);
        let q = vec2<f32>(p.x * c + p.y * s, p.y * c - p.x * s);
        let g = vec2<f32>(q.x, -q.y / max(v.more.z, 0.05));
        let r = length(g);
        let far = abs(v.more.y);
        let on = smoothstep(0.0, 0.55, t);
        let head = v.more.x + v.more.y * on;
        let behind = fract((head - atan2(g.y, g.x)) * sign(v.more.y) / 6.2831853) * 6.2831853;
        let come = min(far * on, 2.6);
        let k = clamp(behind / max(come, 0.001), 0.0, 1.0);
        let within_ = step(behind, come);
        let thin = pow(1.0 - k, 1.4);
        let rag = soft(vec2<f32>(behind * 3.0 + seed * 9.0, r * 14.0));
        let band = smoothstep(1.0 - 0.52 * thin - 0.02, 0.97, r) * (1.0 - smoothstep(0.97, 1.01, r));
        let edge = line_(r, 0.96, 0.02 + 0.03 * thin) * thin;
        // One of a dull colour is only the air that shimmers.
        let faint = step(max(v.tint.r, max(v.tint.g, v.tint.b)), 0.5);
        much = within_ * (band * band * thin * (0.55 + 0.75 * rag) + edge * mix(1.25, 0.10, faint)) * (1.0 - smoothstep(0.55, 1.0, t)) * mix(1.0, 0.42, faint);
        solid_ = much * 0.35 * (1.0 - faint);
    } else if (kind == 6) {
        // Something heavy has come down: a ring that runs off over the ground, cracks that glow and go out, stones.
        let g = vec2<f32>(p.x, p.y / LOW);
        let r = length(g);
        let a = atan2(g.y, g.x);
        let out_ = 1.0 - pow(1.0 - t, 3.0);
        let low = step(-1.0, p.y);
        much = (line_(r, 0.95 * out_, 0.035 + 0.05 * t) * pow(1.0 - t, 1.3) + 0.5 * pow(max(1.0 - r / max(out_, 0.05), 0.0), 1.5) * pow(1.0 - t, 4.0)) * low;
        let bent = a + (soft(vec2<f32>(r * 7.0, seed * 13.0)) - 0.5) * 0.7;
        let own = floor(bent * 1.4323945 + seed * 5.0);
        let off = abs(fract(bent * 1.4323945 + seed * 5.0) - 0.5) * r;
        let long = (0.45 + 0.45 * dice(vec2<f32>(own, seed * 17.0))) * min(out_ * 1.6, 1.0);
        much += smoothstep(0.035, 0.006, off) * step(r, long) * (1.0 - r / max(long, 0.01) * 0.6) * pow(1.0 - t, 1.6) * 1.1;
        for (var k = 0; k < 8; k++) {
            let turn = f32(k) * 0.7853982 + seed * 9.0;
            let far = 0.35 + 0.5 * dice(vec2<f32>(f32(k), seed * 7.0));
            let up = 0.9 + 0.8 * dice(vec2<f32>(f32(k), seed * 3.0 + 5.0));
            let s = vec2<f32>(cos(turn) * far * t * 1.4, sin(turn) * far * t * 1.4 * LOW + up * t * (1.0 - t) * 1.5);
            let there = smoothstep(0.030, 0.016, length(p - s)) * (1.0 - smoothstep(0.75, 1.0, t));
            solid_ = max(solid_, there * 0.9);
        }
    } else if (kind == 7) {
        // Drops that a blow throws: they are what they are, and do not shine.
        var there = 0.0;
        for (var k = 0; k < 14; k++) {
            let own = vec2<f32>(f32(k) * 1.7, seed * 37.0 + 1.0);
            let speed = 0.45 + 0.95 * dice(own);
            let aside = (dice(own + 7.0) - 0.5) * 1.5;
            let way = vec2<f32>(v.more.x - v.more.y * aside, v.more.y + v.more.x * aside) * speed;
            let rise = 0.75 + 0.5 * dice(own + 3.0);
            let u = t * 0.95;
            let s = before_eye(vec3<f32>(way * u, (rise - 2.1 * u) * u), side_, slant).xy;
            let go = normalize(before_eye(vec3<f32>(way, rise - 4.2 * u), side_, slant).xy + vec2<f32>(0.0001, 0.0));
            let d = p - s;
            let long = dot(d, go);
            let thick = mix(0.055, 0.018, dice(own + 5.0)) * (1.0 - 0.5 * t);
            there = max(there, smoothstep(1.0, 0.55, length(vec2<f32>(long / 2.2, dot(d, vec2<f32>(-go.y, go.x)))) / thick));
        }
        let mist = pow(max(1.0 - length(p - before_eye(vec3<f32>(v.more.xy, 0.0) * 0.18, side_, slant).xy) / 0.34, 0.0), 1.5) * soft(p * 9.0 + seed) * pow(1.0 - t, 5.0);
        let on = max(there * (1.0 - smoothstep(0.75, 1.0, t)), mist * 1.1);
        if (on <= 0.004) { return vec4<f32>(0.0); }
        return vec4<f32>(v.tint * mix(1.0, 0.42, night) * on, on * 0.95) * door_cover(v.on);
    } else if (kind == 10) {
        // A shaft, a head of iron, and feathers; a pale streak behind it as long as it flies.
        let y = abs(p.y) / v.more.x;
        let shaft = smoothstep(0.55, 0.25, y) * step(-0.92, p.x) * step(p.x, 0.08);
        let feathers = smoothstep(1.0, 0.7, y + smoothstep(-0.72, -0.62, p.x) * 2.0) * step(-0.94, p.x);
        let head_ = smoothstep(0.9, 0.6, y + smoothstep(-0.06, 0.08, p.x)) * step(-0.08, p.x);
        let on = max(max(shaft, feathers * 0.9), head_) * (1.0 - smoothstep(0.8, 1.0, v.more.y)) * smoothstep(0.0, 0.05, t);
        if (on <= 0.004) { return vec4<f32>(0.0); }
        let c = mix(mix(vec3<f32>(0.42, 0.32, 0.20), vec3<f32>(0.58, 0.54, 0.47), feathers), vec3<f32>(0.55, 0.57, 0.60), head_) * mix(1.0, 0.40, night);
        return vec4<f32>(c * on, on) * door_cover(v.on);
    } else if (kind == 17) {
        // As the arrow above, by where it is said to be; the air it has gone through shines a little behind it.
        let y = abs(p.y) / v.more.x;
        let shaft = smoothstep(0.62, 0.28, y) * step(-0.92, p.x) * step(p.x, 0.08);
        let feathers = smoothstep(1.0, 0.7, y + smoothstep(-0.72, -0.62, p.x) * 2.0) * step(-0.97, p.x);
        let head_ = smoothstep(0.9, 0.6, y + smoothstep(-0.06, 0.08, p.x)) * step(-0.08, p.x);
        let on = max(max(shaft, feathers * 0.9), head_) * v.tint.r;
        let behind = clamp((-0.9 - p.x) / max(v.more.z, 0.01), 0.0, 1.0);
        let streak = select(0.0, (1.0 - behind) * (1.0 - behind) * smoothstep(0.8, 0.1, y) * step(p.x, -0.9) * 0.34, v.more.z > 0.01);
        if (on + streak <= 0.004) { return vec4<f32>(0.0); }
        let c = mix(mix(vec3<f32>(0.40, 0.30, 0.19), vec3<f32>(0.66, 0.62, 0.54), feathers), vec3<f32>(0.50, 0.52, 0.55), head_) * mix(1.0, 0.40, night);
        return vec4<f32>(c * on + vec3<f32>(0.74, 0.74, 0.72) * mix(1.0, 0.45, night) * streak * (1.0 - on), min(on + streak * 0.8, 1.0)) * door_cover(v.on);
    } else if (kind == 11) {
        // Wet on the ground: a rim torn by what it lies on, darker the deeper it is, and drops about it.
        let g = vec2<f32>(p.x, -p.y / LOW);
        let along = dot(g, v.more.xy);
        let aside = dot(g, vec2<f32>(-v.more.y, v.more.x));
        let long = v.more.z;
        // Thicker at its far end, as what is thrown comes to lie.
        let q = vec2<f32>(along / long, aside * (1.0 + (long - 1.0) * 0.35 * (1.0 - clamp(along / long, -1.0, 1.0))));
        let r = length(q);
        let a = atan2(q.y, q.x);
        let torn = soft(vec2<f32>(cos(a), sin(a)) * 2.3 + seed * 19.0) * 0.42 + soft(g * 7.0 + seed * 7.0) * 0.22;
        let rim = (0.46 + torn * 0.62) * v.more.w;
        let fine = max(fwidth(r), 0.0001);
        var on = 1.0 - smoothstep(rim - fine - 0.03, rim + fine, r);
        let deep = clamp((rim - r) * 3.4, 0.0, 1.0);
        for (var k = 0; k < 6; k++) {
            let own = vec2<f32>(f32(k) * 3.1, seed * 41.0);
            let turn = dice(own) * 6.2831853;
            let away = (0.62 + 0.34 * dice(own + 5.0)) * v.more.w;
            let s = vec2<f32>(cos(turn), sin(turn)) * away;
            on = max(on, 1.0 - smoothstep(0.75, 1.0, length(q - s) / (0.035 + 0.055 * dice(own + 9.0))));
        }
        on *= 1.0 - smoothstep(0.80, 1.0, t);
        if (on <= 0.004) { return vec4<f32>(0.0); }
        let shine = smoothstep(0.62, 0.80, soft(g * 5.0 + seed * 3.0 + vec2<f32>(0.0, 3.0))) * deep * (1.0 - smoothstep(0.15, 0.6, t));
        let c = (v.tint * mix(1.25, 0.55, deep) + vec3<f32>(0.10, 0.08, 0.08) * shine) * mix(1.0, 0.42, night);
        // What fire has blackened the ground shows through.
        let much_ = on * mix(0.62, 0.90, deep) * select(1.0, 0.62, max(v.tint.r, max(v.tint.g, v.tint.b)) < 0.04);
        return vec4<f32>(c * much_, much_) * door_cover(v.on);
    } else if (kind == 12) {
        let c = through_puff(p, t, seed, v.more.w, first, side_, slant, as_light(v.tint), v.more.xyz);
        return c * smoothstep(0.0, 0.08, t) * pow(1.0 - t, 1.4) * 0.80 * door_cover(v.on);
    } else if (kind == 14) {
        let s = t * 2.9;
        let c = through_burst(p.x, p.y / up_, s, seed, v.more.w, first, side_, slant, v.tint, false);
        // The air glows about what is hot.
        let about = length((p - vec2<f32>(0.0, 0.34)) * vec2<f32>(0.95, 1.0));
        let haze = vec3<f32>(1.0, 0.40, 0.10) * pow(max(1.0 - about, 0.0), 2.0) * exp(-s * 3.2) * smoothstep(0.0, 0.03, s) * mix(0.6, 1.1, night) * (1.0 - c.a * 0.6);
        return vec4<f32>(min(c.rgb + haze, vec3<f32>(1.0)), c.a) * door_cover(v.on);
    } else if (kind == 16) {
        // It catches, burns, and sinks into itself.
        let high = smoothstep(0.0, 0.06, t) * (1.0 - smoothstep(0.55, 1.0, t) * 0.85);
        let broad = 0.75 + 0.55 * fract(seed * 23.7);
        let foot = p.y / up_;
        let wide = wide_at(max(foot, 0.0), broad) + 0.10;
        let half_ = sqrt(max(wide * wide - p.x * p.x, 0.0)) / up_;
        let a = max(0.0 - half_, (foot - 2.1) / slant);
        let b = min(half_, foot / slant);
        var fire = vec4<f32>(0.0);
        if (b > a) { fire = through_fire(Fire(clock * (0.94 + 0.20 * fract(seed * 9.1)) + seed * 17.0, seed * 9.0, broad, high, 0.35 * high, vec2<f32>(0.0)), p.x, foot, a, b, v.more.w, first, side_, slant, v.more.w > 7.0); }
        let glow = pow(max(1.0 - length((p - vec2<f32>(0.0, 0.30)) * vec2<f32>(1.25, 1.1)), 0.0), 2.0) * high * mix(0.10, 0.34, night);
        return vec4<f32>(fire.rgb + vec3<f32>(1.0, 0.40, 0.10) * glow * (1.0 - fire.a), fire.a * 0.88) * (1.0 - smoothstep(0.93, 1.0, t)) * door_cover(v.on);
    } else if (kind == 15) {
        let r = length(vec2<f32>(p.x, p.y / LOW));
        let fall = pow(max(1.0 - r, 0.0), 2.0);
        let glow = fall * pow(1.0 - t, 2.2) * smoothstep(0.0, 0.02, t) * mix(0.55, 1.0, night);
        if (glow <= 0.003) { return vec4<f32>(0.0); }
        return vec4<f32>(v.tint * glow, 0.0) * door_cover(v.on);
    } else if (kind == 13) {
        var on = 0.0;
        var c = v.tint;
        if (v.more.y > 0.5) {
            // A splinter: a corner that turns as it goes, one side in the light.
            let turn = seed * 40.0 + f32(i32(seed * 7.0) % 3) + v.more.x * 0.4;
            let q = vec2<f32>(p.x * cos(turn) - p.y * sin(turn), p.x * sin(turn) + p.y * cos(turn));
            let side = max(abs(q.x) * 0.9 + q.y * 0.35, abs(q.y) * 1.25 - q.x * 0.2);
            on = 1.0 - smoothstep(0.62, 0.80, side);
            c *= select(0.62, 1.15, q.y > q.x * 0.4);
        } else {
            // A head and what it draws after it.
            let back = clamp(-p.x / max(v.more.x, 0.001), 0.0, 1.0);
            let wide = select(1.0, mix(1.0, 0.15, back), p.x < 0.0);
            let d = length(vec2<f32>(max(p.x, 0.0), p.y / wide));
            on = 1.0 - smoothstep(0.55, 1.0, d);
        }
        if (on <= 0.004) { return vec4<f32>(0.0); }
        return vec4<f32>(c * mix(1.0, 0.42, night) * on, on) * door_cover(v.on);
    } else if (kind == 8) {
        // Whoever is in it burns without being burnt: tongues that go up about them, a ring at their feet, sparks.
        let on = smoothstep(0.0, 0.06, t) * (1.0 - smoothstep(0.88, 1.0, t));
        let tongue = through_fury(p.x, p.y / up_, clock, seed, v.more.w, first, side_, slant);
        let r = length(vec2<f32>(p.x, p.y / LOW));
        let beat_ = 0.75 + 0.25 * sin(clock * 9.0 + seed * 6.0);
        much = tongue * 0.80 + line_(r, 0.44, 0.04) * 0.40 * beat_ + 0.10 * max(1.0 - r / 0.62, 0.0) * beat_;
        for (var k = 0; k < 7; k++) {
            let own = f32(k) * 2.39996 + seed * 5.0;
            let life_ = fract(clock * (0.8 + 0.13 * f32(k % 3)) + f32(k) * 0.41);
            let s = before_eye(vec3<f32>(vec2<f32>(sin(own + clock * 1.6), cos(own + clock * 1.6)) * (0.36 - 0.10 * life_), life_ * 1.25), side_, slant).xy;
            much += smoothstep(0.022, 0.004, length((p - s) * vec2<f32>(1.0, 0.5))) * (1.0 - life_) * 1.4;
        }
        much *= on;
    } else if (kind == 9) {
        let r = length(p) * 3.4;
        much = (smoothstep(1.0, 0.35, r) * 2.0 + 0.20 * smoothstep(3.4, 0.0, r)) * v.how.w;
    } else if (kind == 19) {
        // A spirit: it comes up out of the ground, leans the way it flies and goes out like breath.
        let on = smoothstep(0.0, 0.16, t) * (1.0 - smoothstep(0.72, 1.0, t));
        let mist_ = drift(vec3<f32>(p.x * 0.5 + seed, seed, p.y * 0.4 - clock * 0.2));
        much = through_wraith(p.x, p.y / up_, clock, on, seed, v.more.xy, v.more.w, first, side_, slant) * on;
        // Its breath about it.
        much += 0.16 * on * mist_ * pow(max(1.0 - length((p - vec2<f32>(0.0, 0.9)) * vec2<f32>(1.0, 0.9)), 0.0), 1.2);
    } else if (kind == 20) {
        // Light drawn into a ball.
        let on = smoothstep(0.0, 0.25, t) * (1.0 - smoothstep(0.86, 1.0, t));
        let r = length(p);
        much = through_orb(p, clock, seed, min(v.more.w, 8.0)) * on + (exp(-r * r * 60.0) * 1.3 + 0.20 * pow(max(1.0 - r, 0.0), 2.0)) * on;
    } else if (kind == 21) {
        // Lightning: another way at every flicker, and each fainter.
        let run = clock * 19.0 + seed * 31.0;
        much = through_bolt(p, dice(vec2<f32>(floor(run), seed * 17.0 + 2.0)) * 200.0, v.more.zw, v.how.w);
        // The air about it.
        let off = p.y * v.more.x / 9.0;
        much += 0.22 * exp(-off * off) * smoothstep(1.04, 0.90, abs(p.x));
        much *= (1.0 - t) * (0.65 + 0.35 * fract(run * 0.5 + 0.3)) * v.more.y * smoothstep(0.0, 0.02, t);
    } else if (kind == 22) {
        // On the ground: frost that grows and melts, or the burn that lightning leaves, glowing and then black.
        let g = turned(vec2<f32>(p.x, p.y / LOW), v.more.x + seed * 6.2831853);
        let burnt = v.more.y > 0.5;
        let c = sign_square(select(6.0, 7.0, burnt), g);
        let there = smoothstep(0.02, 0.12, t * select(5.0, 16.0, burnt) - sqrt(c.g) * 1.05);
        let goes = 1.0 - smoothstep(0.62, 1.0, t + 0.30 * soft(g * 5.0));
        if (burnt) {
            let hot = pow(max(1.0 - t * 5.0, 0.0), 1.6);
            let black = clamp(c.r * 0.9, 0.0, 0.75) * there * goes;
            return vec4<f32>(glowing(v.tint, c.r * hot * 1.6) * min(c.r * hot * 1.6, 1.0) * there, black) * door_cover(v.on);
        }
        let r = length(g);
        let rime = clamp(c.r * 0.85, 0.0, 0.85) * there * goes + 0.30 * smoothstep(0.75, 0.0, r) * smoothstep(0.0, 0.18, t) * goes;
        let lit = as_seen(vec3<f32>(0.60, 0.72, 0.84) * (numbers.sun.rgb * 0.55 + numbers.sky.rgb * 0.8)) + v.tint * 0.10;
        let spark = smoothstep(0.93, 1.0, dice(floor(g * 60.0))) * (0.5 + 0.5 * sin(clock * 5.0 + dice(floor(g * 60.0) + 3.0) * 40.0)) * c.r * there * goes;
        return vec4<f32>(lit * rime + vec3<f32>(spark), rime) * door_cover(v.on);
    } else if (kind == 23) {
        // Spikes of ice shoot up, stand, and sink into themselves.
        return through_ice(p.x, p.y / up_, t * v.how.w, smoothstep(0.84, 1.0, t), seed, side_, slant, v.tint) * door_cover(v.on);
    } else if (kind == 24) {
        // What is left of somebody: it goes down blow by blow, what a blow has just taken shows pale and runs after it.
        let edge_ = 1.0 / max(v.how.w, 1.0);
        let inner = vec2<f32>(1.0 - edge_ * 1.6, 0.26 - edge_ * 1.6);
        let a = clamp((p.x / inner.x) * 0.5 + 0.5, 0.0, 1.0);
        let within = step(abs(p.x), inner.x) * step(abs(p.y), inner.y);
        let left = v.more.x;
        var c = vec3<f32>(0.030, 0.024, 0.022);
        if (within > 0.5) {
            var hue = mix(vec3<f32>(0.62, 0.030, 0.020), vec3<f32>(0.86, 0.20, 0.018), smoothstep(0.18, 0.40, left));
            hue = mix(hue, vec3<f32>(0.80, 0.58, 0.035), smoothstep(0.42, 0.62, left));
            hue = mix(hue, vec3<f32>(0.12, 0.50, 0.075), smoothstep(0.66, 0.86, left));
            // At the end it beats.
            hue *= 1.0 + 0.35 * step(left, 0.28) * sin(clock * 9.0);
            hue *= 1.25 - 0.55 * smoothstep(-inner.y, inner.y, 0.0 - p.y);
            c = select(select(vec3<f32>(0.060, 0.045, 0.042), vec3<f32>(0.92, 0.86, 0.74), a < v.more.y), hue, a < left);
            c = mix(c, vec3<f32>(1.0), v.more.z * step(a, max(left, v.more.y)) * 0.55);
        } else { c = mix(c, v.tint, 0.65); }
        return vec4<f32>(c, 0.94) * v.more.w * door_cover(v.on);
    } else {
        // Light that winds up out of the ground about whoever stands there.
        let on = smoothstep(0.0, 0.12, t) * (1.0 - smoothstep(0.82, 1.0, t));
        much = through_wisps(p, clock, seed, side_, slant) * on + 0.20 * exp(-dot(p * vec2<f32>(2.2, 4.4), p * vec2<f32>(2.2, 4.4))) * on;
    }
    if (much <= 0.002) { return vec4<f32>(0.0); }
    let c = glowing(v.tint, much);
    let hides = clamp(max(solid_, much * 0.35 * (1.0 - night)), 0.0, 0.8);
    return vec4<f32>(c * min(much, 1.0), hides) * door_cover(v.on);
}
