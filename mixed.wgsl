// A piece of ground all of whose layers are painted at once. Layer over layer, each pixel was worked out as often as there are
// layers on it, light and all; here a pixel asks each layer only how far it covers and what colour it is, from the topmost down
// until nothing under it shows, and is lit once. The lowest layer covers everything: such a piece is solid, and hides what is
// under it. `surface.wgsl` paints water and what has no sky.
#include "records.part.wgsl"

struct Corner {
    @location(2) place: vec4<u32>,  // u16: x and y, and across and down the texture, in steps
    @location(3) color: vec4<f32>,  // unorm8
    // How open the sky is, its tone (a half is none), its height over 48 steps; how the ground leans along x and along y,
    // a half being level; and how high the sun must stand to be seen from here.
    @location(4) lie: vec4<f32>,  // unorm8
    @location(5) lift: vec2<i32>,  // i16: how far it is lifted, in 64ths of a point
    @location(6) low: vec4<f32>,  // unorm8
    // How far each paint covers, from paint 1 on.
    @location(7) top: vec4<f32>,  // unorm8
}

#include "light.part.wgsl"
#include "lamps.part.wgsl"
#include "numbers.part.wgsl"
#include "earth.part.wgsl"
#include "fog.part.wgsl"

struct Varying {
    @builtin(position) position: vec4<f32>,
    @location(0) uv: vec2<f32>,
    @location(1) color: vec3<f32>,
    @location(2) at: vec2<f32>,
    @location(3) world: vec2<f32>,
    @location(4) lie: vec3<f32>,
    @location(5) lamp: vec3<f32>,
    @location(6) high: f32,
    @location(7) wide: vec3<f32>,
    @location(8) low: vec4<f32>,
    @location(9) top: vec4<f32>,
    @location(10) @interpolate(flat) mean: vec3<f32>,  // of the lowest layer's texture: its last, smallest copy
    @location(11) fog: vec3<f32>,  // what lamps give the fog there
}

@vertex
fn vs(piece: Piece, shape: Corner) -> Varying {
    let place = vec4<f32>(shape.place);
    let flat_ = piece.at.xy + place.xy * piece.at.z;
    let lift = f32(shape.lift.x) / 64.0;
    let at = on_screen(flat_) - vec2<f32>(0.0, lift * door.zoom);
    let world = flat_ + vec2<f32>(lift * 0.40, -lift * 0.29);
    var out: Varying;
    out.position = door_place(at);
    // A coarser piece lies under a finer one wherever both are.
    out.position.z = clamp(how_deep(flat_, lift) + max(piece.first.z - numbers.art.y, 0.0) * 70.0 / how_far(), 0.001, 0.999);
    out.high = lift;
    out.uv = piece.first.xy + place.zw * piece.at.w;
    out.color = shape.color.xyz;
    out.at = at;
    out.world = world;
    out.lie = shape.lie.yzw;
    let q = world * vec2<f32>(1.0, 2.0);
    out.wide = vec3<f32>(grain_of_corner(R1 * q * 0.0052) - 0.5, grain_of_corner(R1 * q * 0.011) - 0.5, grain_of_corner(q * 0.00095 + vec2<f32>(3.7, 1.3)));
    out.lamp = vec3<f32>(0.0);
    out.fog = slope_light(flat_, lift);
    if (numbers.art.w > 0.5) {
        // Where pixels do not ask the lamps, corners do.
        if (numbers.hour.mood.w > 0.5) { out.lamp = lamplight(flat_); } else { out.lamp = lamps_at_corner(flat_, 0.0, vec3<f32>(0.0, 0.0, 1.0)); }
    }
    out.low = shape.low;
    out.top = shape.top;
    out.mean = textureSampleLevel(art, door_round, vec2<f32>(0.5), u32(numbers.looks[0].how.x + 0.5), 16.0).rgb;
    return out;
}

fn of_paint(i: u32, low: vec4<f32>, top: vec4<f32>) -> f32 { if (i < 5u) { return low[i - 1u]; } return top[i - 5u]; }

@fragment
fn fs(v: Varying) -> @location(0) vec4<f32> {
    let dx = dpdx(v.uv);
    let dy = dpdy(v.uv);
    let wx = dpdx(v.world);
    let wy = dpdy(v.world);
    let hx = dpdx(v.high);
    let hy = dpdy(v.high);
    let low_change = fwidth(v.low);
    let top_change = fwidth(v.top);
    let px = door.zoom * door.scale;
    let oct = smoothstep(0.60, 0.75, door.zoom);
    let under = smoothstep(0.85, 0.50, px);
    let much = smoothstep(MEADOW_ZOOM, MEADOW_FULL, door.zoom);
    let q = v.world * vec2<f32>(1.0, 2.0);
    let qx = wx * vec2<f32>(1.0, 2.0);
    let qy = wy * vec2<f32>(1.0, 2.0);
    let lean = (v.lie.xy - vec2<f32>(0.50196)) * 7.97;
    let n = normalize(vec3<f32>(-lean, 1.0));
    let steep = smoothstep(0.80, 0.52, n.z);
    let high = v.color.z * 48.0;
    let lies = soil(q, qx, qy, v.wide.xy * 40.0);
    // The lowest layer, and how high its blades stand here: they reach into what lies over it.
    let floor_ = u32(numbers.looks[0].how.x + 0.5);
    let base = textureSampleLevel(art, door_round, v.uv * numbers.mixes[0].x, floor_, level_of(textureDimensions(art), dx * numbers.mixes[0].x, dy * numbers.mixes[0].x));
    let h = dot(base.rgb - v.mean, vec3<f32>(0.30, 0.55, 0.15));
    let hx_ = dpdx(h);
    let hy_ = dpdy(h);

    // Colour so far, how much of what is under it shows, the textures' own alpha, how much of it is rock, and its relief.
    var own = vec3<f32>(0.0);
    var left = 1.0;
    var rough = 0.0;
    var stony = 0.0;
    var bump = 0.0;
    var wet = 0.0;
    // The layer that shows most, and how much of it there is.
    var top = vec2<f32>(0.0);
    for (var i = 8u; i > 0u; i--) {
        let covers = of_paint(i, v.low, v.top);
        let change = of_paint(i, low_change, top_change);
        let margin = 4.0 * change;
        let look = numbers.looks[i];
        let kind_ = floor(look.more.w * 0.5);
        if (kind_ == 1.0 || covers + margin <= 0.022) { continue; }
        let cover = covers + look.how.w - 0.5;
        let soft = max(max(look.how.y, change * 0.7), 0.000001);
        let free = smoothstep(0.0, 0.22, covers) * (1.0 - smoothstep(0.80, 1.0, covers)) * (1.0 - under);
        if (kind_ != 4.0 && cover + 0.5 * look.how.z + 0.435 * free + margin <= -soft) { continue; }
        let vary = look.more.w - kind_ * 2.0;
        let layer = u32(look.how.x + 0.5);
        let copies = numbers.mixes[i].x;
        let rock = kind_ == 2.0;
        var c = painted(v.uv * copies, dx * copies, dy * copies, layer, vary);
        if (rock && steep > 0.0) { c = mix(c, wall(v.world, v.high, wx, wy, hx, hy, n, layer, vary), steep); }
        var lum = 0.0;
        if (rock) {
            // The painting has its own hollows: they catch the light too.
            lum = dot(c.rgb, vec3<f32>(0.33));
            let from_ = sun_side();
            lum = clamp((-dpdx(lum) * from_.x - dpdy(lum) * from_.y) * 5.6, -0.5, 0.5);
        }
        // An edge where the coverage passes a half, pushed to and fro by the texture's alpha, the blades of what is under it, and
        // chance: the land is told in squares and must not look it.
        var e = cover + (c.a - 0.5) * look.how.z + (lies.r - 0.5) * 0.87 * free;
        if (kind_ == 4.0) { e += h * EDGE_REACH * much; }
        let a = smoothstep(-soft, soft, e) * smoothstep(0.022, 0.092, covers) * look.tint.a;
        if (a <= 0.002) { continue; }
        var one = as_light(c.rgb * look.tint.rgb);
        if (rock) { one = stone_of(one, c, q, high, n, steep, v.wide, oct); }
        // Darker where it is wet.
        let water_ = u32(numbers.mixes[i].y + 0.5);
        if (water_ > 0u) { one *= mix(vec3<f32>(1.0), vec3<f32>(0.60, 0.66, 0.72), smoothstep(0.18, 0.5, of_paint(water_, v.low, v.top))); }
        let shows = a * left;
        own += one * shows;
        rough += c.a * shows;
        wet += numbers.mixes[i].z * shows;
        if (shows > top.y) { top = vec2<f32>(f32(i), shows); }
        if (rock) { stony += shows; bump += lum * shows; }
        left *= 1.0 - a;
        if (left < 0.01) { break; }
    }
    if (left >= 0.01) {
        let look = numbers.looks[0];
        let c = varied(v.uv * numbers.mixes[0].x, dx * numbers.mixes[0].x, dy * numbers.mixes[0].x, floor_, look.more.w - floor(look.more.w * 0.5) * 2.0, base);
        var one = as_light(c.rgb * look.tint.rgb);
        if (floor(look.more.w * 0.5) == 3.0) { one *= meadow_tint(one, h, hx_, hy_, n, lies.g, high); }
        own += one * left;
        rough += c.a * left;
        wet += numbers.mixes[0].z * left;
        if (left > top.y) { top.x = 0.0; }
    }

    let tone = (v.color.y - 0.50196) * 2.0;
    // Broad patches, a little lighter and darker, so that no field is one flat colour: here lusher, there paler.
    let broad = v.wide.x;
    let patchy = v.wide.y * PATCHES + (lies.a - 0.5) * 0.26 * oct;
    own *= (1.0 + patchy) * (vec3<f32>(1.0) + tone * vec3<f32>(0.30, 0.06, -0.20) + broad * vec3<f32>(0.32, 0.10, -0.10));
    // Snow: on the heights all year, first where it can lie; in winter on the plain, blown thin here and there.
    let drift = (lies.b - 0.5) * (1.0 - under);
    let up = smoothstep(numbers.hour.how.x - 1.2, numbers.hour.how.x + 2.2, high + (n.z - 0.62) * 9.0 + drift * 6.0 + (rough - 0.5) * 2.4) * smoothstep(0.34, 0.52, n.z + drift * 0.12);
    let lying = smoothstep(0.0, 0.16, numbers.hour.how.y * 1.25 - 0.42 + drift * 0.62 + (rough - 0.5) * 0.20 - (1.0 - n.z) * 1.1) * step(0.01, numbers.hour.how.y);
    let snow = clamp(max(up, lying), 0.0, 1.0);
    let near_ = clamp((px - 2.4) * 0.35, 0.0, 1.0);
    var snow_grain = 1.0;
    if (near_ > 0.0) {
        let grit_ = grit_of(own, q, qx, qy);
        own *= 1.0 + near_ * grit_ * (1.0 - snow);
        snow_grain = 1.0 + near_ * grit_ * 0.55 * snow;
    }
    // It is blue in its shadows of itself and white where the light falls. The land's patches and drifts
    // are kept in it, or a field of snow is one flat sheet.
    own = mix(own, vec3<f32>(0.90, 0.985, 1.13) * SNOW * (1.0 + drift * 0.55) * (1.0 + patchy) * snow_grain, snow);

    let open = v.color.x;
    let sun_ = over_ridge(v.lie.z);
    let low = 1.0 - smoothstep(0.12, 0.90, numbers.hour.sun.w);
    let stands = mix(0.40, 0.10, stony) * low;
    let face = clamp((dot(n, to_sun()) + stands) / (1.0 + stands * 0.4) + bump * (1.0 - snow), 0.0, 1.0);
    // Broken ground is lit a little even where it leans away.
    let bright = numbers.hour.sun.rgb * sun_ * (face * 0.94 + 0.06);
    let round = numbers.hour.sky.rgb * (0.42 + 0.58 * n.z) * (HOLLOWS + (1.0 - HOLLOWS) * open) + numbers.hour.ground.rgb * (0.30 + 0.70 * (1.0 - n.z)) * (0.4 + 0.6 * open);
    // What lamps throw on snow is pressed down softly as it grows (as in `mooded`): pools stay warm and
    // graded, and between them the snow is the cold sky's. Unsnowed ground takes its lamp light as before.
    let lamp_lum = dot(v.lamp, vec3<f32>(0.25, 0.60, 0.15));
    let fall = lamp_lum / (lamp_lum + 0.30);
    let lamp_use = v.lamp / (1.0 + snow * lamp_lum * 3.2) * mix(vec3<f32>(1.0), vec3<f32>(1.25, 0.85, 0.60), snow) * mix(1.0, fall * fall, snow);
    var light = own * (bright + round + lamp_use) / (1.0 + snow * lamp_lum * 0.7);
    if (numbers.hour.mood.x > 0.0) {
        // From afar the relief is finer than a pixel.
        let which = u32(top.x + 0.5);
        let copies = numbers.mixes[which].x;
        // Reading the painting three times more is for a strong machine; another keeps what it has.
        let deep = select(0.0, smoothstep(0.7, 1.6, px) * (1.0 - snow) * mix(0.45, 1.0, wet), numbers.hour.mood.w > 0.5);
        let m = relief(n, v.uv * copies, dx * copies, dy * copies, u32(numbers.looks[which].how.x + 0.5), qx, qy, deep);
        let soaked = wet * numbers.hour.mood.y * (1.0 - snow);
        let pool = soaked * smoothstep(0.54, 0.66, lies.r + v.wide.y * 0.35) * smoothstep(0.9, 0.98, n.z);
        let flat_ = v.world - vec2<f32>(v.high * 0.40, -v.high * 0.29);
        light = mix(light, mooded(own, bright * mix(1.0, 0.75 + 0.5 * m.z, soaked) + round, v.lamp, flat_, m, n, soaked, pool, sun_, snow), numbers.hour.mood.x);
    }
    // Snow glitters under sun and moon, and every ridge has a thin edge of sky on it.
    let turned = 1.0 - max(dot(n, to_eye()), 0.0);
    let turned2 = turned * turned;
    light += numbers.hour.sky.rgb * (turned2 * turned2) * 0.55 * smoothstep(3.5, 7.0, high) * open;
    if (snow > 0.0 && px > 0.8) { light += numbers.hour.sun.rgb * sun_ * snow * grit(q, qx, qy).b * 0.8 * face; }
    return vec4<f32>(up_the_slope(as_seen(light), v.world - vec2<f32>(v.high * 0.40, -v.high * 0.29), v.high, v.fog), 1.0) * door_cover(v.at);
}
