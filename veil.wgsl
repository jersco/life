// A veil over a land: dark mist where the land is not known, lifted where it is told, over time. It lies over the
// ground and all that stands on it, before what lies over the land; what is known but not watched now is left a little
// darker, colder and less saturated, and what is watched is clear.
struct Cover {
    @location(0) x: u32,   // u16: the quad's place across the grid
    @location(1) y: u32,   // u16: its place down it
    @location(2) k00: u32, // u8: low 5 bits how known the corner is, bit 5 whether it is watched now
    @location(3) k10: u32, // u8: the corner one across
    @location(4) k01: u32, // u8: the corner one down
    @location(5) k11: u32, // u8: the corner across and down
}

struct Numbers {
    sun: vec4<f32>,
    sky: vec4<f32>,
    ground: vec4<f32>,
    haze: vec4<f32>,
    how: vec4<f32>,
    grid: vec4<f32>,   // x, y of the grid's first corner in the world, and the step across it, x and y
    cross: vec4<f32>,  // the step down it, x and y
    tiles: vec4<f32>,  // the tile of the first corner across and down, and the tiles a quad spans
}
@group(0) @binding(3) var<uniform> numbers: Numbers;
@group(0) @binding(4) var noise: texture_2d_array<f32>;

struct Varying {
    @builtin(position) position: vec4<f32>,
    @location(0) at: vec2<f32>,
    @location(1) uv: vec2<f32>,
    @location(2) @interpolate(flat) k: vec4<f32>,
    @location(3) @interpolate(flat) w: vec4<f32>,
    @location(4) local: vec2<f32>,
}

#include "light.part.wgsl"

// The look of the veil, all here to tune by eye. Colours are linear light, as the land's shaders have them.
const MIST_DEEP: vec3<f32> = vec3<f32>(0.018, 0.028, 0.050); // 0..0.3: thick unknown mist, dark blue-grey
const MIST_LIT: vec3<f32> = vec3<f32>(0.150, 0.195, 0.280); // 0..0.6: mist where light rolls over it or its edge thins
const MIST_SUN: f32 = 0.55; // 0..1: how much daylight lightens the whole bank
const MIST_ROLL: f32 = 0.65; // 0..1: how strongly the bank rolls between dark and lit
const NOISE_TILES: f32 = 26.0; // 6..80: tiles one repeat of the noise covers; larger is broader rolls
const ROLL_SPEED: vec2<f32> = vec2<f32>(0.011, 0.004); // 0..0.05: noise repeats a second the bank rolls
const WISP_SPEED: vec2<f32> = vec2<f32>(0.020, 0.045); // 0..0.12: noise repeats a second the wisps drift and rise (toward smaller tiles is up)
const WISP_SCALE: f32 = 1.9; // 1..4: how much finer the torn wisps are than the bank
const TEAR: f32 = 0.38; // 0..0.7: how far noise tears the edge of the mist as it burns back
const EDGE_LIT: f32 = 0.55; // 0..1: how much lighter the mist is toward its thin edge
const RIM: f32 = 0.34; // 0..1: brightness of the pale rim on the burning edge
const RIM_COLOR: vec3<f32> = vec3<f32>(0.62, 0.78, 1.0); // pale rim of light on the moving edge
const TRAIL: f32 = 0.35; // 0..1: faint wisps left behind just after the edge has passed
const MEMORY_MIX: f32 = 0.36; // 0..0.8: how much the land is veiled where known but not watched now
const MEMORY_TINT: vec3<f32> = vec3<f32>(0.055, 0.075, 0.130); // cold blue-grey wash over remembered land

@vertex
fn vs(c: Cover, @builtin(vertex_index) i: u32) -> Varying {
    let u = f32(i == 1u || i == 4u || i == 5u);
    let v = f32(i == 2u || i == 3u || i == 5u);
    let gi = f32(c.x) + u;
    let gj = f32(c.y) + v;
    let world = numbers.grid.xy + numbers.grid.zw * gi + numbers.cross.xy * gj;
    let at = on_screen(world);
    var out: Varying;
    out.position = door_place(at);
    out.at = at;
    out.uv = numbers.tiles.xy + vec2<f32>(gi, gj) * numbers.tiles.z;
    out.local = vec2<f32>(u, v);
    let c00 = c.k00;
    let c10 = c.k10;
    let c01 = c.k01;
    let c11 = c.k11;
    let fm = 1.0 / 31.0;
    out.k = vec4<f32>(f32(c00 & 31u), f32(c10 & 31u), f32(c01 & 31u), f32(c11 & 31u)) * fm;
    out.w = vec4<f32>(f32((c00 >> 5u) & 1u), f32((c10 >> 5u) & 1u), f32((c01 >> 5u) & 1u), f32((c11 >> 5u) & 1u));
    return out;
}

@fragment
fn fs(v: Varying) -> @location(0) vec4<f32> {
    // The field is bilinear between the corners of the quad it lies on, and torn by two looks at the noise, no more.
    let known = mix(mix(v.k.x, v.k.y, v.local.x), mix(v.k.z, v.k.w, v.local.x), v.local.y);
    let watched = mix(mix(v.w.x, v.w.y, v.local.x), mix(v.w.z, v.w.w, v.local.x), v.local.y);
    let q = v.uv / NOISE_TILES;
    let dqx = dpdx(q);
    let dqy = dpdy(q);
    let roll = textureSampleGrad(noise, door_round, q + door.time * ROLL_SPEED, 0, dqx, dqy);
    let fine = q * WISP_SCALE + door.time * WISP_SPEED + vec2<f32>(0.37, 0.19);
    let wisp = textureSampleGrad(noise, door_round, fine, 0, dqx * WISP_SCALE, dqy * WISP_SCALE);

    let r = 1.0 - known;
    // Only a band that is neither wholly unknown nor wholly known is torn: 0 at both ends, 1 in the middle of the burn.
    let burn = r * (1.0 - r) * 4.0;
    let tear = ((roll.b - 0.5) * TEAR + (wisp.g - 0.5) * TEAR * 0.7) * mix(0.25, 1.0, burn) * smoothstep(0.0, 0.12, r);
    let edge = r + tear;
    let cover = smoothstep(0.34, 0.64, edge) * smoothstep(0.0, 0.06, r);
    // Faint wisps left behind the edge as it passes: sparse, and gone once the tile is well known.
    let trail = smoothstep(0.56, 0.86, wisp.r) * smoothstep(0.30, 0.02, r) * smoothstep(0.0, 0.05, r) * TRAIL;

    // The light of the hour, as clouds take it.
    let day_ = numbers.sun.rgb * (0.35 + 0.65 * smoothstep(0.0, 0.5, numbers.sun.w));
    let daylight = clamp(dot(day_, vec3<f32>(0.25, 0.60, 0.15)) * 1.6, 0.0, 1.0);
    let rolled = clamp(roll.r * 0.65 + wisp.g * 0.35, 0.0, 1.0);
    let thin = 1.0 - smoothstep(0.40, 1.0, r);
    let lit = clamp((rolled - 0.36) * (0.55 + MIST_ROLL) + thin * EDGE_LIT + daylight * MIST_SUN * 0.5, 0.0, 1.0);
    let mist = mix(MIST_DEEP, MIST_LIT, lit) * (0.50 + 0.50 * daylight);
    let mist_rgb = as_seen(mist) * cover;

    // A pale rim of light on the edge while it moves.
    let band = smoothstep(0.04, 0.20, r) * (1.0 - smoothstep(0.48, 0.92, r));
    let rim = RIM * band * clamp(0.35 + 0.9 * wisp.g, 0.0, 1.0);
    let rim_rgb = as_seen(RIM_COLOR * (0.35 + 0.65 * daylight)) * rim;

    // The wisp left behind: the bank's colour, a little lit.
    let wisp_rgb = as_seen(mix(MIST_DEEP, MIST_LIT, 0.6)) * trail;

    // Known but not watched now: the same land, a little darker, colder and less saturated.
    let memory = (1.0 - watched) * MEMORY_MIX * (1.0 - cover);
    let memory_rgb = as_seen(MEMORY_TINT) * memory;

    let rgb = mist_rgb + rim_rgb + wisp_rgb + memory_rgb;
    let a = clamp(cover + rim * 0.45 + trail * 0.6 + memory, 0.0, 1.0);
    return vec4<f32>(rgb, a) * door_cover(v.at);
}
