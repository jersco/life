// One sprite. `scripts/shaders.mjs` of Vein puts its door prelude in front and writes shaders.gen.blood.
struct Sprite {
    @location(0) rect: vec4<f32>,  // in the world's points
    @location(1) uv: vec4<u32>,  // u16: from and to, in the sheet's pixels
    @location(2) tint: vec4<f32>,  // unorm8
    @location(3) foot: f32,  // where it stands: what `life.frame` sorts by
    @location(4) flags: u32,  // 1 gives its own light, 2 a walker, 4 what the records begin with
}

struct Numbers {
    light: vec4<f32>,
    sheet: vec4<f32>,  // wide, high
}
@group(0) @binding(3) var<uniform> numbers: Numbers;
@group(0) @binding(4) var sheet: texture_2d<f32>;

struct Varying {
    @builtin(position) position: vec4<f32>,
    @location(0) uv: vec2<f32>,
    @location(1) @interpolate(flat) tint: vec4<f32>,
    @location(2) at: vec2<f32>,
}

// Tints and light are given as the screen shows colours, and multiply pictures as amounts of light.
fn lit(c: vec3<f32>) -> vec3<f32> {
    return select(c / 12.92, pow((c + vec3<f32>(0.055)) / 1.055, vec3<f32>(2.4)), c > vec3<f32>(0.04045));
}

@vertex
fn vs(s: Sprite, @builtin(vertex_index) i: u32) -> Varying {
    let corner = vec2<f32>(f32(i == 1u || i == 3u || i == 4u), f32(i == 2u || i == 4u || i == 5u));
    let at = door.origin + (s.rect.xy + corner * s.rect.zw) * door.zoom;
    let uv = vec4<f32>(s.uv);
    var tint = vec4<f32>(lit(s.tint.rgb) * s.tint.a, s.tint.a);
    if ((s.flags & 1u) == 0u) {
        tint = tint * vec4<f32>(lit(numbers.light.rgb) * numbers.light.a, numbers.light.a);
    }
    var out: Varying;
    out.position = door_place(at);
    out.uv = mix(uv.xy, uv.zw, corner) / numbers.sheet.xy;
    out.tint = tint;
    out.at = at;
    return out;
}

@fragment
fn fs(v: Varying) -> @location(0) vec4<f32> {
    let c = textureSample(sheet, door_edge, v.uv);
    return vec4<f32>(c.rgb * c.a, c.a) * v.tint * door_cover(v.at);
}
