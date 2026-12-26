// One solid thing: a block of stone or wood with six sides, a round stone, or a cloud of dust. `scripts/shaders.mjs` of
// Vein puts its door prelude in front and writes shaders.gen.blood.
struct Solid {
    @location(0) at: vec4<f32>,  // its middle, in meters, z up; and which one it is, so that no two look alike
    @location(1) turn: vec4<f32>,
    @location(2) size: vec3<f32>,  // half of it, along its own axes
    @location(3) shape: u32,  // 0 a block, 1 a ball, 2 dust
    @location(4) tint: vec4<f32>,  // unorm8
}

struct Numbers {
    light: vec4<f32>,
    place: vec4<f32>,  // where 0, 0 of the meters is in the world, and the world's points to a meter
    sun: vec4<f32>,  // where the sun stands
}
@group(0) @binding(3) var<uniform> numbers: Numbers;

struct Varying {
    @builtin(position) position: vec4<f32>,
    @location(0) spot: vec4<f32>,  // of a block: where on it, along its own axes. Else across the picture, -1 to 1
    @location(1) @interpolate(flat) size: vec4<f32>,  // and its number
    @location(2) @interpolate(flat) turn: vec4<f32>,
    @location(3) @interpolate(flat) tint: vec4<f32>,
    @location(4) @interpolate(flat) side: vec4<f32>,  // which way the side looks, along the block's own axes; the shape
    @location(5) at: vec2<f32>,
    @location(6) up: f32,  // how high above the ground
}

// The eye looks along the diagonal of the ground, a third of the way down: a square of ground is twice as wide as high.
const EYE: vec3<f32> = vec3<f32>(0.6123724, 0.6123724, 0.5);

fn lit(c: vec3<f32>) -> vec3<f32> {
    return select(c / 12.92, pow((c + vec3<f32>(0.055)) / 1.055, vec3<f32>(2.4)), c > vec3<f32>(0.04045));
}

fn turned(q: vec4<f32>, p: vec3<f32>) -> vec3<f32> {
    return p + 2.0 * cross(q.xyz, cross(q.xyz, p) + q.w * p);
}

fn back(q: vec4<f32>, p: vec3<f32>) -> vec3<f32> {
    return turned(vec4<f32>(-q.xyz, q.w), p);
}

fn seen(p: vec3<f32>) -> vec2<f32> {
    let world = numbers.place.xy + vec2<f32>((p.x - p.y) * 0.7071068, (p.x + p.y) * 0.3535534 - p.z * 0.8660254) * numbers.place.z;
    return door.origin + world * door.zoom;
}

@vertex
fn vs(s: Solid, @builtin(vertex_index) i: u32) -> Varying {
    let k = i % 6u;
    let face = i / 6u;
    let c = vec2<f32>(f32(k == 1u || k == 3u || k == 4u), f32(k == 2u || k == 4u || k == 5u)) * 2.0 - 1.0;
    var out: Varying;
    out.size = vec4<f32>(s.size, s.at.w);
    out.turn = s.turn;
    out.tint = vec4<f32>(lit(s.tint.rgb), s.tint.a);
    out.side = vec4<f32>(0.0, 0.0, 0.0, f32(s.shape));
    out.spot = vec4<f32>(c, 0.0, 0.0);
    var at = vec2<f32>(-9000.0);
    var shown = face == 0u;
    out.up = s.at.z;
    if (s.shape == 0u) {
        var way = 1.0;
        if (face % 2u == 1u) { way = -1.0; }
        let axis = face / 2u;
        var n = vec3<f32>(way, 0.0, 0.0);
        var p = vec3<f32>(way, c.x, c.y);
        if (axis == 1u) { n = vec3<f32>(0.0, way, 0.0); p = vec3<f32>(c.x, way, c.y); }
        if (axis == 2u) { n = vec3<f32>(0.0, 0.0, way); p = vec3<f32>(c.x, c.y, way); }
        // Only what looks at the eye: of a block that is all there is to sort.
        shown = dot(turned(s.turn, n), EYE) > 0.0;
        let on = p * s.size;
        out.side = vec4<f32>(n, 0.0);
        out.spot = vec4<f32>(on, 0.0);
        let place = s.at.xyz + turned(s.turn, on);
        out.up = place.z;
        if (shown) { at = seen(place); }
    } else if (shown) {
        at = seen(s.at.xyz) + c * s.size.x * numbers.place.z * door.zoom;
    }
    out.at = at;
    out.position = door_place(at);
    return out;
}

fn dice(p: vec3<i32>) -> f32 {
    var h = u32(p.x) * 374761393u + u32(p.y) * 668265263u + u32(p.z) * 2147483647u;
    h = (h ^ (h >> 13u)) * 1274126177u;
    h = h ^ (h >> 16u);
    return f32(h & 65535u) / 65535.0;
}

// Smooth noise, 0 to 1.
fn grain(p: vec3<f32>) -> f32 {
    let i = vec3<i32>(floor(p));
    let f = fract(p);
    let u = f * f * (3.0 - 2.0 * f);
    let a = mix(mix(dice(i), dice(i + vec3<i32>(1, 0, 0)), u.x), mix(dice(i + vec3<i32>(0, 1, 0)), dice(i + vec3<i32>(1, 1, 0)), u.x), u.y);
    let b = mix(mix(dice(i + vec3<i32>(0, 0, 1)), dice(i + vec3<i32>(1, 0, 1)), u.x), mix(dice(i + vec3<i32>(0, 1, 1)), dice(i + vec3<i32>(1, 1, 1)), u.x), u.y);
    return mix(a, b, u.z);
}

@fragment
fn fs(v: Varying) -> @location(0) vec4<f32> {
    let light = lit(numbers.light.rgb) * numbers.light.a;
    let shape = v.side.w;
    let px = fwidth(v.spot.xy);
    let own = v.size.w * 17.31;
    if (shape > 1.5) {
        // Dust: thick in the middle, torn at the edge.
        let r = length(v.spot.xy);
        let torn = grain(vec3<f32>(v.spot.xy * 1.7 + vec2<f32>(own), own)) * 0.5 + grain(vec3<f32>(v.spot.xy * 3.9 - vec2<f32>(own), own)) * 0.32 + grain(vec3<f32>(v.spot.xy * 9.1 + vec2<f32>(own), own)) * 0.18;
        let a = smoothstep(0.0, 0.75, (1.0 - r) * 1.7 - torn * 1.15) * v.tint.a;
        // Lit from above, darker in its folds.
        let c = v.tint.rgb * (0.72 - v.spot.y * 0.22 + torn * 0.3) * light;
        return vec4<f32>(c * a, a) * door_cover(v.at);
    }
    var n: vec3<f32>;
    var on: vec3<f32>;
    var a = 1.0;
    var edge = 1.0;
    if (shape > 0.5) {
        let r = length(v.spot.xy);
        a = clamp((1.0 - r) / max(max(px.x, px.y), 0.0001) + 0.5, 0.0, 1.0);
        let z = sqrt(max(1.0 - r * r, 0.0));
        // Right, down and toward the eye, as they lie in the meters.
        n = normalize(vec3<f32>(0.7071068, -0.7071068, 0.0) * v.spot.x + vec3<f32>(0.3535534, 0.3535534, -0.8660254) * v.spot.y + EYE * z);
        on = back(v.turn, n) * v.size.x;
        // Hewn, not turned: flat places here and there.
        n = normalize(n + (vec3<f32>(grain(on * 3.1 + own), grain(on * 3.1 + own + 31.0), grain(on * 3.1 + own + 67.0)) - 0.5) * 0.75);
        edge = 0.72 + 0.28 * smoothstep(0.0, 0.5, z);
    } else {
        on = v.spot.xyz;
        // How far from the nearest edge of this side, along each of its two axes.
        let d = v.size.xyz - abs(on) + abs(v.side.xyz) * 9.0;
        let least = min(d.x, min(d.y, d.z));
        // Worn, so that the edge is not a ruler's.
        let worn = 0.018 + 0.05 * grain(on * 5.0 + own);
        let round = 1.0 - smoothstep(0.0, worn, least);
        let out_ = sign(on) * vec3<f32>(f32(d.x < worn), f32(d.y < worn), f32(d.z < worn)) * (1.0 - abs(v.side.xyz));
        n = turned(v.turn, normalize(v.side.xyz + out_ * round * 0.8));
        edge = 1.0 - 0.45 * (1.0 - smoothstep(0.0, 0.016, least));
    }
    let rough = grain(on * 4.0 + own) * 0.5 + grain(on * 11.0 + own) * 0.3 + grain(on * 27.0 + own) * 0.2;
    let each = 0.84 + 0.32 * dice(vec3<i32>(i32(v.size.w), 7, 3));
    // Some stones are warmer than others.
    let warm = mix(vec3<f32>(0.95, 0.98, 1.05), vec3<f32>(1.08, 1.0, 0.88), dice(vec3<i32>(i32(v.size.w), 1, 9)));
    let sun = max(dot(n, numbers.sun.xyz), 0.0);
    // Little of the sky reaches what is close to the ground.
    let open = 0.45 + 0.55 * smoothstep(-0.1, 0.9, v.up + 0.35 * n.z);
    let sky = (0.5 + 0.5 * n.z) * open;
    let shade = vec3<f32>(1.12, 1.02, 0.86) * sun * 1.15 * (0.7 + 0.3 * open) + vec3<f32>(0.70, 0.78, 0.92) * (0.20 + 0.42 * sky);
    a *= v.tint.a;
    return vec4<f32>(v.tint.rgb * warm * each * (0.62 + 0.76 * rough) * edge * shade * light * a, a) * door_cover(v.at);
}
