// Chance that fills space, for fire, smoke and dust: a block of soft noise that goes on into itself (scripts/drift.mjs), kept in a
// picture and read once for a place, which is far cheaper than working it out. The shader binds the picture as `drift_block`.
// `p` is counted in blocks, z up; there are about four heaps to a block. 0 to 1, a half in the middle.
fn drift(p: vec3<f32>) -> f32 {
    let z = fract(p.z) * 32.0;
    let layer = floor(z);
    let tile = vec2<f32>(layer - floor(layer * 0.125) * 8.0, floor(layer * 0.125));
    let uv = (tile * 66.0 + 1.0 + fract(p.xy) * 64.0) / vec2<f32>(528.0, 264.0);
    let two = textureSampleLevel(drift_block, door_edge, uv, 0, 0.0).rg;
    return mix(two.x, two.y, z - layer);
}
