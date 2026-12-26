// A square of the shadow that solid things throw on the ground. `scripts/shaders.mjs` of Vein puts its door prelude in
// front and writes shaders.gen.blood.
struct Shade {
    @location(0) at: vec2<f32>,  // the corner nearest 0, 0, in meters
    @location(1) dark: vec4<f32>,  // unorm8: at that corner, the next along x, the next along y, and across from it
}

struct Numbers {
    light: vec4<f32>,
    place: vec4<f32>,  // where 0, 0 of the meters is in the world, and the world's points to a meter
    sun: vec4<f32>,  // w: how wide a square is, in meters
}
@group(0) @binding(3) var<uniform> numbers: Numbers;

struct Varying {
    @builtin(position) position: vec4<f32>,
    @location(0) corner: vec2<f32>,
    @location(1) @interpolate(flat) dark: vec4<f32>,
    @location(2) at: vec2<f32>,
}

@vertex
fn vs(s: Shade, @builtin(vertex_index) i: u32) -> Varying {
    let corner = vec2<f32>(f32(i == 1u || i == 3u || i == 4u), f32(i == 2u || i == 4u || i == 5u));
    let p = s.at + corner * numbers.sun.w;
    let world = numbers.place.xy + vec2<f32>((p.x - p.y) * 0.7071068, (p.x + p.y) * 0.3535534) * numbers.place.z;
    var out: Varying;
    out.at = door.origin + world * door.zoom;
    out.position = door_place(out.at);
    out.corner = corner;
    out.dark = s.dark;
    return out;
}

@fragment
fn fs(v: Varying) -> @location(0) vec4<f32> {
    let dark = mix(mix(v.dark.x, v.dark.y, v.corner.x), mix(v.dark.z, v.dark.w, v.corner.x), v.corner.y);
    // Bluish, as shade under a clear sky is.
    let a = smoothstep(0.15, 0.85, dark) * 0.62 * numbers.light.a;
    return vec4<f32>(vec3<f32>(0.010, 0.014, 0.030) * a, a) * door_cover(v.at);
}
