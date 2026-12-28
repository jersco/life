// Fire that is leafed through: real gas that burnt in a box once (scripts/burn.mjs), a leaf for each moment of it, that says how
// hot it is (in powers of ten, in red), how lit by the sky (green) and how thick (blue). Its colours are the light's of now.
@group(0) @binding(4) var flame_book: texture_2d_array<f32>;  // a fire that burns on: 64 leaves, 16 beside each other, 2.4 s
const FLAME_LEAVES: vec2<f32> = vec2<f32>(16.0, 4.0);
const FLAME_FOOT: f32 = 0.12; // how high over the lower edge of its leaf it stands

fn fire_uv(uv: vec2<f32>, k: f32, leaves: vec2<f32>, rim: vec2<f32>) -> vec2<f32> {
    let at = vec2<f32>(k - floor(k / leaves.x) * leaves.x, floor(k / leaves.x));
    return (at + clamp(uv, rim, vec2<f32>(1.0) - rim)) / leaves;
}

// The fire at `uv` of its leaf (y goes down), `t` seconds on.
fn flame_at(uv: vec2<f32>, t: f32) -> vec3<f32> {
    if (any(uv < vec2<f32>(0.0)) || any(uv > vec2<f32>(1.0))) { return vec3<f32>(0.0); }
    let run = fract(t / 2.4) * 64.0;
    let k = floor(run);
    let next = select(k + 1.0, 0.0, k > 62.5);
    let level = clamp(level_of(textureDimensions(flame_book), dpdx(uv) / FLAME_LEAVES, dpdy(uv) / FLAME_LEAVES), 0.0, 3.0);
    let rim = vec2<f32>(1.0 / 128.0, 1.0 / 256.0) * exp2(level);
    let a = textureSampleLevel(flame_book, door_round, fire_uv(uv, k, FLAME_LEAVES, rim), 0, level).rgb;
    let b = textureSampleLevel(flame_book, door_round, fire_uv(uv, next, FLAME_LEAVES, rim), 0, level).rgb;
    return mix(a, b, run - k);
}

// What glows, from the first dull red over orange to all but white. `h` runs over five powers of ten of light, so that every
// step of it is a colour of its own.
fn glows(h: f32) -> vec3<f32> {
    var c = vec3<f32>(0.055, 0.0085, 0.002) * smoothstep(0.0, 0.17, h);
    c = mix(c, vec3<f32>(0.205, 0.031, 0.004), clamp((h - 0.17) * 6.0, 0.0, 1.0));
    c = mix(c, vec3<f32>(0.56, 0.112, 0.011), clamp((h - 0.34) * 6.0, 0.0, 1.0));
    c = mix(c, vec3<f32>(0.92, 0.325, 0.036), clamp((h - 0.51) * 6.0, 0.0, 1.0));
    c = mix(c, vec3<f32>(1.0, 0.680, 0.180), clamp((h - 0.68) * 6.0, 0.0, 1.0));
    return mix(c, vec3<f32>(1.0, 0.94, 0.66), clamp((h - 0.85) * 6.5, 0.0, 1.0));
}

// A leaf's three numbers as they are seen: the glow in its own soot.
fn burns_as(leaf: vec3<f32>, hotter: f32) -> vec4<f32> {
    let thick = clamp((leaf.b - 0.02) * 1.05, 0.0, 1.0);
    if (thick <= 0.003) { return vec4<f32>(0.0); }
    let h = clamp(leaf.r * (0.6 + 0.4 * hotter), 0.0, 1.0);
    // Soot that turns away from the sky is all but black.
    let sky = leaf.g * leaf.g * (3.0 - 2.0 * leaf.g);
    let lit = vec3<f32>(0.074, 0.063, 0.055) * (numbers.sun.rgb * (0.02 + 1.15 * sky) + numbers.sky.rgb * (0.16 + 0.60 * sky));
    let c = as_seen(lit) * (1.0 - smoothstep(0.05, 0.50, h)) + glows(h);
    return vec4<f32>(min(c, vec3<f32>(1.0)) * thick, thick);
}
