// A body with bones.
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
