// What every shader of the ground has: its numbers and pictures, the chance they hold, how a texture is read, and all that
// sets its look, after light.part.wgsl and lamps.part.wgsl. `surface.wgsl` paints layer over layer, `mixed.wgsl` all of them at once.
struct Look {
    tint: vec4<f32>,
    how: vec4<f32>,  // texture, soft, ragged, cover
    more: vec4<f32>,  // copies of the texture gone by in a second across and down, band (of water the texture of its bed, of what is tufted that of the grass under it), vary: and 2 more if it is water, 4 if rock, 6 if meadow, 8 if tufted
}

struct Numbers {
    sun: vec4<f32>,
    sky: vec4<f32>,
    ground: vec4<f32>,
    haze: vec4<f32>,
    how: vec4<f32>,
    mood: vec4<f32>,  // how the hour is felt (`Sky.mood`)
    art: vec4<f32>,  // 1 when there are textures; how coarse what is seen now is; how dark it is, how many lamps
    looks: array<Look, 16>,
    mixes: array<vec4<f32>, 16>,  // of ground whose layers are painted at once: copies of the texture to one of the place given, the paint of the water that darkens it, or 0, and how it gleams when it is wet
    lamps: array<vec4<f32>, 40>,  // where, how far they reach, how strong
    stands: array<vec4<f32>, 24>,  // what lamplight does not go through, along the tiles: from and to
    hides: array<vec4<f32>, 10>,  // for each lamp which of them are about it, a bit for each
    carried: array<vec4<f32>, 8>,  // of the first lamps, how they go in a second, from when and for how long
    grid: vec4<f32>,  // the patches of land that `near` is for: where the first begins, and how many there are to a point
    near: array<vec4<f32>, 144>,  // for each of 12 by 12 patches the lamps that reach it, four to a number
}
@group(0) @binding(3) var<uniform> numbers: Numbers;
@group(0) @binding(4) var art: texture_2d_array<f32>;
@group(0) @binding(5) var chance: texture_2d_array<f32>;

// ---- The meadow: every number that sets the look of grass. ----
const MEADOW_ZOOM: f32 = 0.45; // below this zoom of the eye only the grade of the meadow is worked out, no patches
const MEADOW_FULL: f32 = 0.9; // and from this one its patches are all there: they come in little by little
const MEADOW_SAT: f32 = 0.80; // 0..1 how much of grass's own colour stays: a quarter less than painted
const MEADOW_DIM: f32 = 0.86;
// How broad its patches are stands in scripts/soil.mjs (`field`).
const MOSS_TO: f32 = 0.26; // 0.25..0.45 patch value below which all is dark moss
const MOSS_FROM: f32 = 0.54; // 0.38..0.60 patch value above which none is moss
const STRAW_FROM: f32 = 0.50; // 0.45..0.65 patch value where dry straw starts to show
const STRAW_TO: f32 = 0.82; // 0.56..0.85 patch value where all is dry straw
const MOSS_TINT: vec3<f32> = vec3<f32>(0.62, 0.74, 0.74); // grass turned to dark moss, times the graded colour
const STRAW_TINT: vec3<f32> = vec3<f32>(1.42, 1.14, 0.96); // grass turned to dry straw, times the graded colour
const SLOPE_FROM: f32 = 0.04; // 0..0.2 how far a slope must face away from the sun before it turns mossy
const SLOPE_TO: f32 = 0.36; // 0.2..0.6 where a slope facing away is all mossy
const SLOPE_MOSS: f32 = 0.60; // 0..1 how far such a slope goes toward moss
const SLOPE_DIM: f32 = 0.20; // 0..0.5 how much darker its own light is there
const HILL_FROM: f32 = 3.0; // 2..4 steps up where hilltops begin to dry
const HILL_TO: f32 = 5.0; // 4..6 steps up where they are all dry
const HILL_DRY: f32 = 0.55; // 0..1 how far a hilltop turns to straw
const BLADE_ZOOM: f32 = 1.5; // blades begin to show above this zoom, and are full at BLADE_FULL
const BLADE_FULL: f32 = 2.4; // 2..3.5 zoom where blades are full
const BLADE_LEVEL: f32 = 2.0; // 0..4 how much brighter tips lift and darker roots sink, by brightness alone
const BLADE_GAIN: f32 = 3.5; // 1..8 how strongly bright tips catch the sun by its direction
const BLADE_LIMIT: f32 = 0.45; // 0..0.8 most that roots darken or tips lighten
const EDGE_REACH: f32 = 3.5; // 0..6 how far tall grass pushes back the edge of what lies over it

fn lamps_now() -> vec2<f32> { return numbers.art.zw; }

// Chance that changes softly from one whole number to the next, 0 to 1. The picture holds a number for each, and the
// sampler mixes the four round a place in one go. Whatever lies still on the land and is small enough to repeat is not
// asked for here but read from `soil`, where it is worked out already (scripts/soil.mjs): each `grain` costs a read.
fn grain(p: vec2<f32>) -> f32 {
    let i = floor(p);
    let f = p - i;
    return textureSampleLevel(chance, door_round, (i + f * f * (3.0 - 2.0 * f) + 0.5) / 512.0, 1, 0.0).a;
}

const SOIL: f32 = 768.0; // points of the land that the first layer of `chance` covers
const GRIT: f32 = 128.0; // and the second
// What lies still on the land at `q`: how borders wander, the meadow's patches, how snow drifts, light and dark patches,
// 0 to 1 each. Its places are drawn a little aside by `aside`, which changes slowly over the land, so that nobody sees it repeat.
fn soil(q: vec2<f32>, qx: vec2<f32>, qy: vec2<f32>, aside: vec2<f32>) -> vec4<f32> { return textureSampleLevel(chance, door_round, (q + aside) / SOIL, 0, level_of(textureDimensions(chance), qx / SOIL, qy / SOIL)); }
// The land from near by at `q`: grit, blades of grass, the glitter of snow.
fn grit(q: vec2<f32>, qx: vec2<f32>, qy: vec2<f32>) -> vec4<f32> { return textureSampleLevel(chance, door_round, q / GRIT, 1, level_of(textureDimensions(chance), qx / GRIT, qy / GRIT)); }

// Chance for a corner of the land, without a picture.
fn thrown(i: vec2<f32>) -> f32 {
    var n = vec2<u32>(vec2<i32>(i) + 32768) * vec2<u32>(0x27d4eb2du, 0x165667b1u);
    var h = n.x ^ n.y;
    h = (h ^ (h >> 15u)) * 0x85ebca6bu;
    h = (h ^ (h >> 13u)) * 0xc2b2ae35u;
    return f32((h ^ (h >> 16u)) >> 8u) / 16777216.0;
}
fn grain_of_corner(p: vec2<f32>) -> f32 {
    let i = floor(p);
    let f = p - i;
    let u = f * f * (3.0 - 2.0 * f);
    return mix(mix(thrown(i), thrown(i + vec2<f32>(1.0, 0.0)), u.x), mix(thrown(i + vec2<f32>(0.0, 1.0)), thrown(i + vec2<f32>(1.0, 1.0)), u.x), u.y);
}

const R1 = mat2x2<f32>(0.80, 0.60, -0.60, 0.80);
const R2 = mat2x2<f32>(0.28, 0.96, -0.96, 0.28);
const R3 = mat2x2<f32>(-0.45, 0.893, -0.893, -0.45);

const WAVES: f32 = 256.0; // points that the third layer of `chance` covers
// Waves at `q`: how high, how they lean across and down over 1.3 points, and where foam is torn.
fn waves(q: vec2<f32>, qx: vec2<f32>, qy: vec2<f32>) -> vec4<f32> {
    let w = textureSampleLevel(chance, door_round, q / WAVES, 2, level_of(textureDimensions(chance), qx / WAVES, qy / WAVES));
    return vec4<f32>(w.x, (w.yz - 0.50196) * 0.5, w.w);
}

const SNOW: f32 = 0.40; // 0.1..0.8 how white snow is
const PATCHES: f32 = 0.44; // 0..1.2 land: broad light and dark patches
const HOLLOWS: f32 = 0.25; // 0..1 land: how light deep hollows stay

// From below zoom 0.6 a layer is read once: the second, turned copy comes in smoothly from 0.6 to 0.75 and is skipped at zero.
fn varied(uv: vec2<f32>, dx: vec2<f32>, dy: vec2<f32>, layer: u32, vary: f32, c: vec4<f32>) -> vec4<f32> {
    let keep = vary * smoothstep(0.60, 0.75, door.zoom);
    if (keep <= 0.0) { return c; }
    // The same texture, larger and turned a quarter, so that a repeat stops showing.
    let turned = vec2<f32>(uv.y, -uv.x) * 0.41 + vec2<f32>(0.31, 0.73);
    return mix(c, textureSampleLevel(art, door_round, turned, layer, level_of(textureDimensions(art), vec2<f32>(dx.y, -dx.x) * 0.41, vec2<f32>(dy.y, -dy.x) * 0.41)), keep);
}

fn painted(uv: vec2<f32>, dx: vec2<f32>, dy: vec2<f32>, layer: u32, vary: f32) -> vec4<f32> {
    return varied(uv, dx, dy, layer, vary, textureSampleLevel(art, door_round, uv, layer, level_of(textureDimensions(art), dx, dy)));
}

// A place of a wall as each way along the tiles sees it: along the one, along the other, and up.
fn sides(world: vec2<f32>, high: f32) -> vec3<f32> {
    let g = vec2<f32>(world.x - high * 0.40, (world.y + high * 0.29) * 2.0);
    return vec3<f32>((g.y - g.x) * 0.7071, (g.x + g.y) * 0.7071, -high * 1.1547);
}

// How much higher than the mean of its texture a blade of grass stands here. The mean is its last, smallest copy.
fn tall(here: vec4<f32>, layer: u32) -> f32 {
    return dot(here.rgb - textureSampleLevel(art, door_round, vec2<f32>(0.5), layer, 16.0).rgb, vec3<f32>(0.30, 0.55, 0.15));
}

// ---- The ground in a mood (`Sky.mood`). ----
const RELIEF: f32 = 1.1; // 0..20 how high the highest of a painting stands over its joints, in points
const WET_DARK: f32 = 0.50; // 0..1 how much of its colour wet ground keeps

// Which way the ground faces by the heights in the alpha of its painting: that of `layer` at `uv`, read again a little to the
// right and down. Neighbouring pixels would tell it for nothing, but in blocks of two.
fn relief(n: vec3<f32>, uv: vec2<f32>, dx: vec2<f32>, dy: vec2<f32>, layer: u32, qx: vec2<f32>, qy: vec2<f32>, much: f32) -> vec3<f32> {
    if (much <= 0.0) { return n; }
    let far = max(1.0, 0.75 * door.zoom * door.scale);
    let level = level_of(textureDimensions(art), dx * far, dy * far);
    let h = textureSampleLevel(art, door_round, uv, layer, level).a;
    let hx = (textureSampleLevel(art, door_round, uv + dx * far, layer, level).a - h) / far;
    let hy = (textureSampleLevel(art, door_round, uv + dy * far, layer, level).a - h) / far;
    let det = qx.x * qy.y - qx.y * qy.x;
    if (abs(det) < 0.0000001) { return n; }
    let g = clamp(vec2<f32>(hx * qy.y - hy * qx.y, hy * qx.x - hx * qy.x) / det * RELIEF * much, vec2<f32>(-1.3), vec2<f32>(1.3));
    return normalize(n - vec3<f32>(g.x + g.y, g.y - g.x, 0.0) * 0.70710678);
}

// The light on ground of the colour `own` in a mood, the sun's and the sky's (`day`) and that of the lamps (`lamp`, as the
// corners have it). `wet` is how much it gleams, and water stands where `pool` is 1.
fn mooded(own: vec3<f32>, day: vec3<f32>, lamp: vec3<f32>, flat_: vec2<f32>, n: vec3<f32>, level: vec3<f32>, wet: f32, pool: f32, sun_: f32) -> vec3<f32> {
    let face = normalize(mix(n, level, pool * 0.85));
    // What is wet throws a lamp back in a narrow line toward it, and a puddle shows the flame itself.
    let gleam = 0.02 + 0.13 * wet + 0.75 * pool;
    let smooth_ = normalize(mix(face, level, 0.20 * wet));
    var on = lamp;
    var glint = vec3<f32>(0.0);
    if (numbers.mood.w > 0.5 && lamp.r > 0.0) {
        let g = lamps_on(flat_, 0.0, face, smooth_, mix(mix(12.0, 44.0, wet), 160.0, pool));
        on = g.on;
        glint = g.glint;
    }
    let eye = to_eye();
    let moon = pow(max(dot(face, normalize(to_sun() + eye)), 0.0), 48.0) * sun_;
    let away = 1.0 - max(dot(face, eye), 0.0);
    return own * mix(mix(1.0, WET_DARK, wet), 0.30, pool) * (day + on) + glint * gleam + (numbers.sun.rgb * moon * 0.9 + numbers.sky.rgb * (0.10 + away * away)) * (0.04 + 0.36 * wet + 0.6 * pool);
}

// The colour of a wall, painted as it faces the eye, or its texture would run down it in streaks: from both ways along the
// tiles, each as much as it faces that way.
fn wall(world: vec2<f32>, high: f32, wx: vec2<f32>, wy: vec2<f32>, hx: f32, hy: f32, n: vec3<f32>, layer: u32, vary: f32) -> vec4<f32> {
    let k = 1.0 / 205.0;
    let a_ = sides(world, high) * k;
    let ax = sides(wx, hx) * k;
    let ay = sides(wy, hy) * k;
    let nx2 = n.x * n.x;
    let ny2 = n.y * n.y;
    let nx4 = nx2 * nx2;
    let ny4 = ny2 * ny2;
    let w_ = nx4 / max(nx4 + ny4, 0.0001);
    var all = vec4<f32>(0.0);
    if (w_ > 0.03) { all += painted(a_.xz, ax.xz, ay.xz, layer, vary) * w_; }
    if (w_ < 0.97) { all += painted(a_.yz, ax.yz, ay.yz, layer, vary) * (1.0 - w_); }
    return all / (select(1.0, w_, w_ >= 0.97) * select(1.0, 1.0 - w_, w_ <= 0.03));
}

// Rock of the colour `own`: each range has its stone, blue slate, brown and warm sandstone, and it lies in beds that show in the
// walls. Moss and dry grass hold where it is not steep, up to where nothing does.
fn stone_of(own: vec3<f32>, c: vec4<f32>, q: vec2<f32>, high: f32, n: vec3<f32>, steep: f32, wide: vec3<f32>, oct: f32) -> vec3<f32> {
    let stone = mix(vec3<f32>(0.74, 0.86, 1.10), vec3<f32>(1.42, 1.02, 0.70), smoothstep(0.38, 0.66, wide.z));
    var beds = 0.0;
    if (steep > 0.0) {
        var bend = high + grain(q * 0.016) * 5.0;
        if (oct > 0.0) { bend += grain(R2 * q * 0.06) * 1.2 * oct; }
        beds = grain(vec2<f32>(bend * 1.15, 3.0)) * 0.6;
        var beds_w = 0.6;
        if (oct > 0.0) { beds += grain(vec2<f32>(bend * 3.1, 9.0)) * 0.4 * oct; beds_w += 0.4 * oct; }
        beds = beds / beds_w - 0.5;
    }
    let grown = smoothstep(0.70, 0.86, n.z + (c.a - 0.5) * 0.25) * smoothstep(17.0, 9.0, high + wide.x * 8.0);
    return mix(own * stone * (1.0 + beds * 0.95 * steep) * mix(1.0, 0.82, steep), vec3<f32>(0.105, 0.115, 0.045) * (0.7 + c.a * 0.6), grown * 0.75);
}

// From near by the painting runs out of grain, so it is given some of its own: grit, and where it is green blades of grass,
// strokes from the root up, light at the tip. Whichever way the ground is turned they stand upright: rows across, or rows down.
fn grit_of(own: vec3<f32>, q: vec2<f32>, qx: vec2<f32>, qy: vec2<f32>) -> f32 {
    let near_by = grit(q, qx, qy);
    let earth = (near_by.r - 0.5) * 1.35;
    let green = smoothstep(1.05, 1.6, own.g / max(own.r, 0.0001)) * smoothstep(1.3, 2.6, own.g / max(own.b, 0.0001));
    let aside = smoothstep(0.62, 0.78, abs(door.orbit.z) * 2.0);
    var blade = near_by.g * (1.0 - aside);
    if (door.orbit.x < 0.0) { blade = grit(vec2<f32>(q.x, -q.y), qx, qy).g * (1.0 - aside); }
    if (aside > 0.0) { blade += grit(vec2<f32>(q.y, q.x * sign(door.orbit.z)), qx.yx, qy.yx).g * aside; }
    return mix(earth, earth * 0.5 + (blade - 0.5) * 1.05, green);
}

// The meadow: grass of the colour `own` turned toward a cool olive, in broad patches of straw and moss, mossier where a slope faces
// away from the sun and drier on hilltops; from near its blades, `h` high here, catch the sun. A colour to multiply `own` by.
fn meadow_tint(own: vec3<f32>, h: f32, hx: f32, hy: f32, n: vec3<f32>, field: f32, high: f32) -> vec3<f32> {
    let glow = dot(own, vec3<f32>(0.2126, 0.7152, 0.0722));
    var tint = mix(vec3<f32>(1.0), vec3<f32>(glow) / max(own, vec3<f32>(0.00001)), 1.0 - MEADOW_SAT) * MEADOW_DIM;
    if (door.zoom < MEADOW_ZOOM) { return tint; }
    let much = smoothstep(MEADOW_ZOOM, MEADOW_FULL, door.zoom);
    // Broad soft patches in two sizes (`field`), between dry straw, olive and dark moss.
    let moss = 1.0 - smoothstep(MOSS_TO, MOSS_FROM, field);
    let dry_ = smoothstep(STRAW_FROM, STRAW_TO, field);
    // A slope facing away from the sun is darker and mossier; a hilltop is drier.
    let away = smoothstep(SLOPE_FROM, SLOPE_TO, -dot(n.xy, normalize(to_sun().xy)));
    let hill = smoothstep(HILL_FROM, HILL_TO, high);
    let straw = clamp(dry_ + hill * HILL_DRY, 0.0, 1.0) * (1.0 - moss) * much;
    let dark_ = clamp(moss + away * SLOPE_MOSS, 0.0, 1.0) * much;
    tint *= mix(vec3<f32>(1.0), STRAW_TINT, straw);
    tint = mix(tint, tint * MOSS_TINT, dark_);
    tint *= 1.0 - SLOPE_DIM * away;
    // Blades near by: the texture's bright tips catch the sun along its direction and its dark roots fall away.
    let blade = smoothstep(BLADE_ZOOM, BLADE_FULL, door.zoom);
    if (blade > 0.0) {
        let from_ = sun_side();
        let slope = h * BLADE_LEVEL - (hx * from_.x + hy * from_.y) * door.zoom * door.scale * BLADE_GAIN;
        tint *= 1.0 + blade * clamp(slope, -BLADE_LIMIT, BLADE_LIMIT);
    }
    return tint;
}
