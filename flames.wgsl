// Fires: each is a plate that stands before the eye, on which flames, their smoke and what flies up from them are worked
// out. Nothing of them is a picture, so no two are alike and none repeats.
struct Flame {
    @location(0) at: vec4<f32>,  // where in the world, how far lifted, how high its flames are in points
    @location(1) how: vec4<f32>,  // which it is, how broad for its height, how much smoke, how strong it burns
}

struct Numbers {
    sun: vec4<f32>,
    sky: vec4<f32>,
    ground: vec4<f32>,
    haze: vec4<f32>,
    how: vec4<f32>,
}
@group(0) @binding(3) var<uniform> numbers: Numbers;

#include "light.part.wgsl"

struct Varying {
    @builtin(position) position: vec4<f32>,
    @location(0) at: vec2<f32>,  // on the plate: across from its middle and up from its foot, in heights of the flames
    @location(1) @interpolate(flat) how: vec4<f32>,
    @location(2) on: vec2<f32>,  // on the screen
}

const HIGH: f32 = 2.7; // how far the plate reaches up, in heights of the flames
const BROAD: f32 = 1.05; // and to each side

@vertex
fn vs(flame: Flame, @builtin(vertex_index) i: u32) -> Varying {
    var out: Varying;
    let foot = on_screen(flame.at.xy) - vec2<f32>(0.0, flame.at.z * door.zoom);
    if (beside(foot, flame.at.w * HIGH)) { out.position = nowhere(); return out; }
    let corner = vec2<f32>(f32(i == 1u || i == 3u || i == 4u), f32(i == 2u || i == 4u || i == 5u));
    let p = vec2<f32>((corner.x * 2.0 - 1.0) * BROAD, corner.y * (HIGH + 0.25) - 0.25);
    out.at = p;
    out.how = flame.how;
    out.on = foot + vec2<f32>(p.x, -p.y) * flame.at.w * door.zoom;
    out.position = door_place(out.on);
    // A little before what it burns on.
    out.position.z = clamp(how_deep(flame.at.xy, flame.at.z) - 6.0 / how_far(), 0.001, 0.999);
    return out;
}

fn dice(i: vec2<f32>) -> f32 {
    let p = fract(i * vec2<f32>(0.1031, 0.1030));
    let q = p + dot(p, p.yx + 33.33);
    return fract((q.x + q.y) * q.x * 7.13);
}
// Chance that changes softly over a plane.
fn soft(p: vec2<f32>) -> f32 {
    let i = floor(p);
    let f = p - i;
    let u = f * f * (3.0 - 2.0 * f);
    return mix(mix(dice(i), dice(i + vec2<f32>(1.0, 0.0)), u.x), mix(dice(i + vec2<f32>(0.0, 1.0)), dice(i + vec2<f32>(1.0, 1.0)), u.x), u.y);
}

// How hot it is at `p`: five tongues out of one bed, each rising and sinking by itself, that lean together, fray at their
// edges and let go of rags at their tips.
fn heat(p: vec2<f32>, seed: f32, broad: f32, t: f32) -> f32 {
    let up = max(p.y, 0.0);
    // The air throws about what is higher up, all of it alike.
    let wind = (soft(vec2<f32>(seed * 7.1, up * 1.2 - t * 1.3)) - 0.5) * 0.34 * up;
    var most = -1.0;
    for (var k = 0; k < 5; k++) {
        let n = f32(k);
        let own = seed * 5.3 + n * 2.37;
        let side = (n - 2.0) * 0.5; // -1 to 1
        let high = (1.16 - 0.62 * side * side) * (0.62 + 0.58 * soft(vec2<f32>(t * (1.7 + 0.23 * n) + own * 3.0, own)));
        let lick = (soft(vec2<f32>(own * 3.7, up * 3.4 - t * 2.9)) - 0.5) * 0.34 * up;
        let x = p.x / broad - side * (0.27 - 0.13 * up) - wind - lick;
        let u = p.y / high;
        let half_ = 0.205 * smoothstep(-0.24, 0.10, u) * pow(max(1.0 - max(u, 0.0), 0.0), 0.80) + 0.012 * step(0.0, u) + 0.0001;
        let body = (1.0 - abs(x) / half_) * step(u, 1.0) - max(u, 0.0) * 0.30;
        // One flows into the next at the foot of the fire.
        most = max(most, body) + 0.16 * max(min(most, body), 0.0) * (1.0 - min(up, 1.0));
    }
    let fine = soft(vec2<f32>(p.x * 7.0 / broad + seed * 13.0, p.y * 3.4 - t * 3.6)) * 0.6 + soft(vec2<f32>(p.x * 15.0 / broad - seed * 5.0, p.y * 7.5 - t * 5.6)) * 0.4;
    return most * 0.86 + 0.08 + (fine - 0.56) * (0.62 + 0.80 * up) - up * 0.12 - max(-p.y - 0.03, 0.0) * 7.0;
}

@fragment
fn fs(v: Varying) -> @location(0) vec4<f32> {
    let seed = v.how.x;
    let t = door.time + seed * 17.0;
    let p = v.at;
    let strong = v.how.w * (0.90 + 0.16 * soft(vec2<f32>(t * 5.0, seed)));
    let h = heat(p / vec2<f32>(1.0, strong), seed, v.how.y, t);
    // From a dull red rim through orange to a core that is all but white, as it is with what glows.
    let on = smoothstep(0.02, 0.30, h);
    var c = mix(vec3<f32>(0.62, 0.075, 0.012), vec3<f32>(1.0, 0.33, 0.045), smoothstep(0.10, 0.52, h));
    c = mix(c, vec3<f32>(1.0, 0.72, 0.24), smoothstep(0.46, 0.92, h));
    c = mix(c, vec3<f32>(1.0, 0.95, 0.74), smoothstep(0.74, 1.05, h) * (1.0 - smoothstep(0.10, 0.50, p.y)));
    // Light that is laid over what is there, and hides only a part of it.
    // Thin at its rims and tips, where one sees through it.
    var out = vec4<f32>(c, 0.60) * on * mix(0.72, 1.0, smoothstep(0.1, 0.5, h));
    // The air about it glows, more by night.
    let about = length((p - vec2<f32>(0.0, 0.36)) * vec2<f32>(1.25, 0.95));
    let halo = pow(max(1.0 - about, 0.0), 2.2) * (0.16 + 0.24 * numbers.sky.w) * strong;
    out += vec4<f32>(vec3<f32>(1.0, 0.42, 0.12) * halo, 0.0) * (1.0 - on);
    // What flies up.
    for (var k = 0; k < 4; k++) {
        let own = f32(k) * 1.7 + seed * 11.0;
        let life_ = fract(t * (0.42 + 0.11 * f32(k)) + own);
        let turn = floor(t * (0.42 + 0.11 * f32(k)) + own);
        let from_ = dice(vec2<f32>(turn, own)) - 0.5;
        let spot = vec2<f32>(from_ * 0.5 * v.how.y + sin(life_ * 7.0 + own) * 0.10 * life_ + from_ * life_ * 0.5, 0.30 + life_ * 1.9);
        let ember = smoothstep(0.034, 0.008, length(p - spot)) * (1.0 - life_) * smoothstep(0.0, 0.15, life_);
        out += vec4<f32>(vec3<f32>(1.0, 0.52, 0.16) * ember, 0.0);
    }
    // Smoke over it, in rolling heaps that thin out, lit by the day and from under by the fire.
    if (v.how.z > 0.0 && p.y > 0.35) {
        let up = p.y - 0.35;
        let lean = up * 0.22 + (soft(vec2<f32>(seed + 4.0, up * 1.1 - t * 0.55)) - 0.5) * 0.5 * up;
        let x = (p.x - lean) / (0.20 + up * 0.28);
        let roll = soft(vec2<f32>(x * 1.5 + seed * 3.0, up * 2.3 - t * 0.85)) * 0.6 + soft(vec2<f32>(x * 3.4 - seed, up * 5.0 - t * 1.4)) * 0.4;
        let much = clamp((1.0 - x * x) * 1.2 + (roll - 0.62) * 2.2, 0.0, 1.0) * smoothstep(0.0, 0.45, up) * (1.0 - smoothstep(1.0, HIGH - 0.40, up + 0.1)) * v.how.z;
        let lit = vec3<f32>(0.055, 0.050, 0.048) * (0.6 + roll) * (numbers.sun.rgb * 0.8 + numbers.sky.rgb * 1.3) + vec3<f32>(0.30, 0.09, 0.02) * max(0.55 - up, 0.0);
        let smoke = vec4<f32>(as_seen(lit), 1.0) * much * 0.85;
        out = out + smoke * (1.0 - clamp(out.a + on, 0.0, 1.0));
    }
    return out * door_cover(v.on);
}
