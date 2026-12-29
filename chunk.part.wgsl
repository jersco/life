// A broken piece of something, as the shaders of chunks have it (chunks.blood): its record is in `records.part.wgsl`.
// It asks for `light.part.wgsl` before it.

fn turned_by_(q: vec4<f32>, p: vec3<f32>) -> vec3<f32> { return p + 2.0 * cross(q.xyz, cross(q.xyz, p) + q.w * p); }

// Where something so far from a place is before the picture is tilted, and how far lifted: ground across is as long as it is,
// into the depth half of that, and what stands up is seen from a third of the way down.
fn as_ground(p: vec3<f32>) -> vec3<f32> { return vec3<f32>((p.x - p.y) * 0.7071068, (p.x + p.y) * 0.3535534, p.z * 0.8660254); }
