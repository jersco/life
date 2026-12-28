// What stands before somebody in a painted room: the sides and the top of a thing, painted once more from the very picture
// of the room and as deep as the thing is, so that it hides whoever is behind it.
struct Fore {
    @location(0) near: vec4<f32>,  // two corners on the ground, from its place
    @location(1) far: vec4<f32>,   // two more; of an upright side the same two
    @location(2) lifts: vec4<f32>, // how high each of the four is
    @location(3) place: vec4<f32>, // the picture's place on the ground, and where that is in the sheet, in its pixels
    @location(4) tint: vec4<f32>,  // unorm8
}
struct Numbers { sheet: vec4<f32> }  // wide, high, pixels to a point
@group(0) @binding(3) var<uniform> numbers: Numbers;
@group(0) @binding(4) var sheet: texture_2d<f32>;

#include "crisp.part.wgsl"

struct Varying {
    @builtin(position) position: vec4<f32>,
    @location(0) uv: vec2<f32>,
    @location(1) at: vec2<f32>,
    @location(2) @interpolate(flat) tint: vec4<f32>,
}

fn laid(p: vec2<f32>) -> vec2<f32> { return vec2<f32>(p.x, p.y / max(length(door.orbit.zw), 0.01)); }

@vertex
fn vs(s: Fore, @builtin(vertex_index) i: u32) -> Varying {
    // Two triangles: corners 0 1 2 and 0 2 3.
    let k = select(select(select(3u, 2u, i == 2u || i == 4u), 1u, i == 1u), 0u, i == 0u || i == 3u);
    let p = select(select(select(s.far.zw, s.far.xy, k == 2u), s.near.zw, k == 1u), s.near.xy, k == 0u);
    let lift = select(select(select(s.lifts.w, s.lifts.z, k == 2u), s.lifts.y, k == 1u), s.lifts.x, k == 0u);
    let on = s.place.xy + p;
    let at = door_on_screen(vec3<f32>(laid(on), 0.0)) - vec2<f32>(0.0, lift * door.zoom);
    var o: Varying;
    o.position = door_place(at);
    // As deep as `how_deep` in the light's part has it.
    let y = dot(door.orbit.zw, laid(on)) + (door.origin.y - door.box_rect.y - door.box_rect.w * 0.5) / max(door.zoom, 0.0001);
    o.position.z = clamp(0.5 - (y + lift / 3.0) / (door.box_rect.w / max(door.zoom, 0.0001) * 1.3 + 1800.0), 0.001, 0.999);
    o.uv = s.place.zw + (p - vec2<f32>(0.0, lift)) * numbers.sheet.z;
    o.at = at;
    // As light as `sprites.wgsl` makes the room itself.
    o.tint = vec4<f32>(lit(s.tint.rgb), s.tint.a);
    return o;
}

@fragment
fn fs(v: Varying) -> @location(0) vec4<f32> {
    let small = textureSampleLevel(sheet, door_edge, v.uv / numbers.sheet.xy, 0.0);
    if (small.a < 0.5) { discard; }
    // As `sprites.wgsl` has the room itself, so that nobody sees where this begins.
    let grown = door.zoom * door.scale / numbers.sheet.z;
    var c = small.rgb;
    let crisp = smoothstep(1.40, 1.70, grown);
    if (crisp > 0.0) { let up = sharp(v.uv, vec4<f32>(0.0, 0.0, numbers.sheet.xy), grown); c = mix(c, up.rgb / max(up.a, 0.001), crisp); }
    return vec4<f32>(c * v.tint.rgb, 1.0) * v.tint.a * door_cover(v.at);
}
