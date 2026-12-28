// Fires: each is a plate that stands before the eye, on which a fire is leafed through (fire.part.wgsl), each from elsewhere on
// and at its own pace; their smoke and what flies up from them are worked out.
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
#include "fire.part.wgsl"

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

@fragment
fn fs(v: Varying) -> @location(0) vec4<f32> {
    let seed = v.how.x;
    let t = door.time + seed * 17.0;
    let p = v.at;
    let strong = v.how.w * (0.92 + 0.14 * soft(vec2<f32>(t * 1.7, seed)));
    // The wind bends it, and every other one is seen from behind.
    let up = max(p.y, 0.0);
    let bend = (soft(vec2<f32>(seed * 7.1, up * 0.8 - t * 0.9)) - 0.5) * 0.30 * up;
    let fray = (soft(p * 9.0 + vec2<f32>(seed * 3.0, -t * 4.0)) - 0.5) * 0.035;
    let side = select(1.0, -1.0, fract(seed * 5.17) > 0.5);
    let leaf = flame_at(vec2<f32>((p.x - bend + fray) * side / (1.36 * v.how.y) + 0.5, 1.0 - FLAME_FOOT - (p.y + fray) / (2.05 * strong)), t * (0.92 + 0.22 * fract(seed * 3.31)));
    let fire = burns_as(leaf, mix(0.75, 1.12, clamp(v.how.w, 0.0, 1.0)));
    // It is light: only its thickest hides what is behind it.
    var out = vec4<f32>(fire.rgb, fire.a * 0.72);
    let on = fire.a;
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
