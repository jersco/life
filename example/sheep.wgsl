// The example's sheep. Life's part says where each of a herd is, by the clock alone; how its legs go and how it grazes is
// said here. README.md, "People, herds and heroes".

struct Numbers {
    sun: vec4<f32>,
    sky: vec4<f32>,
    ground: vec4<f32>,
    haze: vec4<f32>,
    how: vec4<f32>,
    mood: vec4<f32>,  // how the hour is felt (`Sky.mood`)
    sheet: vec4<f32>,  // wide, high, how dark it is 0 to 1, how many lamps
    lamps: array<vec4<f32>, 40>,
    stands: array<vec4<f32>, 24>,  // what lamplight does not go through, along the tiles: from and to
    hides: array<vec4<f32>, 10>,  // for each lamp which of them are about it, a bit for each
    carried: array<vec4<f32>, 8>,  // of the first lamps, how they go in a second, from when and for how long
    grid: vec4<f32>,  // the patches of land that `near` is for: where the first begins, and how many there are to a point
    near: array<vec4<f32>, 144>,  // for each of 12 by 12 patches the lamps that reach it, four to a number
    more: vec4<f32>,  // how dark shadows are, and how many of `spots` there are
    spots: array<vec4<f32>, 8>,
}
@group(0) @binding(3) var<uniform> numbers: Numbers;

struct Corner {
    @location(5) p: vec3<f32>,  // metres: across, up, forward
    @location(6) n: vec4<f32>,  // snorm8, the last how open the sky is
    @location(7) c: vec4<f32>,  // unorm8
    @location(8) b: vec4<u32>,  // u8: 0 its body, 1 its head, 2 a leg, 3 its shadow; a leg's turn; how much of the head's bow it takes
    @location(9) q: vec2<f32>,  // what that turns about, up and forward
}
struct Out {
    @builtin(position) place: vec4<f32>,
    @location(0) screen: vec2<f32>,
    @location(1) n: vec4<f32>,
    @location(2) c: vec3<f32>,
    @location(3) own: vec3<f32>,  // where on it
    @location(4) lamp: vec3<f32>,
}

#include "life/light.part.wgsl"

fn lamps_now() -> vec2<f32> { return numbers.sheet.zw; }
#include "life/lamps.part.wgsl"

#include "life/herd.part.wgsl"

// Turned forward and down about `at`: up is x, forward is y.
fn bowed(p: vec2<f32>, at: vec2<f32>, a: f32) -> vec2<f32> {
    let d = p - at;
    return at + vec2<f32>(d.x * cos(a) - d.y * sin(a), d.y * cos(a) + d.x * sin(a));
}

@vertex
fn vs(s: Roamer, shape: Corner) -> Out {
    let seed = s.more.x;
    let r = roamed(s, 60.0 + 25.0 * seed);
    var p = shape.p;
    var n = shape.n.xyz;
    var out: Out;
    let swing = max(r.moves * 0.45, r.afraid * 0.65);
    if (shape.b.x == 2u) {
        let a = HERD_ROUND * (r.steps + f32(shape.b.y) / 255.0);
        p = vec3<f32>(p.x, bowed(p.yz, shape.q, sin(a) * swing) + vec2<f32>(max(cos(a), 0.0) * swing * 0.12, 0.0));
    }
    if (shape.b.x == 1u) {
        // Resting, most of the time it grazes.
        let grazes = (1.0 - r.moves) * (1.0 - r.afraid) * smoothstep(-0.5, -0.1, sin(door.time * 0.33 + seed * 60.0));
        let bow = f32(shape.b.z) / 255.0 * (1.25 * grazes + 0.06 * sin(HERD_ROUND * r.steps * 2.0) * r.moves + 0.05 * grazes * sin(door.time * 9.0 + seed * 20.0));
        p = vec3<f32>(p.x, bowed(p.yz, shape.q, bow));
        n = vec3<f32>(n.x, bowed(n.yz, vec2<f32>(0.0), bow));
    }
    p.y += abs(sin(HERD_ROUND * r.steps)) * swing * 0.05;
    let at = herd_place(s, r, p, 0.0);
    out.place = door_place(at.xy);
    out.place.z = at.z;
    out.screen = at.xy;
    out.n = vec4<f32>(herd_faces(r.way, n), shape.n.w);
    out.c = as_light(shape.c.rgb) * as_light(s.tint.rgb * 2.0);
    out.own = shape.p;
    out.lamp = lamplight(r.at);
    return out;
}

@fragment
fn fs(v: Out) -> @location(0) vec4<f32> {
    let k = door_cover(v.screen);
    let n = normalize(v.n.xyz);
    // Its wool is in locks.
    let curl = sin(v.own.x * 46.0 + sin(v.own.z * 31.0) * 1.6) * sin(v.own.z * 43.0 + sin(v.own.y * 37.0) * 1.6);
    let own = v.c * (1.0 + 0.16 * curl * (1.0 - smoothstep(0.01, 0.05, length(fwidth(v.own)))));
    let face = max(dot(n, to_sun()) * 0.85 + 0.15, 0.0);
    let light = own * (numbers.sun.rgb * face + numbers.sky.rgb * (0.5 + 0.5 * n.z) * v.n.w * 1.15 + numbers.ground.rgb * (0.35 + 0.65 * (1.0 - n.z)) + v.lamp * 0.8);
    return vec4<f32>(as_seen(light), 1.0) * k;
}
