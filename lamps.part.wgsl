// The lamps of a land.
// The shader says with `lamps_now()` how dark it is, 0 to 1, and how many of `numbers.lamps` are lit.

// What the lamps throw on a point of the ground, as light to add.
fn lamplight(p: vec2<f32>) -> vec3<f32> {
    var sum = 0.0;
    let now = lamps_now();
    let n = i32(now.y + 0.5);
    for (var i = 0; i < 40; i++) {
        if (i >= n) { break; }
        let l = numbers.lamps[i];
        let d = (p - l.xy) * vec2<f32>(1.0, 2.0);
        let r = dot(d, d) / (l.z * l.z);
        if (r < 1.0) {
            let f = 1.0 - r;
            let flick = 0.86 + 0.14 * flicker(l.xy);
            sum += f * f * (0.35 + 0.65 * f) * l.w * flick;
        }
    }
    return vec3<f32>(1.0, 0.365, 0.085) * min(sum, 1.8) * 2.5 * now.x;
}
