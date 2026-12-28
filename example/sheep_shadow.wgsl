// The shadow under each of the example's sheep: a draw of its own, so that sheep.wgsl paints only what is solid.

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
    @location(1) own: vec2<f32>,  // where in the shadow, 1 at its rim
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
    let r = roamed(s, 60.0 + 25.0 * s.more.x);
    let g = herd_ground(s, r.at, herd_faces(r.way, vec3<f32>(shape.p.x * 0.34, 0.0, shape.p.z * 0.62)).xy);
    var out: Out;
    out.screen = on_screen(g.xy) - vec2<f32>(0.0, g.z * door.zoom);
    out.place = door_place(out.screen);
    out.place.z = how_deep(g.xy, g.z + 0.6);
    out.own = shape.p.xz;
    return out;
}

@fragment
fn fs(v: Out) -> @location(0) vec4<f32> {
    return vec4<f32>(0.0, 0.0, 0.0, 0.42 * (1.0 - smoothstep(0.3, 1.0, length(v.own)))) * door_cover(v.screen);
}
