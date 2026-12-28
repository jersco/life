// A broken piece of something, as the shaders of chunks have it (chunks.blood). It asks for `light.part.wgsl` before it.
struct Chunk {
    @location(0) at: vec4<f32>,    // where on the ground it is, how far that is lifted, and how high over it its middle is
    @location(1) turn: vec4<f32>,  // a quaternion: x and y along the tiles, z up
    @location(2) half: vec4<f32>,  // half its size along its own axes, in points of ground that lies across; how much of it is there
    @location(3) what: vec2<f32>,  // of what it is: 0 stone, 1 timber, 2 earth, 3 flesh, 4 ice; and which one it is
    @location(4) tint: vec4<f32>,  // unorm8
}

fn turned_by_(q: vec4<f32>, p: vec3<f32>) -> vec3<f32> { return p + 2.0 * cross(q.xyz, cross(q.xyz, p) + q.w * p); }

// Where something so far from a place is before the picture is tilted, and how far lifted: ground across is as long as it is,
// into the depth half of that, and what stands up is seen from a third of the way down.
fn as_ground(p: vec3<f32>) -> vec3<f32> { return vec3<f32>((p.x - p.y) * 0.7071068, (p.x + p.y) * 0.3535534, p.z * 0.8660254); }
