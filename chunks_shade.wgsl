// The soft shadow of a broken piece on the ground: small and dark under what lies there, wide and faint under what flies.
#include "numbers.part.wgsl"
@group(0) @binding(3) var<uniform> numbers: HourNumbers;

#include "light.part.wgsl"
#include "records.part.wgsl"
#include "chunk.part.wgsl"

struct Varying {
    @builtin(position) position: vec4<f32>,
    @location(0) at: vec4<f32>,  // on the screen; on the plate, -1 to 1
    @location(1) @interpolate(flat) dark: f32,
}

@vertex
fn vs(s: Chunk, @builtin(vertex_index) i: u32) -> Varying {
    var out: Varying;
    let half = s.half.xyz * s.half.w;
    let high = max(s.at.w / 0.8660254, 0.0);
    let far = length(half);
    if (s.half.w <= 0.0 || far * door.zoom * door.scale < 1.2 || high > 60.0 || beside(on_screen(s.at.xy) - vec2<f32>(0.0, s.at.z * door.zoom), far * 3.0 + high * 2.0)) { out.position = nowhere(); return out; }
    // As long as it is seen from above, and as wide as the rest of it.
    let a = turned_by_(s.turn, vec3<f32>(half.x, 0.0, 0.0)).xy;
    let b = turned_by_(s.turn, vec3<f32>(0.0, half.y, 0.0)).xy;
    let c = turned_by_(s.turn, vec3<f32>(0.0, 0.0, half.z)).xy;
    var long = a;
    if (dot(b, b) > dot(long, long)) { long = b; }
    if (dot(c, c) > dot(long, long)) { long = c; }
    let way = long / max(length(long), 0.0001);
    let over = vec2<f32>(-way.y, way.x);
    let soft = 0.9 * min(half.x, min(half.y, half.z)) + 0.4 + high * 0.22;
    let size = vec2<f32>(max(abs(dot(a, way)), max(abs(dot(b, way)), abs(dot(c, way)))), length(vec3<f32>(dot(a, over), dot(b, over), dot(c, over)))) * 1.15 + soft;
    let corner = vec2<f32>(f32(i == 1u || i == 3u || i == 4u), f32(i == 2u || i == 4u || i == 5u)) * 2.0 - 1.0;
    let sun = to_sun();
    let from_ = -sun.xy / max(sun.z, 0.45) * high * 1.5;
    let p = from_ + way * corner.x * size.x + over * corner.y * size.y;
    let flat_ = s.at.xy + as_ground(vec3<f32>(p, 0.0)).xy;
    out.at = vec4<f32>(on_screen(flat_) - vec2<f32>(0.0, s.at.z * door.zoom), corner);
    out.position = door_place(out.at.xy);
    out.position.z = clamp(how_deep(flat_, s.at.z) - 1.5 / how_far(), 0.001, 0.999);
    let spread = size.x * size.y / max((size.x - soft) * (size.y - soft), 0.0001);
    // What the ground closes over leaves no shadow on it.
    let above = smoothstep(-1.0, 0.0, s.at.w / max(min(half.x, min(half.y, half.z)) * 2.0, 0.001));
    out.dark = above * (0.86 - 0.26 * numbers.hour.sky.w) / sqrt(max(spread, 1.0));
    return out;
}

@fragment
fn fs(v: Varying) -> @location(0) vec4<f32> {
    let r = dot(v.at.zw, v.at.zw);
    if (r >= 1.0) { return vec4<f32>(0.0); }
    // Dark right up to what lies on it, and soft only beyond that.
    let a = (1.0 - smoothstep(0.42, 1.0, sqrt(r))) * v.dark;
    return vec4<f32>(0.0, 0.0, 0.0, a) * door_cover(v.at.xy);
}
