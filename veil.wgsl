// A veil over a land: a sea of mist where the land is not known, lifted where it is told, over time. It lies over the
// ground and all that stands on it, before what lies over the land. Its billows drift in two layers that move apart,
// bent by a third; where it gives way it tears into curling wisps, lit on the side of the light, and casts a little
// shadow on the ground beneath. Those who walk push it aside. What is known but not watched now is left a little darker,
// colder and less saturated, with thin wisps creeping back over it.
struct Cover {
    @location(0) x: u32,   // u16: the quad's place across the grid
    @location(1) y: u32,   // u16: its place down it
    @location(2) c00: vec4<f32>, // unorm8: how known the corner is, how watched, and which way it is pushed, 0.5 for none
    @location(3) c10: vec4<f32>, // unorm8: the corner one across
    @location(4) c01: vec4<f32>, // unorm8: the corner one down
    @location(5) c11: vec4<f32>, // unorm8: the corner across and down
}

struct Numbers {
    sun: vec4<f32>,
    sky: vec4<f32>,
    ground: vec4<f32>,
    haze: vec4<f32>,
    how: vec4<f32>,
    mood: vec4<f32>,  // how the hour is felt (`Sky.mood`)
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
    @location(5) push: vec2<f32>,
}

#include "light.part.wgsl"

// The look of the veil, all here to tune by eye. Colours are linear light, as the land's shaders have them.
const MIST_DEEP: vec3<f32> = vec3<f32>(0.016, 0.024, 0.042); // the troughs
const MIST_BODY: vec3<f32> = vec3<f32>(0.048, 0.066, 0.104); // the body of the sea
const MIST_CREST: vec3<f32> = vec3<f32>(0.140, 0.176, 0.250); // where the billows take the light
const MIST_SUN: f32 = 0.55; // how much daylight lightens the whole sea
const NOISE_TILES: f32 = 30.0; // tiles one repeat of the noise covers; larger is broader billows
const WARP_DRIFT: vec2<f32> = vec2<f32>(0.0045, -0.0030); // noise repeats a second what bends it drifts
const HIGH_DRIFT: vec2<f32> = vec2<f32>(0.0085, 0.0032); // the upper billows
const LOW_DRIFT: vec2<f32> = vec2<f32>(-0.0050, 0.0075); // the billows beneath, going another way
const WARP: f32 = 0.11; // how far the upper billows are bent
const PUSH_TILES: f32 = 2.2; // how far mist that walkers push is carried, in tiles
const PARALLAX: f32 = 0.00018; // how much nearer to the eye the upper billows are: they move more as it does
const TEAR: f32 = 0.74; // how far the billows tear the edge
const TORN: f32 = 0.34; // how finely it is torn
const RIM: f32 = 0.16; // brightness of the pale light on the edge
const RIM_COLOR: vec3<f32> = vec3<f32>(0.30, 0.40, 0.60);
const SHADE: f32 = 0.42; // how dark it lies on the ground beneath its edge
const MEMORY_MIX: f32 = 0.34; // how much the land is veiled where known but not watched now
const MEMORY_TINT: vec3<f32> = vec3<f32>(0.050, 0.070, 0.125);
const SOFTEST: f32 = 0.0022; // repeats of the noise a pixel: up close it is read no sharper than this
// Toward the light over the ground, as the billows are lit in their picture.
const TOWARD_LIGHT: vec2<f32> = vec2<f32>(-0.28, 0.96);

@vertex
fn vs(c: Cover, @builtin(vertex_index) i: u32) -> Varying {
    let u = f32(i == 1u || i == 4u || i == 5u);
    let v = f32(i == 2u || i == 3u || i == 5u);
    let gi = f32(c.x) + u;
    let gj = f32(c.y) + v;
    let world = numbers.grid.xy + numbers.grid.zw * gi + numbers.cross.xy * gj;
    let at = on_screen(world);
    var out: Varying;
    out.at = at;
    out.uv = numbers.tiles.xy + vec2<f32>(gi, gj) * numbers.tiles.z;
    out.local = vec2<f32>(u, v);
    out.k = vec4<f32>(c.c00.x, c.c10.x, c.c01.x, c.c11.x);
    out.w = vec4<f32>(c.c00.y, c.c10.y, c.c01.y, c.c11.y);
    var here = c.c00;
    if (u > 0.5) { here = c.c10; }
    if (v > 0.5) { here = c.c01; if (u > 0.5) { here = c.c11; } }
    out.push = (here.zw * 255.0 - 128.0) / 127.0;
    out.position = door_place(at);
    // A quad that is wholly known and watched has nothing to show.
    if (min(min(out.k.x, out.k.y), min(out.k.z, out.k.w)) > 0.998 && min(min(out.w.x, out.w.y), min(out.w.z, out.w.w)) > 0.998) {
        out.position = nowhere();
    }
    return out;
}

@fragment
fn fs(v: Varying) -> @location(0) vec4<f32> {
    // The field is bilinear between the corners of the quad it lies on.
    let top = mix(v.k.x, v.k.y, v.local.x);
    let foot = mix(v.k.z, v.k.w, v.local.x);
    let known = mix(top, foot, v.local.y);
    let watched = mix(mix(v.w.x, v.w.y, v.local.x), mix(v.w.z, v.w.w, v.local.x), v.local.y);
    let r = 1.0 - known;
    if (r < 0.004 && watched > 0.996) { return vec4<f32>(0.0); }
    let q = v.uv / NOISE_TILES;
    let dqx = dpdx(q);
    let dqy = dpdy(q);
    let t = door.time;
    // What bends the rest: two soft swells of one look, read so blurred that only its broad heads are left, however near
    // the eye is.
    let bend = textureSampleLevel(noise, door_round, q * 0.45 + t * WARP_DRIFT + vec2<f32>(0.13, 0.71), 0, 5.0);
    let warp = vec2<f32>(bend.g - 0.48, bend.r - 0.66) * 1.4;
    let curl = vec2<f32>(-warp.y, warp.x);
    let burn = r * (1.0 - r) * 4.0;
    // Where walkers are, the mist is carried out from them, and curls as it goes.
    let stir = length(v.push);
    let push = v.push * (PUSH_TILES / NOISE_TILES);
    let swirl = vec2<f32>(-v.push.y, v.push.x) * (warp.x * 0.5);
    // The upper billows are nearer to the eye than the ground, and move more as it does.
    let lift = (v.at - door.box_rect.xy - door.box_rect.zw * 0.5) * PARALLAX;
    let high_at = q + warp * WARP + curl * burn * 0.07 - push + swirl * 0.3 + t * HIGH_DRIFT + lift;
    let high = textureSampleGrad(noise, door_round, high_at, 0, dqx * 3.0 + vec2<f32>(SOFTEST, 0.0), dqy * 3.0 + vec2<f32>(0.0, SOFTEST));
    let low_at = q * 1.9 - warp.yx * 0.13 + curl * (0.08 + 0.12 * burn) - push * 1.4 + swirl + t * LOW_DRIFT * 1.9 + vec2<f32>(0.41, 0.27);
    let low = textureSampleGrad(noise, door_round, low_at, 0, dqx * 6.5 + vec2<f32>(SOFTEST * 2.0, 0.0), dqy * 6.5 + vec2<f32>(0.0, SOFTEST * 2.0));

    // The edge: billows bite into it at two sizes, more where it is giving way, and it piles up where it is pushed.
    let far_in = smoothstep(0.0, 0.10, r);
    let fine = clamp((low.b - 0.5) * 1.8, -0.5, 0.5);
    let tear = ((high.g - 0.5) * TEAR + fine * TORN) * mix(0.45, 1.15, burn) * far_in;
    let edge = r + tear + stir * 0.10 * far_in;
    let soft = smoothstep(0.0, 0.07, r);
    // A thick body, and before it a thin haze that the land is seen through.
    let body = smoothstep(0.34, 0.80, edge);
    let cover = (body + (1.0 - body) * smoothstep(0.04, 0.56, edge) * 0.40) * soft;
    // Strands drawn out of it, where it has just given way.
    let strand = smoothstep(0.02, 0.40, fine + warp.y * 0.3) * smoothstep(0.02, 0.26, r + tear * 0.5) * (1.0 - cover) * (0.22 + 0.30 * min(stir, 1.0));

    // Which way the clear lies, a tile at a time: up where the edge faces the light it takes it, and on the other side of
    // it the ground lies in its shadow.
    let gx = mix(v.k.y - v.k.x, v.k.w - v.k.z, v.local.y) / numbers.tiles.z;
    let gy = (foot - top) / numbers.tiles.z;
    let lit_side = dot(vec2<f32>(gx, gy), TOWARD_LIGHT);
    let band = body * soft * (1.0 - smoothstep(0.60, 1.05, edge));
    let rim = band * (0.20 + 0.80 * clamp(lit_side * 4.0 + 0.25, 0.0, 1.0)) * RIM;
    let under = smoothstep(0.10, 0.46, r + tear + clamp(-lit_side * 3.0, 0.0, 0.45)) * smoothstep(0.0, 0.12, r);
    let shade = under * (1.0 - cover) * SHADE;

    // The light of the hour.
    let day_ = numbers.sun.rgb * (0.35 + 0.65 * smoothstep(0.0, 0.5, numbers.sun.w));
    let daylight = clamp(dot(day_, vec3<f32>(0.25, 0.60, 0.15)) * 1.6, 0.0, 1.0);
    // Two layers: the billows beneath, and over them where they stand high the upper ones, lit in their picture.
    let beneath = mix(MIST_DEEP, MIST_BODY, smoothstep(0.34, 0.80, low.r * 0.55 + low.g * 0.45));
    let lit_high = clamp((high.r - 0.66) * 1.7 + 0.48, 0.0, 1.0);
    let above = mix(mix(MIST_DEEP, MIST_BODY, smoothstep(0.0, 0.55, lit_high)), MIST_CREST, smoothstep(0.55, 1.0, lit_high));
    let stands = smoothstep(0.30, 0.66, high.g + warp.x * 0.3);
    var sea = mix(beneath, above, stands);
    // The rim thins: it lets light through where it gives way.
    sea = mix(sea, MIST_CREST, (1.0 - smoothstep(0.50, 1.0, edge)) * 0.26);
    sea *= 0.55 + MIST_SUN * daylight;
    var rgb = as_seen(sea) * cover;
    var a = cover;
    rgb += as_seen(RIM_COLOR * (0.30 + 0.70 * daylight)) * rim;
    a = min(a + rim * 0.4, 1.0);
    rgb += as_seen(mix(MIST_BODY, MIST_CREST, 0.5) * (0.55 + MIST_SUN * daylight)) * strand * (1.0 - a * 0.5);
    a = min(a + strand, 1.0);
    a += shade * (1.0 - a);

    // Known but not watched now: the same land, a little darker, colder and less saturated, and thin wisps creeping
    // back over it, most where it is closing.
    let dim = (1.0 - watched) * (1.0 - cover);
    if (dim > 0.0) {
        let closing = watched * (1.0 - watched) * 4.0;
        let creep = smoothstep(0.50, 0.80, 0.5 + fine * 0.6 + (high.g - 0.5) * 0.4) * (0.06 + 0.34 * closing) * dim;
        let memory = MEMORY_MIX * dim;
        rgb += as_seen(MEMORY_TINT) * memory * (1.0 - a) + as_seen(MIST_BODY * (0.6 + MIST_SUN * daylight) * 1.4) * creep * (1.0 - a);
        a += (memory + creep * (1.0 - memory)) * (1.0 - a);
    }
    return vec4<f32>(rgb, a) * door_cover(v.at);
}
