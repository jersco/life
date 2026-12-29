// The air of a land under `Sky.mood`: fog that lies knee-high on the ground and is lit by the lamps in it, the bloom about
// each lamp, shafts of pale light with the bright place where they end, and the dark at the edge of the picture. Each is a
// plate; fog is many of them, so that lamps are asked at their corners alone.
struct Plate {
    @location(0) at: vec4<f32>,  // fog: which part of the screen, 0 to 1, and how high it lies; others: where, and how far lifted; what it is: 0 fog, 1 bloom, 2 a shaft, 3 where it ends, 4 the dark edge
    @location(1) size: vec4<f32>,  // fog: how much of the screen; others: how far to each side, how tall, how strong, which it is
}

struct Numbers {
    sun: vec4<f32>,
    sky: vec4<f32>,
    ground: vec4<f32>,
    haze: vec4<f32>,
    how: vec4<f32>,
    mood: vec4<f32>,
    sheet: vec4<f32>,  // wide, high, how dark it is 0 to 1, how many lamps
    lamps: array<vec4<f32>, 40>,
    stands: array<vec4<f32>, 24>,
    hides: array<vec4<f32>, 10>,
    carried: array<vec4<f32>, 8>,  // of the first lamps, how they go in a second, from when and for how long
    grid: vec4<f32>,  // the patches of land that `near` is for: where the first begins, and how many there are to a point
    near: array<vec4<f32>, 144>,  // for each of 12 by 12 patches the lamps that reach it, four to a number
}
@group(0) @binding(3) var<uniform> numbers: Numbers;
@group(0) @binding(4) var chance: texture_2d_array<f32>;

#include "light.part.wgsl"
fn lamps_now() -> vec2<f32> { return numbers.sheet.zw; }
#include "lamps.part.wgsl"

const FOG_COLD: vec3<f32> = vec3<f32>(0.026, 0.054, 0.058); // what the night gives it
const FOG_LAMP: f32 = 0.10; // how much of the lamps' light it holds
const FOG_MOST: f32 = 0.74; // how much it hides where it is thickest
const BLOOM: f32 = 0.20; // how bright the air about a flame is
const LAMP_NARROW: f32 = 0.16; // how small its hot middle is
const SHAFT: vec3<f32> = vec3<f32>(0.060, 0.092, 0.100);
const EDGE_DARK: f32 = 0.58; // how dark the corners are

struct Varying {
    @builtin(position) position: vec4<f32>,
    @location(0) at: vec2<f32>,  // on the plate, -1 to 1
    @location(1) world: vec2<f32>,
    @location(2) light: vec3<f32>,
    @location(3) on: vec2<f32>,  // on the screen
    @location(4) @interpolate(flat) what: vec3<f32>,  // what it is, how strong, which
}

// The place on the ground that is seen at `at` on the screen: `on_screen` turned round.
fn under_screen(at: vec2<f32>) -> vec2<f32> {
    let q = (at - door.origin) / max(door.zoom, 0.0001);
    let m = door.orbit;
    let det = m.x * m.w - m.y * m.z;
    let flat_ = vec2<f32>(q.x * m.w - q.y * m.y, q.y * m.x - q.x * m.z) / det;
    return vec2<f32>(flat_.x, flat_.y * max(length(m.zw), 0.01));
}

@vertex
fn vs(plate: Plate, @builtin(vertex_index) i: u32) -> Varying {
    let corner = vec2<f32>(f32(i == 1u || i == 3u || i == 4u), f32(i == 2u || i == 4u || i == 5u));
    let kind = i32(plate.at.w + 0.5);
    var out: Varying;
    out.at = corner * 2.0 - 1.0;
    out.what = vec3<f32>(f32(kind), plate.size.z, plate.size.w);
    out.light = vec3<f32>(0.0);
    out.world = vec2<f32>(0.0);
    var on = vec2<f32>(0.0);
    var deep = 0.001;
    if (kind == 0) {
        on = door.box_rect.xy + (plate.at.xy + corner * plate.size.xy) * door.box_rect.zw;
        out.world = under_screen(on + vec2<f32>(0.0, plate.at.z * door.zoom));
        out.light = lamplight(out.world);
        deep = how_deep(out.world, plate.at.z);
    } else if (kind == 4) {
        on = door.box_rect.xy + corner * door.box_rect.zw;
    } else {
        // The bloom goes with its lamp.
        var at = plate.at.xy;
        if (kind == 1 && plate.size.w < 39.5) { at = lamp_at(i32(plate.size.w + 0.5)).xy; }
        let foot = on_screen(at) - vec2<f32>(0.0, plate.at.z * door.zoom);
        var reach = vec2<f32>(plate.size.x, plate.size.x) * out.at;
        var nearer = plate.size.x * 1.2;
        if (kind == 2) {
            // It comes down from the left, as the moon does.
            let up = 1.0 - corner.y;
            reach = vec2<f32>(plate.size.x * out.at.x * mix(1.0, 0.72, up) - up * plate.size.y * 0.42, -up * plate.size.y);
            nearer = 4.0;
        } else if (kind == 3) { reach.y *= 0.42; nearer = plate.size.x * 0.5; }
        on = foot + reach * door.zoom;
        out.world = at + reach;
        deep = clamp(how_deep(at, plate.at.z) - nearer / how_far(), 0.001, 0.999);
    }
    out.position = door_place(on);
    out.position.z = deep;
    out.on = on;
    return out;
}

fn some(p: vec2<f32>) -> f32 { return textureSampleLevel(chance, door_round, p / 256.0, 0, 0.0).r; }

@fragment
fn fs(v: Varying) -> @location(0) vec4<f32> {
    let cover = door_cover(v.on) * numbers.mood.x;
    let night = lamps_lit();
    if (v.what.x < 0.5) {
        // It drifts in two sizes that slide over each other.
        let q = v.world * vec2<f32>(1.0, 2.0);
        let drift = door.time * vec2<f32>(0.10, -0.045);
        let thick = some(q * 0.021 + drift) * 0.62 + some(q.yx * 0.052 - drift * 1.7) * 0.38;
        // A lamp eats it about itself, and lights what is left.
        let lit = dot(v.light, vec3<f32>(0.4, 0.5, 0.1));
        let a = smoothstep(0.34, 0.74, thick) / (1.0 + 1.6 * lit) * numbers.mood.z * v.what.y * FOG_MOST * cover;
        let light = FOG_COLD * mix(1.0, 0.75, night) + numbers.sky.rgb * 0.45 + numbers.sun.rgb * 0.06 + v.light * vec3<f32>(1.0, 1.35, 2.2) * FOG_LAMP;
        return vec4<f32>(as_seen(light) * a, a);
    }
    if (v.what.x > 3.5) {
        let far = length(v.at * vec2<f32>(0.92, 0.86));
        let a = smoothstep(0.42, 1.22, far) * EDGE_DARK * cover;
        return vec4<f32>(vec3<f32>(0.004, 0.010, 0.013) * a, a);
    }
    if (v.what.x < 1.5) {
        let d = dot(v.at, v.at);
        let f = max(1.0 - d, 0.0);
        let core = LAMP_NARROW / (LAMP_NARROW + d);
        let air = f * f * (0.30 + 0.70 * core * core) * v.what.y * night * BLOOM;
        return vec4<f32>(vec3<f32>(1.0, 0.56, 0.24) * air * cover, 0.0);
    }
    // Dust turns in the shaft, and bars stand in the window it falls through.
    let bars = 0.62 + 0.38 * smoothstep(0.10, 0.34, abs(fract(v.at.x * 1.5 + 0.5) - 0.5) * 2.0);
    if (v.what.x < 2.5) {
        let up = 0.5 - 0.5 * v.at.y;
        let dust = 0.62 + 0.76 * some(vec2<f32>(v.at.x * 9.0 + v.what.z * 40.0, up * 14.0 + door.time * 0.16));
        let edge = 1.0 - smoothstep(0.0, 1.0, abs(v.at.x));
        return vec4<f32>(SHAFT * edge * (1.0 - smoothstep(0.0, 0.95, up)) * 0.8 * smoothstep(0.0, 0.16, up) * dust * bars * v.what.y * cover, 0.0);
    }
    let d = length(v.at);
    return vec4<f32>(SHAFT * (1.0 - smoothstep(0.10, 1.0, d)) * bars * v.what.y * cover, 0.0);
}
