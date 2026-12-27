// The example's hero: a mesh on fifteen bones, and what he does. Life's part says how bones carry a body and where it
// stands; which bones there are and how he walks, waits and waves is said here. README.md, "People, herds and heroes".

struct Numbers {
    light: vec4<f32>,   // what falls on everything
    key: vec4<f32>,     // the one strong light
    toward: vec4<f32>,  // where that comes from (x right, y up, z to the viewer)
    spare: vec4<f32>,
}
@group(0) @binding(3) var<uniform> numbers: Numbers;
@group(0) @binding(4) var weave: texture_2d_array<f32>;

struct Corner {
    @location(3) p: vec3<f32>,
    @location(4) n: vec4<f32>,  // snorm8, the last how open the sky is
    @location(5) c: vec4<f32>,  // unorm8
    @location(6) b: vec4<u32>,  // u8: its bone, another, and how much of it is the other's
}
struct Out {
    @builtin(position) place: vec4<f32>,
    @location(0) screen: vec2<f32>,
    @location(1) n: vec4<f32>,
    @location(2) c: vec3<f32>,
    @location(3) own: vec3<f32>,
    @location(4) there: vec2<f32>,  // how much of him is there; 1 for his shadow
}

// ---- The bones: the same in every shader that has it. Change it in Life's bones.part.wgsl.txt and run its scripts/parts.mjs.
// A figure's body is a mesh hung on bones, in metres: x to its left, y up, z ahead of it, the ground at 0. The shader says
//   fn pivot(i: i32) -> vec3<f32>    where bone `i` turns, as the mesh stands (20 bones at most)
//   fn parent(i: i32) -> i32         the bone it hangs from, a lower one, or -1
//   fn pose(how: vec4<f32>)          sets `root` and `turn` for what it does: act, how far through, how much its cloth streams, which of many
//   fn once(act: f32) -> bool        whether that is done once, and not round and round
// and calls `stand` before `carried`. A figure's record (`life.Figure`):
struct Figure {
    @location(0) at: vec4<f32>,    // the foot's place, points to a metre, which way it looks (0 to the viewer, turning to the right)
    @location(1) how: vec4<f32>,   // what it does, how far through it is, how much its cloth streams, which of many
    @location(2) tint: vec4<f32>,  // unorm8: multiplied into it, and how much of it is there; with 0 it is its own shadow
    @location(7) from_: vec4<f32>, // what it did before: that, how far, how much; and how much of it is gone (over 1: also in the cloth)
    @location(8) lift: vec2<f32>,  // how far above its place on the ground it stands
}

const TAU: f32 = 6.2831853;
// The camera looks down so that a tile is twice as wide as high.
const DOWN: f32 = 0.5;
const FLAT: f32 = 0.8660254;

// How each bone is turned from how the mesh stands (about x: forward, y: to its left, z: aside), and how far the whole
// body is moved.
var<private> turn: array<vec3<f32>, 20>;
var<private> root: vec3<f32>;

fn about_x(v: vec3<f32>, a: f32) -> vec3<f32> { let c = cos(a); let s = sin(a); return vec3<f32>(v.x, v.y * c - v.z * s, v.y * s + v.z * c); }
fn about_y(v: vec3<f32>, a: f32) -> vec3<f32> { let c = cos(a); let s = sin(a); return vec3<f32>(v.x * c + v.z * s, v.y, v.z * c - v.x * s); }
fn about_z(v: vec3<f32>, a: f32) -> vec3<f32> { let c = cos(a); let s = sin(a); return vec3<f32>(v.x * c - v.y * s, v.x * s + v.y * c, v.z); }
fn bent(v: vec3<f32>, r: vec3<f32>) -> vec3<f32> { return about_y(about_x(about_z(v, r.z), r.x), r.y); }

// A point (w 1) or a direction (w 0) of the mesh, carried by bone `k` and all it hangs from.
fn carried(v: vec4<f32>, k: i32) -> vec3<f32> {
    var p = v.xyz; var i = k;
    for (var n = 0; n < 7; n++) {
        if (i < 0) { break; }
        let c = pivot(i) * v.w;
        p = bent(p - c, turn[i]) + c;
        i = parent(i);
    }
    return p + root * v.w;
}

// Bends the limb that begins at bone `first` so that its third joint comes to `to` (y, z), with the middle one
// forward (`way` 1) or back (-1), and turns what follows by `tip` from how it stood. The body must be posed before.
fn limb(first: i32, to: vec2<f32>, way: f32, out: f32, tip: f32) {
    let up = parent(first);
    var lean = 0.0; var i = up;
    for (var n = 0; n < 4; n++) { if (i < 0) { break; } lean += turn[i].x; i = parent(i); }
    let from_ = carried(vec4<f32>(pivot(first), 1.0), up);
    let a = pivot(first + 1) - pivot(first); let b = pivot(first + 2) - pivot(first + 1);
    let la = length(a.yz); let lb = length(b.yz);
    let v = vec2<f32>(to.y - from_.z, from_.y - to.x);
    let d = clamp(length(v), abs(la - lb) + 0.01, la + lb - 0.004);
    let bend = way * acos(clamp((la * la + d * d - lb * lb) / (2.0 * la * d), -1.0, 1.0));
    let fold = way * (3.14159265 - acos(clamp((la * la + lb * lb - d * d) / (2.0 * la * lb), -1.0, 1.0)));
    let first_to = atan2(v.x, v.y) + bend;
    let a1 = atan2(a.z, -a.y) - first_to - lean;
    let a2 = atan2(b.z, -b.y) - (first_to - fold) - lean - a1;
    turn[first] = vec3<f32>(a1, 0.0, out);
    turn[first + 1] = vec3<f32>(a2, 0.0, 0.0);
    turn[first + 2] = vec3<f32>(tip - a1 - a2 - lean, 0.0, -out);
}
fn ease(x: f32) -> f32 { let t = clamp(x, 0.0, 1.0); return t * t * (3.0 - 2.0 * t); }
fn over(a: f32, b: f32, x: f32) -> f32 { return ease((x - a) / (b - a)); }

// Where a foot is in its step: ahead of the hip, over the ground, and how it tips. `stand` is the share it is on the ground.
fn tread(phase: f32, long: f32, high: f32, stand: f32) -> vec3<f32> {
    let p = fract(phase);
    if (p < stand) { let t = p / stand; return vec3<f32>(mix(0.5, -0.5, t) * long, 0.0, mix(-0.30, 0.0, over(0.0, 0.25, t)) + 0.55 * over(0.65, 1.0, t)); }
    let t = (p - stand) / (1.0 - stand);
    return vec3<f32>(mix(-0.5, 0.5, ease(t)) * long, high * sin(3.14159 * pow(t, 0.8)), mix(0.55, -0.30, ease(t)) + 0.25 * sin(3.14159 * t));
}

// Poses the body as it stood `ago` turns of its step back (0: now), between what it did and what it does.
fn stand(f: Figure, ago: f32) {
    let gone = ease(clamp(f.from_.w - ago * 1.2, 0.0, 1.0));
    var kept: array<vec3<f32>, 20>; var at = vec3<f32>(0.0);
    for (var k = select(0, 1, gone > 0.999); k < 2; k++) {
        var h = f.how;
        if (k == 0) { h = vec4<f32>(f.from_.xyz, h.w); }
        h.y = select(h.y - ago, max(h.y - ago * 0.8, 0.0), once(h.x));
        root = vec3<f32>(0.0);
        for (var i = 0; i < 20; i++) { turn[i] = vec3<f32>(0.0); }
        pose(h);
        if (k == 0) { kept = turn; at = root; }
    }
    if (gone > 0.999) { return; }
    for (var i = 0; i < 20; i++) { turn[i] = mix(kept[i], turn[i], gone); }
    root = mix(at, root, gone);
}

// The land's numbers are of a picture, whose points down are half as far as those across; the door's ground is flat and
// tilts by itself. A floor that is not tilted is as it is painted.
fn laid(p: vec2<f32>) -> vec2<f32> { return vec2<f32>(p.x, p.y / max(length(door.orbit.zw), 0.01)); }
fn on_screen(p: vec2<f32>) -> vec2<f32> { return door_on_screen(vec3<f32>(laid(p), 0.0)); }

// A point or a way of the body as the picture has it (x right, y up, z to the viewer): turned as it looks, and with the ground.
fn faced(f: Figure, v: vec3<f32>) -> vec3<f32> { return about_y(v, f.at.w - atan2(door.orbit.z * 2.0, door.orbit.x)); }

// With no alpha in its tint a record is the shadow of the figure: a point that is `faced`, thrown on the ground by a
// light from `toward`.
fn is_shadow(f: Figure) -> bool { return f.tint.a < 0.01; }
fn thrown(p: vec3<f32>, toward: vec3<f32>) -> vec3<f32> {
    let l = normalize(toward);
    return vec3<f32>(p.x - l.x / max(l.y, 0.55) * p.y, 0.0, p.z - l.z / max(l.y, 0.55) * p.y);
}

// Where on the screen a point that is `faced` is, and how deep, among all that stands on the land. `nth` is its corner's
// number.
fn stood(f: Figure, p: vec3<f32>, nth: u32) -> vec3<f32> {
    let foot = on_screen(f.at.xy) - vec2<f32>(0.0, f.lift.x * door.zoom);
    let s = foot + vec2<f32>(p.x, p.z * DOWN - p.y * FLAT) * f.at.z * door.zoom;
    // Each triangle of a shadow lies under the ones before it, so that no place is darkened twice.
    if (is_shadow(f)) { return vec3<f32>(s, 0.90 + 0.09 * f32(nth) / 65536.0); }
    // Nearer to the viewer is a smaller depth, as the light's part has it (`how_deep`).
    let far = door.box_rect.w / max(door.zoom, 0.0001) * 1.3 + 1800.0;
    let y = dot(door.orbit.zw, laid(f.at.xy)) + (door.origin.y - door.box_rect.y - door.box_rect.w * 0.5) / max(door.zoom, 0.0001);
    return vec3<f32>(s, clamp(0.5 - (y + f.lift.x / 3.0 + 1.5 + (p.z * DOWN + p.y * FLAT / 3.0) * f.at.z) / far, 0.001, 0.999));
}
// ---- End of the bones.

const HIP: i32 = 0; const CHEST: i32 = 1; const HEAD: i32 = 2;
const ARM: i32 = 3; const LEG: i32 = 9;   // the left ones, three bones each; the right ones are 3 further

fn pivot(i: i32) -> vec3<f32> {
    if (i == HIP) { return vec3<f32>(0.0, 0.94, 0.0); }
    if (i == CHEST) { return vec3<f32>(0.0, 1.05, 0.0); }
    if (i == HEAD) { return vec3<f32>(0.0, 1.52, 0.0); }
    let left = (i - 3) % 6 < 3;
    var p = vec3<f32>(0.092, 0.10, 0.0);
    if (i < LEG) {
        switch ((i - 3) % 3) { case 0: { p = vec3<f32>(0.18, 1.41, 0.0); } case 1: { p = vec3<f32>(0.232, 1.13, 0.0); } default: { p = vec3<f32>(0.262, 0.90, 0.02); } }
    } else {
        switch ((i - 3) % 3) { case 0: { p = vec3<f32>(0.080, 0.92, 0.0); } case 1: { p = vec3<f32>(0.088, 0.52, 0.01); } default: {} }
    }
    return vec3<f32>(select(-p.x, p.x, left), p.y, p.z);
}
fn parent(i: i32) -> i32 {
    switch (i) { case 0: { return -1; } case 1, 9, 12: { return HIP; } case 2, 3, 6: { return CHEST; } default: { return i - 1; } }
}
// Acts: 0 he waits, 1 he walks, 2 he waves.
fn once(act: f32) -> bool { return act > 1.5; }

fn leg(first: i32, f: vec3<f32>) { limb(first, vec2<f32>(0.10 + f.y + 0.10 * max(f.z, 0.0), f.x - 0.06 * max(f.z, 0.0)), 1.0, 0.0, f.z); }
fn arm(first: i32, swing: f32, away: f32, fold: f32) {
    let side = select(-1.0, 1.0, first == ARM);
    turn[first] = vec3<f32>(-swing, 0.0, away * side);
    turn[first + 1] = vec3<f32>(-fold, 0.0, 0.0);
}
fn pose(how: vec4<f32>) {
    let a = how.y * TAU;
    let breath = sin(door.time * 1.8 + how.w * 7.0);
    if (how.x > 0.5 && how.x < 1.5) {
        root = vec3<f32>(0.020 * sin(a), -0.045 + 0.022 * cos(2.0 * a + 3.3), 0.0);
        turn[HIP] = vec3<f32>(0.06, 0.18 * cos(a), 0.04 * sin(a));
        turn[CHEST] = vec3<f32>(0.08, -0.34 * cos(a), -0.05 * sin(a));
        turn[HEAD] = vec3<f32>(-0.10, 0.16 * cos(a), 0.0);
        leg(LEG, tread(how.y, 0.78, 0.13, 0.56));
        leg(LEG + 3, tread(how.y + 0.5, 0.78, 0.13, 0.56));
        arm(ARM, -0.52 * cos(a), 0.10, 0.45 - 0.2 * cos(a));
        arm(ARM + 3, 0.52 * cos(a), 0.10, 0.45 + 0.2 * cos(a));
        return;
    }
    root = vec3<f32>(0.0, -0.012 + 0.004 * breath, 0.0);
    turn[CHEST] = vec3<f32>(0.02 + 0.012 * breath, 0.0, 0.0);
    turn[HEAD] = vec3<f32>(0.0, 0.25 * sin(door.time * 0.5), 0.0);
    leg(LEG, vec3<f32>(0.05, 0.0, 0.0));
    leg(LEG + 3, vec3<f32>(-0.05, 0.0, 0.0));
    arm(ARM, 0.05, 0.10 + 0.01 * breath, 0.20);
    arm(ARM + 3, 0.05, 0.10 + 0.01 * breath, 0.20);
    if (how.x > 1.5) {
        // The right arm up, over and back three times, and down.
        let up = over(0.0, 0.2, how.y) * (1.0 - over(0.8, 1.0, how.y));
        arm(ARM + 3, 0.05 + 0.25 * up, 0.10 + 2.35 * up, 0.20 + 0.3 * up);
        turn[ARM + 4].z = 0.45 * sin(how.y * 3.0 * TAU) * up;
        turn[HEAD] = vec3<f32>(-0.10 * up, 0.0, 0.08 * up);
    }
}

fn lit(c: vec3<f32>) -> vec3<f32> { return pow(c, vec3<f32>(2.2)); }

@vertex
fn vs(f: Figure, shape: Corner, @builtin(vertex_index) nth: u32) -> Out {
    stand(f, 0.0);
    let a = i32(shape.b.x); let b = i32(shape.b.y); let w = f32(shape.b.z) / 255.0;
    var p = mix(carried(vec4<f32>(shape.p, 1.0), a), carried(vec4<f32>(shape.p, 1.0), b), w);
    let n = mix(carried(vec4<f32>(shape.n.xyz, 0.0), a), carried(vec4<f32>(shape.n.xyz, 0.0), b), w);
    p = faced(f, p);
    if (is_shadow(f)) { p = thrown(p, numbers.toward.xyz); }
    let s = stood(f, p, nth);
    var out: Out;
    out.place = door_place(s.xy);
    out.place.z = s.z;
    out.screen = s.xy;
    out.n = vec4<f32>(faced(f, n), shape.n.w);
    out.c = lit(shape.c.rgb) * f.tint.rgb;
    out.own = shape.p;
    out.there = vec2<f32>(f.tint.a, select(0.0, 1.0, is_shadow(f)));
    return out;
}

@fragment
fn fs(v: Out) -> @location(0) vec4<f32> {
    let k = door_cover(v.screen);
    if (v.there.y > 0.5) { return vec4<f32>(0.0, 0.0, 0.0, 0.45) * k; }
    let n = normalize(v.n.xyz);
    let grain = textureSample(weave, door_round, v.own.xy * 3.0 + v.own.zz, 0).r;
    let face = clamp(dot(n, normalize(numbers.toward.xyz)) * 0.8 + 0.2, 0.0, 1.0);
    let own = v.c * (0.8 + 0.4 * grain);
    let edge = pow(clamp(1.0 - dot(n, vec3<f32>(0.0, DOWN, FLAT)), 0.0, 1.0), 3.0);
    let light = own * (numbers.light.rgb * (0.70 + 0.30 * n.y) * v.n.w + numbers.key.rgb * face * face) + numbers.key.rgb * edge * face * 0.06;
    return vec4<f32>(pow(clamp(light, vec3<f32>(0.0), vec3<f32>(1.0)), vec3<f32>(1.0 / 2.2)), 1.0) * v.there.x * k;
}
