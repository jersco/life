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

#include "life/bones.part.wgsl"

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
