// Shapes that are seen through: near somebody whom nothing may hide, faded, or coming apart.

#include "light.part.wgsl"
#include "lamps.part.wgsl"
#include "leaves.part.wgsl"
#include "crops.part.wgsl"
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

// Whether it is a wall of stone, which fills its tile and is masonry all through: no higher than this, in tiles.
const WALL_HIGH: f32 = 2.2;
const WALL_HALF: f32 = 0.46;
const COURSE: vec3<f32> = vec3<f32>(0.15, 0.15, 0.115);
fn walled(v: Varying) -> bool { return in_blocks(v.what.x) && f32((v.what.w >> 18u) & 63u) / 8.0 < WALL_HIGH; }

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

// The same for one block of it: how much wall is left over that, as a share of its height.
fn bears(at: vec3<f32>, gone: f32, which: f32, high: f32) -> f32 {
    let row = floor(at.z / COURSE.z);
    let slip = 0.5 * (row - 2.0 * floor(row * 0.5));
    let cell = floor(at.xy / COURSE.xy + slip);
    let own_ = dice3(vec3<f32>(cell, row) + which) - 0.5;
    // Here and there one has been knocked out of its face.
    if (row > 0.5 && own_ > 0.5 - 0.11 * smoothstep(0.02, 0.16, gone)) { return -0.02; }
    return (crest((cell + 0.5 - slip) * COURSE.xy, gone, which, high) + 0.16 * own_ * min(gone * 4.0, 1.0) - (row + 0.5) * COURSE.z) / high;
}

// How long a place of a breaking shape lasts: less than 0 when it is gone, and how far from what is gone else. It goes in
// blocks, laid as masons lay them, or in splinters where it is of wood.
//
// It is no shell: what is `deep` inside it, in tiles, lasts longer than its skin, so that a hole is a pit in the masonry
// and only from its top down does the open sky come through.
fn lasts(v: Varying, at: vec3<f32>, deep: f32) -> f32 {
    let gone = f32((v.what.w >> 2u) & 255u) / 100.0;
    let which = f32((v.what.w >> 10u) & 255u);
    let high = f32((v.what.w >> 18u) & 63u) / 8.0;
    let stone = in_blocks(v.what.x);
    let block = select(vec3<f32>(0.075, 0.075, 0.26), vec3<f32>(0.21, 0.21, 0.115), stone);
    // When it comes down it goes course by course from its top: what is over that is no longer its own.
    let stands = f32(v.what.w >> 26u) / 63.0;
    if (stands < 1.0) {
        let over = (floor(at.z / block.z) + 0.5) * block.z + 0.10 * (dice3(floor(at / block) + which) - 0.5) - stands * high;
        if (over > 0.0) { return -over; }
    }
    if (walled(v)) { return select(bears(at, gone, which, high), 1.0, gone <= 0.0); }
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
    let bite = 1.0 + select(0.0, 0.30 * (1.0 - smoothstep(0.10, 0.62, length(mid.xy))), stone && high < 4.0);
    let level = pow(gone, 0.80) * select(0.68, 0.82, stone) * bite;
    // Of the crown nothing is left hanging over what has gone from under it.
    let crown = 0.30 * smoothstep(0.74, 0.90, up) * smoothstep(0.40, 0.80, gone);
    return 0.62 * (1.0 - up) + 0.40 * lump + 0.10 * own_ + 0.02 - crown - level + deep * select(0.95, 1.35, stone) * (1.0 - 0.72 * smoothstep(0.35, 0.95, up));
}

// Where the look through a hole comes upon what still stands inside: its place, and how deep that lies, or less than 0.
const INTO: i32 = 9;
const PACE_IN: f32 = 0.050;
fn within(v: Varying) -> vec4<f32> {
    let along = -to_eye();
    if (walled(v)) {
        for (var k = 1; k <= 16; k++) {
            let deep = f32(k) * 0.070;
            let at = v.world + along * deep;
            if (max(abs(at.x), abs(at.y)) > WALL_HALF || at.z <= 0.0) { break; }
            if (lasts(v, at, deep) < 0.0) { continue; }
            // Back to where it was struck, between this step and the last.
            var near = deep - 0.070;
            var far = deep;
            for (var n = 0; n < 5; n++) {
                let mid = 0.5 * (near + far);
                if (lasts(v, v.world + along * mid, mid) >= 0.0) { far = mid; } else { near = mid; }
            }
            return vec4<f32>(v.world + along * far, min(far, f32(INTO) * PACE_IN) * 0.5);
        }
        return vec4<f32>(0.0, 0.0, 0.0, -1.0);
    }
    for (var k = 1; k <= INTO; k++) {
        let deep = f32(k) * PACE_IN;
        let at = v.world + along * deep;
        if (at.z <= 0.02) { return vec4<f32>(at, deep); }
        if (lasts(v, at, deep) >= 0.0) { return vec4<f32>(at, deep); }
    }
    return vec4<f32>(0.0, 0.0, 0.0, -1.0);
}

// The broken inside of it: blocks laid without order, or split timber, each turned a little its own way.
fn cored(seen: Varying, hit: vec4<f32>, dx: vec2<f32>, dy: vec2<f32>, wx: vec3<f32>, wy: vec3<f32>) -> vec4<f32> {
    var v = seen;
    let stone = in_blocks(v.what.x);
    let size = select(vec3<f32>(0.06, 0.06, 0.22), vec3<f32>(0.15, 0.15, 0.10), stone);
    let cell = floor(hit.xyz / size + 0.35 * lumps(hit.xyz * 6.0));
    let some = vec3<f32>(dice3(cell), dice3(cell + 7.3), dice3(cell + 19.1)) - 0.5;
    let top = step(0.62, fract(hit.z / size.z)) * 0.8;
    v.n = vec4<f32>(normalize(to_eye() * vec3<f32>(1.0, 1.0, 0.55) + some * 1.3 + vec3<f32>(0.0, 0.0, top)), v.n.w * mix(1.0, 0.70, hit.w / (f32(INTO) * PACE_IN)));
    // Its stuff lies on it as densely as on its skin.
    let dense = clamp(length(dx) / max(length(wx), 0.00001), 0.2, 6.0);
    v.uv = seen.uv + vec2<f32>(some.x * 2.0 + (hit.x - hit.y) * dense, some.y * 2.0 + hit.z * dense);
    let c = painted(v, dx, dy, wx, wy);
    // Dark in the joints between them.
    let in_ = abs(fract(hit.xyz / size + 0.35 * lumps(hit.xyz * 6.0)) - 0.5);
    let joint = 1.0 - smoothstep(0.36, 0.50, max(in_.z, max(in_.x, in_.y) - 0.04));
    return vec4<f32>(c.rgb * (0.62 + 0.55 * joint) * (1.05 + 0.6 * some.z) * select(1.0, 1.20, walled(v)) * select(vec3<f32>(0.70, 0.62, 0.55), vec3<f32>(0.72, 0.73, 0.74), stone), c.a);
}

// What is broken is dark along its edges, and what is of wood glows there where much of it is gone; its insides are dark.
fn scarred(c: vec4<f32>, left: f32, v: Varying, inside: bool) -> vec4<f32> {
    let gone = f32((v.what.w >> 2u) & 255u) / 100.0;
    let stone = in_blocks(v.what.x);
    let hurt = smoothstep(0.02, 0.45, gone);
    let grime = lumps(v.world * 3.1);
    let edge = 1.0 - smoothstep(0.0, 0.16, left);
    var k = 1.0 - (select(0.66, 0.20, stone) * edge + 0.18 * grime) * hurt;
    if (inside) { k *= select(0.42, 0.80, stone); }
    // Cracks run through what still stands, the more the nearer to where it broke.
    let runs = abs(lumps(v.world * vec3<f32>(3.4, 3.4, 2.1) + 11.0) + 0.22 * lumps(v.world * 13.0) - 0.61);
    if (stone) { k *= 1.0 - 0.72 * (1.0 - smoothstep(0.006, 0.026, runs)) * smoothstep(0.05, 0.20, gone) * (1.0 - smoothstep(0.25, 0.70, left)); }
    // The fire eats on in thin lines that creep, not over whole blocks.
    let eats = lumps(v.world * 7.7 + vec3<f32>(0.0, 0.0, -door.time * 0.16));
    let line = 1.0 - smoothstep(0.0, 0.055, abs(eats - 0.5));
    let glows = select(1.0, 0.0, stone || ((v.what.w >> 25u) & 1u) == 0u) * smoothstep(0.20, 0.50, gone) * edge * edge * line * smoothstep(0.40, 0.62, grime) * (0.75 + 0.25 * sin(door.time * 5.0 + grime * 30.0));
    return vec4<f32>(c.rgb * k + vec3<f32>(1.0, 0.33, 0.06) * glows * 0.95 * c.a, c.a);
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
    let left = lasts(v, v.world, 0.0);
    // A wall is full: one never looks at its skin from within.
    if (!front && walled(v)) { discard; }
    if (left < 0.0) {
        if (!front) { discard; }
        let hit = within(v);
        if (hit.w < 0.0) { discard; }
        return cored(v, hit, dx, dy, wx, wy);
    }
    if (!front) { v.n = vec4<f32>(-v.n.xyz, v.n.w * select(0.6, 0.85, in_blocks(v.what.x))); }
    return scarred(painted(v, dx, dy, wx, wy), left, v, !front);
}
