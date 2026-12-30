// One piece of a surface: its triangles. `scripts/shaders.mjs` of Vein puts its door prelude in front and writes
// shaders.gen.blood.
#include "records.part.wgsl"

struct Corner {
    @location(2) place: vec4<u32>,  // u16: x and y, and across and down the texture, in steps
    // Of the ground: how open the sky is, its tone (a half is none), its height over 48 steps, how far the layer covers.
    // Of water: how far out from land over 9 tiles, how much waves break here, how fast it runs, how far it covers.
    @location(3) color: vec4<f32>,  // unorm8
    // Without a sky it is the colour that is multiplied into the texture.
    // The paint over 255; how the ground leans along x and along y, a half being level; and how high the sun must
    // stand to be seen from here.
    @location(4) lie: vec4<f32>,  // unorm8
    @location(5) lift: vec2<i32>,  // i16: how far it is lifted, in 64ths of a point
}

#include "light.part.wgsl"
#include "lamps.part.wgsl"
#include "numbers.part.wgsl"
#include "earth.part.wgsl"
#include "fog.part.wgsl"

struct Varying {
    @builtin(position) position: vec4<f32>,
    @location(0) uv: vec2<f32>,
    @location(1) color: vec4<f32>,
    @location(2) @interpolate(flat) tint: vec4<f32>,
    @location(3) @interpolate(flat) how: vec4<f32>,
    @location(4) @interpolate(flat) more: vec2<f32>,  // band, vary
    @location(5) at: vec2<f32>,
    @location(6) world: vec2<f32>,
    @location(7) lie: vec3<f32>,  // the lean along x and y, and what the sun must stand over
    @location(8) lamp: vec3<f32>,
    @location(9) high: f32,  // how far it is lifted
    @location(10) wide: vec3<f32>,  // what changes slowly over the land: lusher or paler, lighter or darker, which stone
    @location(11) fog: vec3<f32>,  // what lamps give the fog there
}

// Water: the bed shows through where it is shallow and is lost where it is deep, red first; the sky lies on its waves, the
// sun or the moon breaks on them, and it foams along the shore. `q` is the place on the level, `out` tiles from land.
fn water(q: vec2<f32>, qx: vec2<f32>, qy: vec2<f32>, v: Varying, bed: vec3<f32>, lies: vec4<f32>, px: f32) -> vec3<f32> {
    let out = v.color.x * 9.0;
    // From high up there are no single waves, only their sheen in broad streaks.
    let close = smoothstep(0.35, 1.5, px);
    let t = door.time;
    // Long swells one way, and the same smaller and turned across them.
    let long = waves(q + t * vec2<f32>(2.78, -0.61), qx, qy);
    var slope = vec2<f32>(0.0);
    var h = 0.5;
    var spark = 0.0;
    if (close > 0.0) {
        let k = 2.47;
        let small = waves((vec2<f32>(q.y, -q.x) + t * vec2<f32>(1.67, -0.61)) * k, vec2<f32>(qx.y, -qx.x) * k, vec2<f32>(qy.y, -qy.x) * k);
        h = long.x * 0.7 + small.x * 0.3;
        slope = seen_way(long.yz * 0.7 + vec2<f32>(-small.z, small.y) * 0.3 * k) * close;
        spark = small.w;
    }
    // Sheen in broad streaks, and smaller ones in them.
    let far = vec2<f32>(0.27, 0.60);
    let sheen_ = soil((R1 * q) * far + vec2<f32>(t * 0.68, t * 0.32), (R1 * qx) * far, (R1 * qy) * far, vec2<f32>(0.0));
    let broad = sheen_.g - 0.5;
    let streak = (sheen_.r - 0.5) * 1.15 * smoothstep(0.08, 0.45, px);
    let lit_ = over_ridge(v.lie.z);
    let day = numbers.hour.sun.rgb * lit_ * 0.62 + numbers.hour.sky.rgb;
    // How much water is over the bed, in no measure but that of its look.
    let deep = smoothstep(0.42, 0.95, v.color.a) * 0.55 + out * WATER_DEEP + broad * 0.5 * min(out, 1.0);
    let through = exp(vec3<f32>(-2.30, -0.92, -0.72) * deep);
    let body = mix(vec3<f32>(0.020, 0.110, 0.105), vec3<f32>(0.010, 0.040, 0.066), smoothstep(0.6, 4.5, out + broad * 1.5));
    let ripple = 1.0 + (h - 0.5) * 0.9 * close * through.g;
    var c = (bed * through * ripple + body * (1.0 - through)) * day;
    // The sky on it: more of it on the far side of each wave.
    let face = clamp(WATER_FACE + slope.y * 0.95 - slope.x * 0.55 + (broad + streak) * 0.075, 0.015, 0.75);
    c += (numbers.hour.sky.rgb * 1.15 + numbers.hour.haze.rgb * numbers.hour.haze.w * 0.35) * face;
    // The path of light: a sun behind the land, as painters set it, breaks on whatever wave leans toward it.
    let low = 1.0 - smoothstep(0.25, 1.3, numbers.hour.sun.w);
    var glint = 0.0;
    if (close > 0.0) {
        glint = smoothstep(0.66, 1.0, 0.44 + slope.y * 2.8 - slope.x * 3.2 + streak * 1.15 + broad * 0.6) * smoothstep(0.50, 0.74, spark) * close;
    }
    let face_sh = clamp(0.42 + broad + streak * 0.8, 0.0, 1.0);
    let face_sh2 = face_sh * face_sh;
    let sheen = face_sh2 * face_sh2 * (0.30 + 0.70 * low);
    c += numbers.hour.sun.rgb * lit_ * (glint * (WATER_GLINT + 1.5 * low + 0.5 * numbers.hour.sky.w) + sheen * (0.03 + 0.09 * low)) * smoothstep(0.3, 1.2, out + 0.25);
    // Lamps by the water lie on it as long broken lights.
    c += v.lamp * (0.05 + face * 1.3 + glint * 1.5);
    // Foam: a thin line that comes and goes on every shore, and rows of breakers where the sea runs in.
    let edge = v.color.a;
    let torn = long.w;
    let lap = 0.560 + 0.035 * sin(t * 0.7 + lies.a * 9.0);
    var foam = smoothstep(0.075, 0.0, abs(edge - lap)) * smoothstep(0.42, 0.70, torn) * WATER_FOAM;
    let run = fract(out * 0.55 + t * 0.085 + v.wide.y * 1.3);
    foam += v.color.y * smoothstep(0.0, 0.10, run) * smoothstep(0.42, 0.10, run) * smoothstep(0.42, 0.72, torn + v.color.y * 0.12) * smoothstep(2.3, 0.4, out) * 0.95;
    return mix(c, vec3<f32>(0.80, 0.86, 0.88) * day, clamp(foam, 0.0, 0.9));
}

const WATER_FACE: f32 = 0.085; // 0..0.5 water: sky lying on it
const WATER_DEEP: f32 = 0.62; // 0.1..2 water: how fast the bed is lost
const WATER_GLINT: f32 = 0.09; // 0..1 water: glitter under a high sun
const WATER_FOAM: f32 = 0.55; // 0..1.5 water: foam on the shore

@vertex
fn vs(piece: Piece, shape: Corner) -> Varying {
    let paint = min(u32(shape.lie.x * 255.0 + 0.5), 15u);
    let look = numbers.looks[paint];
    let place = vec4<f32>(shape.place);
    let flat_ = piece.at.xy + place.xy * piece.at.z;
    let lift = f32(shape.lift.x) / 64.0;
    let at = on_screen(flat_) - vec2<f32>(0.0, lift * door.zoom);
    // What the ground is made of is read a little aside for its height, or steep walls would be all streaks.
    let world = flat_ + vec2<f32>(lift * 0.40, -lift * 0.29);
    var out: Varying;
    out.position = door_place(at);
    // A coarser piece lies under a finer one wherever both are.
    out.position.z = clamp(how_deep(flat_, lift) + max(piece.first.z - numbers.art.y, 0.0) * 70.0 / how_far(), 0.001, 0.999);
    // The open sea is behind everything: its corners are too far off to be told how deep they are.
    if (piece.first.z > 8.5) { out.position.z = 0.9996; }
    out.high = lift;
    out.uv = piece.first.xy + place.zw * piece.at.w + fract(look.more.xy * door.time);
    out.color = shape.color;
    out.tint = look.tint;
    out.how = look.how;
    out.more = look.more.zw;
    out.at = at;
    out.world = world;
    out.lie = shape.lie.yzw;
    let q = world * vec2<f32>(1.0, 2.0);
    out.wide = vec3<f32>(grain_of_corner(R1 * q * 0.0052) - 0.5, grain_of_corner(R1 * q * 0.011) - 0.5, grain_of_corner(q * 0.00095 + vec2<f32>(3.7, 1.3)));
    out.lamp = vec3<f32>(0.0);
    out.fog = slope_light(flat_, lift);
    if (numbers.art.w > 0.5) {
        out.lamp = lamps_at_corner(flat_, 0.0, vec3<f32>(0.0, 0.0, 1.0));
    }
    return out;
}

// The meadow: grass, its colour turned toward a cool olive, in broad patches of straw and moss, mossier where a slope faces
// away from the sun and drier on hilltops; from near its blades stand up. And what lies over grass with an edge (`tufted`) has
// that edge pushed back by the same blades, so that tufts reach into a path. Gives a colour to multiply the layer's own light
// by, and the push (w). `base` is the layer's own texture here; the brightness of a grass texture is how high its blades stand.
fn meadow(v: Varying, c: vec4<f32>, base: vec4<f32>, n: vec3<f32>, field: f32, tufted: bool) -> vec4<f32> {
    if (tufted) {
        let much = smoothstep(MEADOW_ZOOM, MEADOW_FULL, door.zoom);
        if (much <= 0.0) { return vec4<f32>(1.0, 1.0, 1.0, 0.0); }
        let under_ = u32(v.more.x + 0.5);
        return vec4<f32>(1.0, 1.0, 1.0, tall(textureSampleLevel(art, door_round, v.uv, under_, level_of(textureDimensions(art), dpdx(v.uv), dpdy(v.uv))), under_) * EDGE_REACH * much);
    }
    let h = tall(base, u32(v.how.x + 0.5));
    let tint = meadow_tint(as_light(c.rgb * v.tint.rgb), h, dpdx(h), dpdy(h), n, field, v.color.z * 48.0);
    return vec4<f32>(tint, 0.0);
}

// Without a sky: the texture under its colour, its edge where the colour's alpha passes a half.
fn as_painted(v: Varying, c: vec4<f32>, change: f32) -> vec4<f32> {
    var a = clamp(v.color.a + v.how.w, 0.0, 1.0);
    if (v.how.y > 0.0 || v.how.z > 0.0) {
        let soft = max(max(v.how.y, change * 0.7), 0.000001);
        let e = v.color.a + v.how.w - 0.5 + (c.a - 0.5) * v.how.z;
        a = smoothstep(-soft, soft, e);
        if (v.more.x > 0.0) { a *= 1.0 - smoothstep(-soft, soft, e - v.more.x); }
    }
    return vec4<f32>(c.rgb * v.color.rgb * v.tint.rgb, 1.0) * a * v.tint.a * door_cover(v.at);
}

@fragment
fn fs(v: Varying) -> @location(0) vec4<f32> {
    let dx = dpdx(v.uv);
    let dy = dpdy(v.uv);
    let wx = dpdx(v.world);
    let wy = dpdy(v.world);
    let hx = dpdx(v.high);
    let hy = dpdy(v.high);
    let change = fwidth(v.color.a);
    let px = door.zoom * door.scale;
    // The finer grain of stone comes in from zoom 0.6 to 0.75.
    let oct = smoothstep(0.60, 0.75, door.zoom);
    // From far enough that the finest grain is under a pixel, the edge and snow noise are left out, softer and softer.
    let under = smoothstep(0.85, 0.50, px);
    let q = v.world * vec2<f32>(1.0, 2.0);
    let kind_ = floor(v.more.y * 0.5);
    let wet = kind_ == 1.0;
    let rock = kind_ == 2.0;
    let vary = v.more.y - kind_ * 2.0;
    // The way the ground faces, from its lean.
    let lean = (v.lie.xy - vec2<f32>(0.50196)) * 7.97;
    let n = normalize(vec3<f32>(-lean, 1.0));
    let steep = smoothstep(0.80, 0.52, n.z);
    // Where a layer ends: `cover` over nought is inside. The texture, the borders' wandering and the blades of what it lies
    // over push it to and fro, each only so far, so that most of what will not show is known before anything is read.
    let edged = numbers.hour.how.w >= 0.5 && (v.how.y != 0.0 || v.how.z != 0.0);
    let cover = v.color.a + v.how.w - 0.5;
    let soft = max(max(v.how.y, change * 0.7), 0.000001);
    let free = smoothstep(0.0, 0.22, v.color.a) * (1.0 - smoothstep(0.80, 1.0, v.color.a)) * (1.0 - under);
    let least = select(0.022, 0.405, wet);
    let strays = 0.435 * free;
    // Not right up to where it begins: a grass blade's light is told from the pixel beside it, which must not have stopped.
    let margin = 4.0 * change;
    if (edged && (v.color.a + margin <= least || (kind_ != 4.0 && cover + 0.5 * v.how.z + strays + margin <= -soft))) { return vec4<f32>(0.0); }
    let qx = wx * vec2<f32>(1.0, 2.0);
    let qy = wy * vec2<f32>(1.0, 2.0);
    let lies = soil(q, qx, qy, v.wide.xy * 40.0);
    let layer = u32(v.how.x + 0.5);
    var c = vec4<f32>(1.0);
    var base = vec4<f32>(1.0);
    // Out on the water nothing is read of its texture: that only moves its edge, and none is near.
    let open_ = wet && cover - 0.5 * v.how.z - strays > soft && v.color.a > least + 0.07;
    if (numbers.art.x > 0.5 && !open_) {
        base = textureSampleLevel(art, door_round, v.uv, layer, level_of(textureDimensions(art), dx, dy));
        c = base;
        if (!wet) { c = varied(v.uv, dx, dy, layer, vary, base); }
        // A wall is painted as it faces the eye, or its texture would run down it in streaks.
        if (rock && steep > 0.0) {
            c = mix(c, wall(v.world, v.high, wx, wy, hx, hy, n, layer, vary), steep);
        }
    }
    if (numbers.hour.how.w < 0.5) { return as_painted(v, c, change); }
    var meadow_ = vec4<f32>(1.0, 1.0, 1.0, 0.0);
    if (kind_ >= 3.0 && numbers.art.x > 0.5) { meadow_ = meadow(v, c, base, n, lies.g, kind_ == 4.0); }
    if (edged && cover + (c.a - 0.5) * v.how.z + meadow_.w + strays <= -soft) { return vec4<f32>(0.0); }
    var a: f32;
    if (!edged) {
        a = clamp(v.color.a + v.how.w, 0.0, 1.0);
    } else {
        // An edge where the coverage passes a half, pushed to and fro by the texture's alpha.
        var e = cover + (c.a - 0.5) * v.how.z + meadow_.w;
        // Shores and borders wander: the land is told in squares and must not look it.
        e += (lies.r - 0.5) * 0.87 * free;
        // It ends before the squares that it was left out of (where it covers less than that, an app need make none).
        a = smoothstep(-soft, soft, e) * smoothstep(least, least + 0.07, v.color.a);
    }
    if (a <= 0.002) { return vec4<f32>(0.0); }
    if (wet) {
        // The bed is lost where it is deep: seven tiles out hardly a hundredth of it comes through.
        var bed = vec3<f32>(0.18, 0.14, 0.09);
        if (v.color.x * 9.0 < 7.0) { bed = as_light(textureSampleLevel(art, door_round, v.uv * 1.3, u32(v.more.x + 0.5), level_of(textureDimensions(art), dx * 1.3, dy * 1.3)).rgb * vec3<f32>(0.70, 0.68, 0.58)); }
        return vec4<f32>(as_seen(water(q, qx, qy, v, bed, lies, px)), 1.0) * a * v.tint.a * door_cover(v.at);
    }

    let tone = (v.color.y - 0.50196) * 2.0;
    let high = v.color.z * 48.0;
    var own = as_light(c.rgb * v.tint.rgb) * meadow_.xyz;
    // Broad patches, a little lighter and darker, so that no field is one flat colour: here lusher, there paler.
    let broad = v.wide.x;
    let patchy = v.wide.y * PATCHES + (lies.a - 0.5) * 0.26 * oct;
    own *= (1.0 + patchy) * (vec3<f32>(1.0) + tone * vec3<f32>(0.30, 0.06, -0.20) + broad * vec3<f32>(0.32, 0.10, -0.10));
    var bump = 0.0;
    if (rock) {
        own = stone_of(own, c, q, high, n, steep, v.wide, oct);
        // The painting has its own hollows: they catch the light too.
        let lum = dot(c.rgb, vec3<f32>(0.33));
        let from_ = sun_side();
        bump = clamp((-dpdx(lum) * from_.x - dpdy(lum) * from_.y) * 5.6, -0.5, 0.5);
    }
    // From near by the painting runs out of grain, so it is given some of its own: fine, and lit as if it were a relief.
    // Each size of it lies turned from the last, or it would look woven.
    let near_ = clamp((px - 2.4) * 0.35, 0.0, 1.0);
    // Snow: on the heights all year, first where it can lie; in winter on the plain, blown thin here and there.
    let drift = (lies.b - 0.5) * (1.0 - under);
    let up = smoothstep(numbers.hour.how.x - 1.2, numbers.hour.how.x + 2.2, high + (n.z - 0.62) * 9.0 + drift * 6.0 + (c.a - 0.5) * 2.4) * smoothstep(0.34, 0.52, n.z + drift * 0.12);
    let lying = smoothstep(0.0, 0.16, numbers.hour.how.y * 1.25 - 0.42 + drift * 0.62 + (c.a - 0.5) * 0.20 - (1.0 - n.z) * 1.1) * step(0.01, numbers.hour.how.y);
    let snow = clamp(max(up, lying), 0.0, 1.0);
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
    // Under a low sun level ground would be all but dark; grass stands up into its light, and glows.
    let low = 1.0 - smoothstep(0.12, 0.90, numbers.hour.sun.w);
    let stands = select(0.40, 0.10, rock) * low;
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
    // Snow glitters under sun and moon, and every ridge has a thin edge of sky on it.
    let turned = 1.0 - max(dot(n, to_eye()), 0.0);
    let turned2 = turned * turned;
    light += numbers.hour.sky.rgb * (turned2 * turned2) * 0.55 * smoothstep(3.5, 7.0, high) * open;
    if (snow > 0.0 && px > 0.8) { light += numbers.hour.sun.rgb * sun_ * snow * grit(q, qx, qy).b * 0.8 * face; }
    let flat_ = v.world - vec2<f32>(v.high * 0.40, -v.high * 0.29);
    return vec4<f32>(up_the_slope(as_seen(light), flat_, v.high, v.fog), 1.0) * a * v.tint.a * door_cover(v.at);
}
