// Shapes that are seen through: near somebody whom nothing may hide, faded, or coming apart.

#include "light.part.wgsl"
#include "lamps.part.wgsl"
#include "leaves.part.wgsl"
#include "crops.part.wgsl"
#include "numbers.part.wgsl"
#include "records.part.wgsl"
#include "shapes.part.wgsl"

// A pattern of the screen's pixels, 0 to 1: with it a thing is seen through by leaving some of them out.
fn sieve(p: vec2<f32>) -> f32 { return fract(52.9829189 * fract(dot(floor(p), vec2<f32>(0.06711056, 0.00583715)))); }

// How far a crowd's opening is open, 0 to 1: `turns` is when it began to open, less than 0 when it began to close.
fn opened(turns: f32) -> f32 {
    if (turns == 0.0) { return 1.0; }
    var since = door.time - abs(turns);
    if (since < -1800.0) { since += 3600.0; }
    let share = smoothstep(0.0, 0.6, since);
    return select(1.0 - share, share, turns > 0.0);
}

fn dice3(p: vec3<f32>) -> f32 {
    var q = fract(p * vec3<f32>(0.1031, 0.1030, 0.0973));
    q += dot(q, q.yxz + 33.33);
    return fract((q.x + q.y) * q.z);
}
// Smooth from 0 to 1 over the room, a bump to each unit.
fn lumps(p: vec3<f32>) -> f32 {
    let i = floor(p);
    let f = fract(p);
    let u = f * f * (3.0 - 2.0 * f);
    let a = mix(mix(dice3(i), dice3(i + vec3<f32>(1.0, 0.0, 0.0)), u.x), mix(dice3(i + vec3<f32>(0.0, 1.0, 0.0)), dice3(i + vec3<f32>(1.0, 1.0, 0.0)), u.x), u.y);
    let b = mix(mix(dice3(i + vec3<f32>(0.0, 0.0, 1.0)), dice3(i + vec3<f32>(1.0, 0.0, 1.0)), u.x), mix(dice3(i + vec3<f32>(0.0, 1.0, 1.0)), dice3(i + vec3<f32>(1.0, 1.0, 1.0)), u.x), u.y);
    return mix(a, b, u.z);
}

// Whether it is of what breaks in blocks.
fn in_blocks(what: u32) -> bool {
    if (what >= 96u) { return false; }
    return ((u32(numbers.blocks[what / 24u] + 0.5) >> (what % 24u)) & 1u) != 0u;
}

// Whether it has rooms, as the game says (`Sprite.rooms`): a house, however low, is no wall and no fence.
fn housed(v: Varying) -> bool { return ((v.what.w >> 9u) & 1u) != 0u; }

// Whether it is a wall of stone, which fills its tile and is masonry all through: no higher than this, in tiles.
const WALL_HIGH: f32 = 2.2;
const WALL_HALF: f32 = 0.46;
const COURSE: vec3<f32> = vec3<f32>(0.15, 0.15, 0.115);
// And whether it is no higher than a palisade: that is a row of stakes, while a house and a tower have rooms.
const FENCE_HIGH: f32 = 1.3;
fn fenced(v: Varying) -> bool { return !housed(v) && !in_blocks(v.what.x) && f32((v.what.w >> 18u) & 63u) / 8.0 < FENCE_HIGH; }
fn walled(v: Varying) -> bool { return !housed(v) && in_blocks(v.what.x) && f32((v.what.w >> 18u) & 63u) / 8.0 < WALL_HIGH; }

// How high a broken wall still stands over a place of its tile: bitten deepest in the middle, ragged all along. All that
// is over that has fallen and all that is under it stands, so that nothing hangs in the air.
fn crest(at: vec2<f32>, gone: f32, which: f32, high: f32) -> f32 {
    let p = at * 3.1 + which * 0.37;
    let i = floor(p);
    let f = fract(p);
    let u = f * f * (3.0 - 2.0 * f);
    let wave = mix(mix(dice3(vec3<f32>(i, which)), dice3(vec3<f32>(i + vec2<f32>(1.0, 0.0), which)), u.x), mix(dice3(vec3<f32>(i + vec2<f32>(0.0, 1.0), which)), dice3(vec3<f32>(i + vec2<f32>(1.0, 1.0), which)), u.x), u.y);
    let bite = 1.0 - smoothstep(0.06, 0.60, length(at));
    return high * (1.05 - pow(gone, 0.88) * (0.40 + 0.30 * bite + 0.42 * wave));
}

// How high the walk on such a wall lies, as a share of its height. Up to there it is masonry all through; over it are only
// its parapets, four merlons to a tile.
const WALK: f32 = 0.81;
const MERLON: f32 = 0.25;

// The same for one block of it: how much wall is left over that, as a share of its height. A merlon goes whole.
fn bears(at: vec3<f32>, gone: f32, which: f32, high: f32, inside: bool) -> f32 {
    if (at.z > WALK * high + 0.03) {
        let one = floor(at.xy / MERLON);
        return (crest((one + 0.5) * MERLON, gone, which, high) + 0.30 * (dice3(vec3<f32>(one, which)) - 0.35) * min(gone * 4.0, 1.0)) / high - 0.90;
    }
    let row = floor(at.z / COURSE.z);
    let slip = 0.5 * (row - 2.0 * floor(row * 0.5));
    let cell = floor(at.xy / COURSE.xy + slip);
    let own_ = dice3(vec3<f32>(cell, row) + which) - 0.5;
    if (inside) {
        // Its edges are knocked off, those of one block more than those of another.
        let off = abs(vec3<f32>(at.xy / COURSE.xy + slip, at.z / COURSE.z) - vec3<f32>(cell, row) - 0.5);
        let two = off.x + off.y + off.z - min(off.x, min(off.y, off.z));
        if (two > 0.95 - 0.16 * fract(own_ * 5.3 + 2.0) * (0.4 + 0.6 * lumps(at * 21.0))) { return -0.01; }
    }
    // Here and there one has been knocked out of its face.
    if (row > 0.5 && own_ > 0.5 - 0.11 * smoothstep(0.02, 0.16, gone) - 0.22 * smoothstep(0.16, 0.60, gone)) { return -0.02; }
    // Its faces are knocked off first. The heart of it bears its walk until all of it comes down: whoever is up there stands.
    let mid = (cell + 0.5 - slip) * COURSE.xy;
    let heart = smoothstep(0.10, 0.24, WALL_HALF - max(abs(mid.x), abs(mid.y)) + 0.06 * own_);
    let stands = crest(mid, gone, which, high) - 0.42 * gone * high * dice3(vec3<f32>(floor(mid.xy * 3.7 + which), which));
    return (mix(stands, max(stands, 1.05 * high), heart) + 0.16 * own_ * min(gone * 4.0, 1.0) - (row + 0.5) * COURSE.z) / high;
}

// The blocks it breaks in, in tiles: of masonry, of a house's stone, and split timber, which has no courses.
fn grain_of(v: Varying) -> vec3<f32> {
    if (walled(v)) { return COURSE; }
    return select(vec3<f32>(0.095, 0.095, 0.26), vec3<f32>(0.21, 0.21, 0.115), in_blocks(v.what.x));
}

// What grows in it: the crowns of its trees and what stands on its field.
fn grown(v: Varying) -> bool { return any(abs(numbers.worn.yzw - f32(v.what.x) - 1.0) < vec3<f32>(0.5)) || (v.what.y & 240u) == 16u || is_crop(v.what.y); }
// How much is left there of what grows: it goes in patches, trodden down or burnt.
fn trodden(v: Varying, gone: f32) -> f32 {
    let which = f32((v.what.w >> 10u) & 255u);
    if (is_crop(v.what.y)) { return lumps(vec3<f32>(v.world.xy * 1.7 + which, which)) + 0.34 * (lumps(vec3<f32>(v.world.xy * 7.0, which)) - 0.5) - 1.05 * pow(gone, 0.85); }
    return lumps(v.world * 3.7 + which) + 0.42 * (lumps(v.world * 13.0) - 0.5) - 0.98 * pow(gone, 0.9);
}
// Through what is left of a crown one sees its twigs.
fn twigs(v: Varying) -> vec4<f32> {
    let burnt = ((v.what.w >> 25u) & 1u) != 0u;
    let deep = v.world - to_eye() * 0.05;
    let one = 1.0 - smoothstep(0.02, 0.07, abs(lumps(deep * vec3<f32>(15.0, 15.0, 9.0)) - 0.5));
    let two = 1.0 - smoothstep(0.02, 0.09, abs(lumps(deep.yzx * vec3<f32>(19.0, 11.0, 19.0) + 4.0) - 0.5));
    let bark = max(one, two);
    let c = mix(select(vec3<f32>(0.090, 0.085, 0.056), vec3<f32>(0.016, 0.013, 0.010), burnt), select(vec3<f32>(0.20, 0.150, 0.100), vec3<f32>(0.055, 0.045, 0.036), burnt), bark);
    var u = v;
    u.what.y = 0u;
    return shone(u, c, c, normalize(v.n.xyz + to_eye() * 0.4), mix(0.45, 0.8, bark), over_ridge(v.dark.x) * v.own.a * bark * 0.7, min(v.tint.a, 1.0) * door_cover(v.at.xy));
}

// Whether it is a roof: a skin that lies aslant over a room, whatever it is laid of. It loses its tiles in holes, and
// through them one sees the laths and rafters that bore it, and the dark of the room under them.
fn roofed(v: Varying) -> bool { return abs(v.n.z) > 0.14 && abs(v.n.z) < 0.97 && !walled(v) && !fenced(v) && !grown(v) && (!housed(v) || v.world.z > min(0.35 * f32((v.what.w >> 18u) & 63u) / 8.0, 0.55)) && (v.what.y & 2u) == 0u; }
const TILE_: vec3<f32> = vec3<f32>(0.075, 0.075, 0.055);
fn covers(at: vec3<f32>, gone: f32, which: f32, high: f32) -> f32 {
    let row = floor(at.z / TILE_.z);
    let cell = vec3<f32>(floor(at.xy / TILE_.xy + 0.5 * (row - 2.0 * floor(row * 0.5))), row);
    let mid = (cell + 0.5) * TILE_;
    let broad = clamp((lumps(mid * 2.7 + which * 0.61) - 0.5) * 1.7 + 0.5, 0.0, 1.0);
    let fine = lumps(mid * 8.3 + which);
    return 0.52 * broad + 0.16 * fine + 0.30 * (1.0 - clamp(mid.z / high, 0.0, 1.0)) + 0.10 * (dice3(cell + which) - 0.5) - 0.90 * pow(gone, 1.06);
}

// What is seen through a hole in a roof: laths close under the tiles, rafters under those, and the room below.
fn attic(v: Varying) -> vec4<f32> {
    let burnt = ((v.what.w >> 25u) & 1u) != 0u;
    let along = -to_eye();
    let n0 = normalize(v.n.xyz);
    let sinks = max(dot(along, -n0), 0.25);
    let level_ = normalize(vec2<f32>(-n0.y, n0.x) + vec2<f32>(0.0001, 0.0));
    let to_us = v.world + along * (0.020 / sinks);
    let under = v.world + along * (0.060 / sinks);
    let deep = v.world + along * (0.340 / sinks);
    // They lie as far apart on a low roof as on a steep one.
    let every = 0.112 * max(length(n0.xy), 0.2);
    let lath = 1.0 - smoothstep(0.24, 0.32, abs(fract(to_us.z / every + 0.12 * lumps(to_us * 5.0)) - 0.5) * 2.0);
    let one = floor(to_us.z / every) * 7.0 + floor(dot(to_us.xy, level_) / 0.21);
    let whole = step(0.42, dice3(vec3<f32>(one, floor(v.world.x * 0.7), 3.0)));
    let where_ = dot(under.xy, level_) / 0.165;
    let rafter = 1.0 - smoothstep(0.30, 0.38, abs(fract(where_) - 0.5) * 2.0);
    let fibre = lumps(v.world * vec3<f32>(46.0, 46.0, 14.0));
    let wood = select(vec3<f32>(0.30, 0.215, 0.135), vec3<f32>(0.050, 0.036, 0.026), burnt) * (0.55 + 0.80 * fibre);
    // The room: brown and dim, with what fell in lying about.
    var c = select(vec3<f32>(0.105, 0.080, 0.062), vec3<f32>(0.020, 0.015, 0.012), burnt) * (0.55 + 0.9 * lumps(deep * 9.0));
    var out_ = 0.35;
    if (rafter > 0.0) { c = mix(c, wood * 0.62, rafter); out_ = mix(out_, 0.62, rafter); }
    if (lath * whole > 0.0) { c = mix(c, wood * 0.92, lath * whole); out_ = mix(out_, 0.80, lath * whole); }
    var u = v;
    u.what.y = 0u;
    let shown_ = max(rafter, lath * whole);
    return shone(u, c, c, normalize(n0 + vec3<f32>(fibre - 0.5, 0.5 - fibre, 0.2) * 0.5), out_, over_ridge(v.dark.x) * v.own.a * shown_ * 0.8, min(v.tint.a, 1.0) * door_cover(v.at.xy));
}

// The walls of a house are broken through as well: where a hole is in them, 0 or less, by whole blocks. Only what is laid of
// blocks has any; split timber goes by its posts.
fn pierced(v: Varying) -> f32 {
    let gone = f32((v.what.w >> 2u) & 127u) / 100.0;
    if (gone < 0.20 || !in_blocks(v.what.x) || abs(v.n.z) > 0.14 || walled(v) || (v.what.y & 2u) != 0u) { return 1.0; }
    let which = f32((v.what.w >> 10u) & 255u);
    let block = grain_of(v) * vec3<f32>(0.62, 0.62, 0.8);
    let row = floor(v.world.z / block.z);
    let cell = vec3<f32>(floor(v.world.xy / block.xy + 0.5 * (row - 2.0 * floor(row * 0.5))), row);
    let mid = (cell + 0.5) * block;
    let broad = clamp((lumps(mid * 2.9 + which * 0.83 + 4.0) - 0.5) * 1.8 + 0.5, 0.0, 1.0);
    return broad + 0.16 * (dice3(cell + which) - 0.5) - 0.34 * smoothstep(0.20, 0.62, gone);
}
// What is seen through such a hole: the thickness of the wall at its rim, and behind it the room.
fn hollow(v: Varying, by: f32) -> vec4<f32> {
    let burnt = ((v.what.w >> 25u) & 1u) != 0u;
    let deep = v.world - to_eye() * 0.30;
    let rim = smoothstep(-0.13, -0.015, by);
    let fine = lumps(v.world * 34.0);
    let room = select(vec3<f32>(0.150, 0.120, 0.096), vec3<f32>(0.030, 0.022, 0.017), burnt) * (0.45 + 1.1 * lumps(deep * 9.0));
    let core = select(vec3<f32>(0.26, 0.24, 0.21), vec3<f32>(0.055, 0.048, 0.042), burnt) * (0.55 + 0.8 * fine);
    var u = v;
    u.what.y = 0u;
    let c = mix(room, core, rim);
    return shone(u, c, c, normalize(v.n.xyz + (vec3<f32>(fine, 1.0 - fine, 0.6) - 0.5) * 0.9), mix(0.60, 0.85, rim), over_ridge(v.dark.x) * v.own.a * rim * 0.6, min(v.tint.a, 1.0) * door_cover(v.at.xy));
}

// How far a place lies over what is left of something that comes down; 0 or less where that still stands.
fn sunk(v: Varying, at: vec3<f32>) -> f32 {
    let stands = f32(v.what.w >> 26u) / 63.0;
    if (stands >= 1.0) { return 0.0; }
    let which = f32((v.what.w >> 10u) & 255u);
    let high = f32((v.what.w >> 18u) & 63u) / 8.0;
    let block = grain_of(v);
    if (fenced(v)) {
        // Stakes go one by one, each of them whole.
        return select(0.0, 0.5, dice3(vec3<f32>(floor(at.xy / block.xy), which + 3.1)) + 0.12 > stands);
    }
    // Not planed off: one corner goes before the other, and nothing is left standing thin as a needle.
    let bites = 0.62 * (lumps(vec3<f32>(at.xy * 1.9 + which * 1.7, which)) - 0.5) + 0.13 * (dice3(vec3<f32>(floor(at.xy / 0.23), which + 5.7)) - 0.5);
    let level = stands * high + bites * high * min(4.0 * stands * (1.0 - stands), 1.0);
    return (floor(at.z / block.z) + 0.5) * block.z + 0.10 * (dice3(floor(at / block) + which) - 0.5) - level;
}

// What was knocked out of it near the place that is painted: where, seen from its own foot, and how wide, in tiles.
var<private> pits: array<vec4<f32>, 6>;
var<private> pits_many: i32 = 0;
fn finds_pits(v: Varying) {
    pits_many = 0;
    let many = i32(numbers.grows.y + 0.5);
    for (var k = 0; k < many; k++) {
        let d = numbers.dents[k];
        let off = (d.xy - v.foot) / numbers.sheet.y;
        let at = vec3<f32>(v.world.xy + vec2<f32>(off.x + 2.0 * off.y, 2.0 * off.y - off.x), d.z);
        if (pits_many < 6 && distance(at, v.world) < d.w + 1.3) { pits[pits_many] = vec4<f32>(at, d.w); pits_many++; }
    }
}
// How far a place lies from the nearest of them; less than 0 in one. Whole blocks go, those at its rim here and there.
fn pitted(v: Varying, at: vec3<f32>) -> f32 {
    let block = grain_of(v);
    let row = floor(at.z / block.z);
    let slip = select(0.0, 0.5 * (row - 2.0 * floor(row * 0.5)), in_blocks(v.what.x));
    let cell = vec3<f32>(floor(at.xy / block.xy + slip), row);
    let mid = (cell + 0.5 - vec3<f32>(slip, slip, 0.0)) * block;
    let own_ = 0.80 + 0.40 * dice3(cell + 7.3);
    var out = 1.0;
    for (var k = 0; k < pits_many; k++) { out = min(out, distance(mid, pits[k].xyz) - pits[k].w * own_); }
    return out;
}
// How far the skin beside one is bruised, 0 to 1, and how far a crack runs there that goes out from it.
fn bruised(at: vec3<f32>) -> vec2<f32> {
    var out = vec2<f32>(0.0);
    for (var k = 0; k < pits_many; k++) {
        let off = at - pits[k].xyz;
        let far = length(off) / pits[k].w;
        let round_ = atan2(off.z, off.x - off.y) * 1.114 + 0.55 * (lumps(at * 11.0) - 0.5) + pits[k].x;
        let ray = abs(fract(round_) - 0.5);
        let long = 1.45 + 0.9 * dice3(vec3<f32>(floor(round_), 3.0, 5.0));
        out = max(out, vec2<f32>(1.0 - smoothstep(0.95, 1.75, far), (1.0 - smoothstep(0.02, 0.055, ray * far)) * (1.0 - smoothstep(long - 0.3, long, far))));
    }
    return out;
}
fn lasts(v: Varying, at: vec3<f32>, deep: f32) -> f32 {
    let left = holds(v, at, deep);
    if (pits_many == 0) { return left; }
    return min(left, pitted(v, at));
}

// How long a place of a breaking shape lasts: less than 0 when it is gone, and how far from what is gone else. It goes in
// blocks, laid as masons lay them, or in splinters where it is of wood.
//
// It is no shell: what is `deep` inside it, in tiles, lasts longer than its skin, so that a hole is a pit in the masonry
// and only from its top down does the open sky come through.
fn holds(v: Varying, at: vec3<f32>, deep: f32) -> f32 {
    let gone = f32((v.what.w >> 2u) & 127u) / 100.0;
    let which = f32((v.what.w >> 10u) & 255u);
    let high = f32((v.what.w >> 18u) & 63u) / 8.0;
    let stone = in_blocks(v.what.x);
    let block = grain_of(v);
    // When it comes down it goes course by course from its top: what is over that is no longer its own.
    let over = sunk(v, at);
    if (over > 0.0) { return -over; }
    if (walled(v)) { return select(bears(at, gone, which, high, deep > 0.0), 1.0, gone <= 0.0); }
    if (deep <= 0.0 && housed(v) && grown(v)) { return select(trodden(v, gone), 1.0, gone <= 0.0); }
    if (deep <= 0.0 && roofed(v)) { return select(covers(at, gone, which, high), 1.0, gone <= 0.0); }
    if (!stone) {
        // Timber splits along itself: each stake and post has its own height, and ends in splinters.
        let post = floor(at.xy / block.xy);
        let frays = 0.10 * (dice3(vec3<f32>(floor(at.xy / 0.021), which)) - 0.5);
        let own_ = dice3(vec3<f32>(post, which)) - 0.5;
        let lump = lumps(vec3<f32>((post + 0.5) * block.xy * 2.3, which * 0.37)) - 0.5;
        return 1.02 - (at.z + frays) / high + (0.42 * own_ + 0.50 * lump) * min(gone * 2.5, 1.0) - pow(gone, 0.80) * 0.66 + deep * 0.3;
    }
    var q = at / block;
    let row = floor(q.z);
    q.x += 0.5 * (row % 2.0);
    q.y += 0.5 * (row % 2.0);
    let cell = floor(q);
    let mid = (cell + 0.5) * block;
    let up = clamp(mid.z / high, 0.0, 1.0);
    // It differs along the wall far more than up it: what is above goes before what bears it, and nothing hangs in the air.
    let lump = clamp((lumps(mid * vec3<f32>(2.3, 2.3, 0.55) + which * 0.37) - 0.5) * 1.5 + 0.5, 0.0, 1.0);
    let own_ = dice3(cell + which) - 0.5;
    // At most the greater half goes before it comes down.
    // Deepest in the middle of a section, so that a wall is bitten into and not planed off.
    let bite = 1.0 + select(0.0, 0.30 * (1.0 - smoothstep(0.10, 0.62, length(mid.xy))), high < 4.0);
    let level = pow(gone, 0.80) * 0.82 * bite;
    // Of the crown nothing is left hanging over what has gone from under it.
    let crown = 0.30 * smoothstep(0.74, 0.90, up) * smoothstep(0.40, 0.80, gone);
    return 0.62 * (1.0 - up) + 0.40 * lump + 0.10 * own_ + 0.02 - crown - level + deep * 1.35 * (1.0 - 0.72 * smoothstep(0.35, 0.95, up));
}

// Where the look through a hole comes upon what still stands inside: its place, and how deep that is, or 0 when it goes right through. The
// steps lie where they lie for every surface before the same place, so that all of them show the same inside.
fn within(v: Varying) -> vec4<f32> {
    let along = -to_eye();
    let wall = walled(v);
    let PACE_IN = select(0.060, 0.036, wall);
    let top = WALK * f32((v.what.w >> 18u) & 63u) / 8.0;
    let first = PACE_IN * (1.0 - fract(dot(v.world, along) / PACE_IN));
    // Behind the stake that is broken there is only air.
    let paces = select(select(select(8, 16, pits_many > 0), 2, fenced(v)), 34, wall);
    for (var k = 0; k < paces; k++) {
        let deep = first + f32(k) * PACE_IN;
        let at = v.world + along * deep;
        if (at.z <= 0.0) { break; }
        if (wall && at.z > top) { continue; }
        if (wall && max(abs(at.x), abs(at.y)) > WALL_HALF) { break; }
        if (lasts(v, at, deep) < 0.0) { continue; }
        // Back to where it was struck, between this step and the last.
        var near = max(deep - PACE_IN, 0.0);
        var far = deep;
        for (var n = 0; n < 5; n++) {
            let mid = 0.5 * (near + far);
            let there = v.world + along * mid;
            if ((!wall || there.z <= top) && lasts(v, there, mid) >= 0.0) { far = mid; } else { near = mid; }
        }
        let hit = v.world + along * far;
        // Upon its walk lie the flagstones, which are seen by themselves.
        if (wall && hit.z > top - 0.012) { break; }
        return vec4<f32>(hit, max(far, 0.001));
    }
    return vec4<f32>(0.0);
}

// Whether the sun comes to a place inside, over what still stands.
fn sun_in(v: Varying, from_: vec3<f32>) -> f32 {
    let sun = to_sun();
    for (var k = 1; k <= 5; k++) {
        let at = from_ + sun * (f32(k) * 0.085);
        if (max(abs(at.x), abs(at.y)) > WALL_HALF || at.z > WALK * f32((v.what.w >> 18u) & 63u) / 8.0) { return 1.0; }
        if (lasts(v, at, 0.1) >= 0.0) { return 0.0; }
    }
    return 1.0;
}

// The inside of a house or a tower through a hole: broken edges of the wall or the roof, and behind them the dark of a room,
// with a rafter here and there that still has a little light.
fn roomed(v: Varying, hit: vec3<f32>, deep: f32) -> vec4<f32> {
    let fibre = lumps(hit * vec3<f32>(40.0, 40.0, 9.0));
    let masonry = in_blocks(v.what.x) && v.n.z < 0.35;
    let slant = select(hit.x, hit.y, abs(v.n.x) > abs(v.n.y));
    let rafter = select(smoothstep(0.30, 0.38, abs(fract(slant / 0.20) - 0.5)), 0.0, masonry);
    let edge = exp(-deep / 0.07);
    // Broken by blows the timber is pale where it split and the room behind has the day in it; burnt it is black.
    let burnt = ((v.what.w >> 25u) & 1u) != 0u;
    let stuff_ = select(select(vec3<f32>(0.30, 0.225, 0.15), vec3<f32>(0.120, 0.082, 0.052), burnt), vec3<f32>(0.20, 0.19, 0.175), masonry);
    var c = stuff_ * (0.45 + 1.1 * fibre) * (select(0.34, 0.10, burnt) + 0.62 * edge + 0.42 * rafter * exp(-deep / 0.30));
    // Where a stone went through the boards are split pale.
    if (!burnt && pits_many > 0 && pitted(v, hit) < 0.10) { c = mix(c, vec3<f32>(0.25, 0.17, 0.095) * (0.25 + 1.2 * fibre), 0.8 * exp(-deep / 0.22)); }
    let n = normalize(to_eye() + vec3<f32>(fibre - 0.5, 0.5 - fibre, 0.3) * 0.8);
    var u = v;
    u.what.y = 0u;
    return shone(u, c, c, n, 0.55, over_ridge(v.dark.x) * v.own.a * edge, min(v.tint.a, 1.0) * door_cover(v.at.xy));
}

// The broken inside of it: the sides of the blocks that still stand, or split timber. It goes by the place alone, whichever
// surface it is seen through.
fn cored(v: Varying, hit: vec3<f32>, deep: f32) -> vec4<f32> {
    let burnt = ((v.what.w >> 25u) & 1u) != 0u;
    // A gatehouse or a tower of a wall that is knocked open shows its masonry, as the wall beside it does; a house, or what
    // burned, shows the dark of its rooms.
    if (!walled(v) && !fenced(v) && (burnt || !in_blocks(v.what.x))) { return roomed(v, hit, deep); }
    let stone = in_blocks(v.what.x);
    let size = grain_of(v);
    let eye = to_eye();
    let row = floor(hit.z / size.z);
    let slip = select(0.0, 0.5 * (row - 2.0 * floor(row * 0.5)), stone);
    // A little toward the eye it is still outside: the side that lies nearest is the one that is seen.
    let q = vec3<f32>(hit.xy / size.xy + slip, hit.z / size.z);
    let f = fract(q);
    let to_side = select(f, 1.0 - f, eye > vec3<f32>(0.0)) * size / max(abs(eye), vec3<f32>(0.05));
    var n = vec3<f32>(0.0, 0.0, 1.0);
    if (min(to_side.x, to_side.y) < to_side.z) { n = select(vec3<f32>(0.0, sign(eye.y), 0.0), vec3<f32>(sign(eye.x), 0.0, 0.0), to_side.x < to_side.y); }
    let cell = floor(q);
    let own_ = dice3(cell + 7.3);
    let broad = lumps(hit * 9.0);
    let fine = lumps(hit * 34.0);
    let bent = vec3<f32>(broad, lumps(hit.yzx * 9.0 + 5.0), lumps(hit.zxy * 9.0 + 9.0)) - 0.5 + 0.7 * (vec3<f32>(fine, lumps(hit.yzx * 34.0), lumps(hit.zxy * 34.0)) - 0.5);
    // How far a place is from the nearest joint, on the two ways along the side.
    let off = (0.5 - abs(f - 0.5)) * size + abs(n) * 9.0;
    let joint = smoothstep(0.0, 0.016, min(off.x, min(off.y, off.z)));
    let high = f32((v.what.w >> 18u) & 63u) / 8.0;
    var c = vec3<f32>(0.0);
    var open = 0.0;
    let burning = ((v.what.w >> 25u) & 1u) != 0u;
    if (stone) {
        let red = f32(v.what.x) + 0.5 >= numbers.sheet.x;
        // The colour its own pale stone has from afar, warmer and cooler from block to block; old mortar between.
        // A face broken by blows is fresh pale stone, brighter than the weathered outside.
        c = as_light(textureSampleLevel(stuff, door_round, vec2<f32>(0.5), select(0u, u32(numbers.sheet.x + 0.5), red), 9.0).rgb) * v.tint.rgb;
        c *= mix(vec3<f32>(1.02, 0.96, 0.88), vec3<f32>(0.92, 0.97, 1.02), own_) * (0.62 + 0.50 * fract(own_ * 7.7)) * (0.60 + 0.50 * broad + 0.40 * fine);
        c *= mix(select(0.62, 0.42, burning), 1.0, joint);
        // A side is darkest at its foot, where it meets the next block.
        open = select(mix(0.42, 0.78, smoothstep(0.0, 0.8, f.z)), 0.92, n.z > 0.5);
        if (!burning) { open = max(open, 0.85); }
        n = normalize(n + bent * 0.85 + 0.30 * (vec3<f32>(fract(own_ * 13.0), fract(own_ * 29.0), 0.5) - 0.5));
    } else {
        let fibre = lumps(hit * vec3<f32>(60.0, 60.0, 6.0));
        // Raw timber inside a blow-break is pale; burnt timber is near black.
        c = select(vec3<f32>(0.52, 0.40, 0.26) * (0.75 + 0.55 * fibre) * (0.9 + 0.2 * own_), vec3<f32>(0.115, 0.078, 0.048) * (0.45 + 1.1 * fibre) * (0.9 + 0.2 * own_), burning);
        open = select(0.8, 0.55, burning);
        n = normalize(eye * vec3<f32>(1.0, 1.0, 0.4) + vec3<f32>(fibre - 0.5, own_ - 0.5, 0.0) * 1.4);
    }
    if (!burning) {
        // Inside a blow-break the new face is fresh stone or raw timber, never a dark hole.
        let fresh = select(vec3<f32>(0.62, 0.50, 0.34), vec3<f32>(0.31, 0.29, 0.255), stone);
        c = mix(c, fresh * select(1.0, 0.70 + 0.6 * fine, stone), select(0.40, 0.68, stone));
        // The heart of a wall is rubble and old mortar, duller than its dressed walk.
        if (stone) { c *= 0.60; }
    }
    let a = min(v.tint.a, 1.0) * door_cover(v.at.xy);
    var sun_ = over_ridge(0.10) * v.own.a;
    if (walled(v) && sun_ > 0.0) { sun_ *= sun_in(v, hit + n * 0.02); }
    // Within a gatehouse it is the rough heart of the wall behind the dressed face: in its shade, darker the deeper.
    if (!walled(v) && !fenced(v)) {
        let shade = exp(-deep / 0.16);
        c *= select(0.62 + 0.30 * shade, 0.30 + 0.26 * shade, burning);
        // Where a stone went in it is fresh, and open to the day.
        if (!burning && pits_many > 0 && pitted(v, hit) < 0.10) { c *= 1.75; open = max(open, 0.95); sun_ *= 1.6; }
        open *= select(0.80 + 0.20 * shade, 0.55 + 0.35 * shade, burning);
        sun_ *= 0.55 * shade;
    }
    var u = v;
    u.what.y = 0u;
    return shone(u, c, c, n, open, sun_, a);
}

// What breaks by blows is fresh where it broke: paler stone and raw timber in the same light, cracked but
// never black. Only what burns (a glowing break) chars dark along its edges and smoulders; its insides are dark.
fn scarred(c: vec4<f32>, left: f32, v: Varying, inside: bool) -> vec4<f32> {
    let gone = f32((v.what.w >> 2u) & 127u) / 100.0;
    let stone = in_blocks(v.what.x);
    let hurt = smoothstep(0.02, 0.45, gone);
    let grime = lumps(v.world * 3.1);
    let edge = 1.0 - smoothstep(0.0, 0.16, left);
    let burning = ((v.what.w >> 25u) & 1u) != 0u;
    var k = 1.0;
    if (burning) {
        k = 1.0 - (select(0.66, 0.20, stone) * edge + 0.18 * grime) * hurt;
    } else if (stone) {
        k = 1.0 + 0.25 * edge * hurt;
    } else {
        k = 1.0 - (0.05 * edge + 0.10 * grime) * hurt;
    }
    // Where wood has just split it is pale.
    if (!stone) { k += 0.75 * hurt * (1.0 - smoothstep(0.0, 0.05, left)) * (1.0 - 0.5 * grime); }
    if (inside) { k *= select(select(0.85, 1.06, stone), select(0.42, 0.80, stone), burning); }
    // Tiles do not split pale: beside a hole they lie loose, in its shade.
    if (roofed(v) && !burning) { return vec4<f32>(c.rgb * (1.0 - 0.45 * hurt * (1.0 - smoothstep(0.0, 0.035, left))) * (1.0 - 0.16 * hurt * grime), c.a); }
    // Cracks run through what still stands, the more the nearer to where it broke.
    let runs = abs(lumps(v.world * vec3<f32>(3.4, 3.4, 2.1) + 11.0) + 0.22 * lumps(v.world * 13.0) - 0.61);
    if (stone) { k *= 1.0 - select(0.38, 0.72, burning) * (1.0 - smoothstep(0.006, 0.026, runs)) * smoothstep(0.05, 0.20, gone) * (1.0 - smoothstep(0.25, 0.70, left)); }
    // The fire eats on in thin lines that creep, not over whole blocks.
    let eats = lumps(v.world * 7.7 + vec3<f32>(0.0, 0.0, -door.time * 0.16));
    let line = 1.0 - smoothstep(0.0, 0.055, abs(eats - 0.5));
    let glows = select(1.0, 0.0, stone || ((v.what.w >> 25u) & 1u) == 0u) * smoothstep(0.20, 0.50, gone) * edge * edge * line * smoothstep(0.40, 0.62, grime) * (0.75 + 0.25 * sin(door.time * 5.0 + grime * 30.0));
    var rgb = c.rgb * k;
    if (!burning) {
        // Fresh stone and raw timber only at the broken edges, a hand wide, in their own texture and light:
        // nowhere else is the face changed, and nothing of it falls to black.
        let fresh = select(vec3<f32>(0.62, 0.50, 0.34), vec3<f32>(0.42, 0.40, 0.36), stone);
        rgb = mix(rgb, fresh * c.a, hurt * edge * 0.5);
    }
    return vec4<f32>(rgb + vec3<f32>(1.0, 0.33, 0.06) * glows * 0.95 * c.a, c.a);
}

@fragment
fn fs(seen: Varying, @builtin(front_facing) front: bool) -> @location(0) vec4<f32> {
    var v = seen;
    let dx = dpdx(v.uv);
    let dy = dpdy(v.uv);
    let wx = dpdx(v.world);
    let wy = dpdy(v.world);
    // Whoever stands behind it is seen through a round opening in it.
    var left_ = v.at.w;
    let spots_ = i32(numbers.more.y + 0.5);
    for (var k = 0; k < 8; k++) {
        if (k >= spots_ || left_ <= 0.0) { break; }
        let who = numbers.spots[k];
        if (v.position.z >= how_deep(who.xy, who.z) - 0.0004) { continue; }
        let d = (v.at.xy - on_screen(who.xy)) / door.zoom + vec2<f32>(0.0, who.z + 9.0);
        // Round a crowd it is as wide as the crowd.
        let more_ = max(-who.w, 0.0);
        let out_ = smoothstep(17.0 + more_, 34.0 + more_ * 1.25, length(d * vec2<f32>(1.0, 1.0 + 0.35 * step(1.0, more_))));
        // Before one it goes on to be made out; before a crowd it is gone but for a low stub, and that softly.
        if (more_ < 1.0) { left_ = min(left_, 0.10 + 0.90 * out_); continue; }
        let stub = 1.0 - smoothstep(0.12, 0.20, v.at.z);
        left_ = min(left_, 1.0 - opened(numbers.turns[k / 4][k % 4]) * (1.0 - out_) * (1.0 - stub));
    }
    if (left_ < 0.995 && sieve(v.position.xy) >= left_) { discard; }
    if ((v.what.w & 2u) == 0u) { return painted(v, dx, dy, wx, wy); }
    finds_pits(v);
    let left = lasts(v, v.world, 0.0);
    // A wall is full: one never looks at its skin from within.
    if (!front && walled(v)) { discard; }
    if (left < 0.0) {
        // Of cloth that hung there nothing is left, and it has no inside.
        if (!front || (v.what.y & 2u) != 0u) { discard; }
        if (housed(v) && grown(v)) { if (is_crop(v.what.y)) { discard; } return twigs(v); }
        if (roofed(v) && sunk(v, v.world) <= 0.0) { return attic(v); }
        let hit = within(v);
        if (hit.w <= 0.0) { discard; }
        return cored(v, hit.xyz, hit.w);
    }
    let hole = pierced(v);
    if (front && hole < 0.0) { return hollow(v, hole); }
    if (!front) { v.n = vec4<f32>(-v.n.xyz, v.n.w * select(0.6, 0.85, in_blocks(v.what.x))); }
    var skin = painted(v, dx, dy, wx, wy);
    if (pits_many > 0 && front) {
        // About a hole the skin is chipped pale and cracked.
        let b = bruised(v.world);
        let light_ = dot(skin.rgb, vec3<f32>(0.3, 0.6, 0.1));
        // Split boards are pale however dark they were tarred.
        let raw = select(vec3<f32>(0.115, 0.080, 0.046), vec3<f32>(0.0), in_blocks(v.what.x));
        let pale = max(mix(skin.rgb, vec3<f32>(light_) * vec3<f32>(1.06, 1.0, 0.90), 0.6) * 1.5, raw);
        skin = vec4<f32>(mix(skin.rgb, pale, b.x * (0.35 + 0.65 * smoothstep(0.35, 0.65, lumps(v.world * 23.0)))) * (1.0 - 0.72 * b.y), skin.a);
    }
    return scarred(skin, left, v, !front);
}
