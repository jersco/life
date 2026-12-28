// Fires that fill space: the eye's ray is followed through each, so that it is another fire from every side, and from above. A
// fire is drawn as three standing plates, the one behind first, each with the part of the ray that lies about it, so that logs
// and whoever steps into it stand in the middle of the flames. Its sparks are plates of their own, as small as they are seen.
struct Flame {
    @location(0) at: vec4<f32>,  // where in the world, how far lifted, how high its flames are in points
    @location(1) how: vec4<f32>,  // which it is, how broad for its height, how much smoke, how strong it burns
    @location(2) part: f32,  // 0 to 2: its back, its middle, its front; from 3 on a spark
    @location(3) share: f32,  // under 1 where so many burn that each has to be cheaper
    @location(4) run: vec2<f32>,  // how far it goes to both sides along a line, over the flat ground
}

struct Numbers {
    sun: vec4<f32>,
    sky: vec4<f32>,
    ground: vec4<f32>,
    haze: vec4<f32>,
    how: vec4<f32>,
    mood: vec4<f32>,  // how the hour is felt (`Sky.mood`)
}
@group(0) @binding(3) var<uniform> numbers: Numbers;
@group(0) @binding(4) var drift_block: texture_2d_array<f32>;

#include "light.part.wgsl"
#include "drift.part.wgsl"
#include "blaze.part.wgsl"

struct Varying {
    @builtin(position) position: vec4<f32>,
    @location(0) at: vec2<f32>,  // across from its foot and up, in heights of the flames
    @location(1) @interpolate(flat) how: vec4<f32>,  // which it is, how broad, how much smoke, how strong
    @location(2) on: vec2<f32>,  // on the screen
    @location(3) @interpolate(flat) more: vec4<f32>,  // which part, how many steps, how the eye goes round it: cos and sin
    @location(4) @interpolate(flat) run: vec4<f32>,  // how far it goes to both sides in heights: over the ground, and before the eye
}

// How far up it goes, with smoke and without, and how far under its foot.
const TOP: f32 = 2.5;
const BARE: f32 = 1.55;
const UNDER: f32 = 0.42;
const STEPS: i32 = 18;

// How near to the eye, along the ray, the part `k` of a fire begins: they are three of the same depth.
fn begins(k: f32, broad: f32, deep: f32) -> f32 { return (k - 1.5) * (0.34 * (0.3 + 0.7 * broad) + 0.77 * abs(deep)); }

// How far up on the screen the box goes for so much smoke.
fn top_of(smoke: f32) -> f32 { return select(BARE, TOP * max(smoke, 1.0), smoke > 0.0); }

@vertex
fn vs(flame: Flame, @builtin(vertex_index) i: u32) -> Varying {
    var out: Varying;
    let foot = on_screen(flame.at.xy) - vec2<f32>(0.0, flame.at.z * door.zoom);
    let high = flame.at.w;
    let tall = high * door.zoom * door.scale; // in pixels
    if (beside(foot, high * TOP * max(flame.how.z, 1.0) + length(flame.run)) || tall < 1.0) { out.position = nowhere(); return out; }
    let corner = vec2<f32>(f32(i == 1u || i == 3u || i == 4u), f32(i == 2u || i == 4u || i == 5u));
    let side = eye_side();
    let slant = eye_slant();
    out.how = flame.how;
    out.how.w = flame.how.w * (0.86 + 0.14 * flicker(flame.at.xy));
    out.more = vec4<f32>(flame.part + select(0.0, 1.0, flame.part > 2.5), 0.0, side);
    let run = flame.run / high;
    out.run = vec4<f32>(run, side.x * run.x - side.y * run.y, side.y * run.x + side.x * run.y);
    var deep = 0.0;
    var p = vec2<f32>(0.0);
    if (flame.part > 2.5) {
        // Too small to be seen from afar.
        if (tall < 26.0 || flame.how.w < 0.25) { out.position = nowhere(); return out; }
        let own = flame.part * 1.7 + flame.how.x * 11.0;
        let gone = door.time * (0.30 + 0.045 * flame.part) + own;
        let life_ = fract(gone);
        let now = before_eye(spark_at(life_, floor(gone), own, flame.how, run), side, slant);
        let then = before_eye(spark_at(max(life_ - 0.018, 0.0), floor(gone), own, flame.how, run), side, slant);
        let way = now.xy - then.xy;
        let long = length(way);
        let ahead = select(vec2<f32>(0.0, 1.0), way / max(long, 0.00001), long > 0.00001);
        // Never thinner than can be seen, and then paler instead.
        let thick = max(0.011, 0.7 / tall);
        let c = corner * 2.0 - 1.0;
        p = mix(then.xy, now.xy, corner.y) + (ahead * c.y + vec2<f32>(-ahead.y, ahead.x) * c.x) * thick * 2.4;
        out.at = vec2<f32>(c.x, c.y);
        out.more.y = (1.0 - life_ * life_) * smoothstep(0.02, 0.22, life_) * min(0.011 * tall / 0.7, 1.0) * (0.75 + 0.25 * sin(door.time * 13.0 + own * 5.0));
        deep = now.z;
    } else {
        // From afar one plate has the whole ray.
        let whole = tall < 34.0 || tall < 90.0 && flame.share < 0.7;
        if (whole && flame.part < 1.5) { out.position = nowhere(); return out; }
        if (whole) { out.more.x = 3.0; }
        out.more.y = clamp((7.0 + tall * 0.055) * max(flame.share, tall * 0.005), 6.0, f32(STEPS));
        let top = top_of(flame.how.z);
        let under = UNDER + 0.5 * abs(out.run.w);
        p = vec2<f32>((corner.x * 2.0 - 1.0) * (wide_at(top, flame.how.y) + 0.25 + abs(out.run.z)), corner.y * (top + under) - under);
        out.at = p;
        // As near as the nearest of what it holds.
        deep = 0.0 - begins(select(flame.part + 1.0, 3.0, whole), flame.how.y, out.run.w);
    }
    out.on = foot + vec2<f32>(p.x, -p.y) * high * door.zoom;
    out.position = door_place(out.on);
    // A step along the ray is as deep as `how_deep` has it.
    let up = select(p.y, 0.0, flame.part > 2.5);
    out.position.z = clamp(how_deep(flame.at.xy, flame.at.z + up * high) + (deep * high * 0.577 - 1.0) / how_far(), 0.001, 0.999);
    return out;
}

// Where a spark is: thrown up out of the flames, then carried off by the wind as it cools.
fn spark_at(life_: f32, turn: f32, own: f32, how: vec4<f32>, run: vec2<f32>) -> vec3<f32> {
    let a = dice(vec2<f32>(turn, own)) * 6.2831853;
    let b = dice(vec2<f32>(turn + 5.0, own));
    let out_ = vec2<f32>(cos(a), sin(a)) * (0.06 + 0.12 * b + life_ * (0.05 + 0.32 * b)) * how.y;
    let sway = vec2<f32>(sin(life_ * 9.0 + own), cos(life_ * 7.0 + own * 2.0)) * 0.07 * life_;
    // From anywhere along its bed.
    let from_ = run * (dice(vec2<f32>(turn + 11.0, own)) * 2.0 - 1.0);
    return vec3<f32>(from_ + out_ + sway + BLOWS * life_ * life_ * 0.55, 0.45 + (0.9 + 1.2 * b) * life_ * (1.25 - 0.40 * life_));
}

fn dice(i: vec2<f32>) -> f32 {
    let p = fract(i * vec2<f32>(0.1031, 0.1030));
    let q = p + dot(p, p.yx + 33.33);
    return fract((q.x + q.y) * q.x * 7.13);
}

@fragment
fn fs(v: Varying) -> @location(0) vec4<f32> {
    let part = v.more.x;
    if (part > 3.5) {
        let r = dot(v.at, v.at);
        let much = (exp(-r * 9.0) * 2.2 + 0.16 * max(1.0 - r, 0.0)) * v.more.y;
        return vec4<f32>(fire_light(vec3<f32>(2.6, 1.05, 0.26) * much), 0.0) * door_cover(v.on);
    }
    let broad = v.how.y;
    let strong = v.how.w;
    let seed = v.how.x;
    let t = door.time * (0.94 + 0.16 * fract(seed * 3.31)) + seed * 17.0;
    let slant = eye_slant();
    let up = sqrt(1.0 - slant * slant);
    let p = v.at;
    let foot = p.y / up;
    // Where the ray goes in and out: a round body that stands on the ground, drawn out along the line that it burns on.
    let wide = wide_at(max(foot + 0.5 * abs(v.run.w), 0.0), broad) + 0.12;
    var over = vec2<f32>(0.0);
    if (dot(v.run.xy, v.run.xy) > 0.0001) {
        // The piece of the line that the ray can come near, and how deep that lies.
        let long = select(v.run.z, select(-0.001, 0.001, v.run.z >= 0.0), abs(v.run.z) < 0.001);
        let ends = clamp(vec2<f32>(p.x - wide, p.x + wide) / long, vec2<f32>(-1.0), vec2<f32>(1.0)) * v.run.w;
        over = vec2<f32>(min(ends.x, ends.y), max(ends.x, ends.y));
    }
    let aside = max(abs(p.x) - abs(v.run.z), 0.0);
    let half_ = sqrt(max(wide * wide - aside * aside, 0.0));
    var a = max(0.0 - (over.y + half_) / up, (foot - top_of(v.how.z) / up) / slant);
    var b = min((half_ - over.x) / up, foot / slant);
    if (part < 2.5) {
        if (part > 0.5) { b = min(b, 0.0 - begins(part, broad, v.run.w)); }
        if (part < 1.5) { a = max(a, 0.0 - begins(part + 1.0, broad, v.run.w)); }
    }
    var out = vec4<f32>(0.0);
    if (b > a && aside < wide) {
        // As many steps for its length as it takes, each ray begun a little elsewhere so that no layers show.
        // Smoke alone is soft, and half of them do.
        let bare = smoothstep(1.5, 1.8, foot - slant * b);
        let n = clamp(ceil(v.more.y * (1.0 - 0.5 * bare) * (b - a) / 1.1), 2.0, v.more.y);
        let first = 0.2 + 0.6 * fract(52.9829189 * fract(dot(v.position.xy, vec2<f32>(0.06711056, 0.00583715))));
        out = through_fire(Fire(t, seed, broad, strong, v.how.z, v.run.xy), p.x, foot, a, b, n, first, v.more.zw, slant, v.more.y > 7.5);
    }
    out.a *= 0.88;
    // The air about it glows, more by night.
    if (part > 1.5) {
        let off = off_bed(vec2<f32>(p.x, p.y - 0.34) * vec2<f32>(1.35, 1.0), vec2<f32>(v.run.z * 1.35, -0.5 * v.run.w));
        let halo = pow(max(1.0 - off, 0.0), 2.4) * (0.10 + 0.24 * numbers.sky.w) * strong;
        out += vec4<f32>(vec3<f32>(1.0, 0.40, 0.11) * halo * (1.0 - out.a), 0.0);
    }
    return out * door_cover(v.on);
}
