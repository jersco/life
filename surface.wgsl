// One piece of a surface: its triangles. `scripts/shaders.mjs` of Vein puts its door prelude in front and writes
// shaders.gen.blood.
struct Piece {
    @location(0) at: vec4<f32>,  // where its points count from in the world, their step, the step of their texture places
    @location(1) first: vec2<f32>,  // where in the texture its places count from
}

struct Corner {
    @location(2) place: vec4<u32>,  // u16: x and y, and across and down the texture, in steps
    @location(3) color: vec4<f32>,  // unorm8: 128 of red, green or blue is 1
    @location(4) paint: u32,
}

struct Look {
    tint: vec4<f32>,
    how: vec4<f32>,  // texture, soft, ragged, cover
    more: vec4<f32>,  // copies of the texture gone by in a second across and down, band, vary
}

struct Numbers {
    light: vec4<f32>,
    art: vec4<f32>,  // x: 1 when there are textures
    looks: array<Look, 16>,
}
@group(0) @binding(3) var<uniform> numbers: Numbers;
@group(0) @binding(4) var art: texture_2d_array<f32>;

struct Varying {
    @builtin(position) position: vec4<f32>,
    @location(0) uv: vec2<f32>,
    @location(1) color: vec4<f32>,
    @location(2) @interpolate(flat) tint: vec4<f32>,
    @location(3) @interpolate(flat) how: vec4<f32>,
    @location(4) @interpolate(flat) more: vec2<f32>,  // band, vary
    @location(5) at: vec2<f32>,
}

fn lit(c: vec3<f32>) -> vec3<f32> {
    return select(c / 12.92, pow((c + vec3<f32>(0.055)) / 1.055, vec3<f32>(2.4)), c > vec3<f32>(0.04045));
}

@vertex
fn vs(piece: Piece, shape: Corner) -> Varying {
    let paint = min(shape.paint, 15u);
    let look = numbers.looks[paint];
    let place = vec4<f32>(shape.place);
    let at = door.origin + (piece.at.xy + place.xy * piece.at.z) * door.zoom;
    var out: Varying;
    out.position = door_place(at);
    out.uv = piece.first + place.zw * piece.at.w + fract(look.more.xy * door.time);
    out.color = vec4<f32>(shape.color.rgb * (255.0 / 128.0) * look.tint.rgb, shape.color.a);
    out.tint = vec4<f32>(lit(numbers.light.rgb) * numbers.light.a, numbers.light.a) * look.tint.a;
    out.how = look.how;
    out.more = look.more.zw;
    out.at = at;
    return out;
}

@fragment
fn fs(v: Varying) -> @location(0) vec4<f32> {
    let dx = dpdx(v.uv);
    let dy = dpdy(v.uv);
    let change = fwidth(v.color.a);
    var c = vec4<f32>(1.0);
    if (numbers.art.x > 0.5) {
        let layer = u32(v.how.x + 0.5);
        c = textureSampleGrad(art, door_round, v.uv, layer, dx, dy);
        if (v.more.y > 0.0) {
            // The same texture, larger and turned a quarter, so that a repeat stops showing.
            let turned = vec2<f32>(v.uv.y, -v.uv.x) * 0.41 + vec2<f32>(0.31, 0.73);
            let other = textureSampleGrad(art, door_round, turned, layer, vec2<f32>(dx.y, -dx.x) * 0.41, vec2<f32>(dy.y, -dy.x) * 0.41);
            c = mix(c, other, v.more.y);
        }
    }
    var a: f32;
    if (v.how.y == 0.0 && v.how.z == 0.0) {
        a = clamp(v.color.a + v.how.w, 0.0, 1.0);
    } else {
        // An edge where the coverage passes a half, pushed to and fro by the texture's alpha.
        var e = v.color.a + v.how.w - 0.5;
        let soft = max(max(v.how.y, change * 0.7), 0.000001);
        e += (c.a - 0.5) * v.how.z;
        a = smoothstep(-soft, soft, e);
        if (v.more.x > 0.0) {
            a *= 1.0 - smoothstep(-soft, soft, e - v.more.x);
        }
    }
    return vec4<f32>(c.rgb * v.color.rgb * a, a) * v.tint * door_cover(v.at);
}
