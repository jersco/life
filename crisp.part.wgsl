// How a picture cut from `sheet` is read where it is seen larger than it was painted. The shader has `numbers.sheet.xy`, the size
// of that sheet in its pixels.
// The sheet's picture by a cubic of its sixteen nearest pixels, so that it is not smeared where it is seen larger than
// it was painted, and its outline drawn tighter. Taken in five looks (Sigg and Hadwiger's way, and
// without its corners).
fn sharp(uv: vec2<f32>, bounds: vec4<f32>, grown: f32) -> vec4<f32> {
    let low = bounds.xy + vec2<f32>(0.5);
    let high = bounds.zw - vec2<f32>(0.5);
    let i = floor(uv - 0.5) + 0.5;
    let f = uv - i;
    let w0 = f * (-0.5 + f * (1.0 - 0.5 * f));
    let w1 = 1.0 + f * f * (-2.5 + 1.5 * f);
    let w2 = f * (0.5 + f * (2.0 - 1.5 * f));
    let w3 = f * f * (-0.5 + 0.5 * f);
    let w12 = w1 + w2;
    let a = clamp(i - 1.0, low, high) / numbers.sheet.xy;
    let b = clamp(i + w2 / w12, low, high) / numbers.sheet.xy;
    let c = clamp(i + 2.0, low, high) / numbers.sheet.xy;
    var sum = vec4<f32>(0.0);
    var lo = vec4<f32>(9.0);
    var hi = vec4<f32>(0.0);
    let mid = took(vec2<f32>(b.x, b.y));
    sum += mid * w12.x * w12.y;
    let l = took(vec2<f32>(a.x, b.y));
    let r = took(vec2<f32>(c.x, b.y));
    let u = took(vec2<f32>(b.x, a.y));
    let d = took(vec2<f32>(b.x, c.y));
    sum += l * w0.x * w12.y + r * w3.x * w12.y + u * w12.x * w0.y + d * w12.x * w3.y;
    // The four corners weigh next to nothing: what they had is shared out among the rest.
    sum /= w12.x * w12.y + (w0.x + w3.x) * w12.y + w12.x * (w0.y + w3.y);
    lo = min(mid, min(min(l, r), min(u, d)));
    hi = max(mid, max(max(l, r), max(u, d)));
    // Contrast taken up where it is small, as an eye takes it for sharpness.
    let more = clamp(grown - 1.0, 0.0, 1.0) * 0.55;
    var out = sum + (sum - (l + r + u + d) * 0.25) * more;
    out = clamp(out, lo * 0.86, hi * 1.10 + vec4<f32>(0.002));
    return max(out, vec4<f32>(0.0));
}

fn took(uv: vec2<f32>) -> vec4<f32> {
    let c = textureSampleLevel(sheet, door_edge, uv, 0.0);
    return vec4<f32>(c.rgb * c.a, c.a);
}

// Tints and light are given as the screen shows colours, and multiply pictures as amounts of light.
fn lit(c: vec3<f32>) -> vec3<f32> {
    return select(c / 12.92, pow((c + vec3<f32>(0.055)) / 1.055, vec3<f32>(2.4)), c > vec3<f32>(0.04045));
}
