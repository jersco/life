// Shapes that stand on a land: what a shader of your own for them begins with. It needs the light, the lamps, the leaves, the crops and the numbers beside it, and before it `records.part.wgsl`,
// which has what is built where it stands (`Standing`).
// What is built, as shapes: houses, walls, ruins and rocks. One record is one of them where it stands; its shape is a
// file of the app's (README.md, "A shape's file"), and each corner knows how open the sky over it is and how high the sun must stand to
// reach it. It needs a depth buffer.

@group(0) @binding(3) var<uniform> numbers: LandNumbers;
@group(0) @binding(4) var stuff: texture_2d_array<f32>;  // how high it is in its alpha
struct Corner {
    @location(5) p: vec4<i32>,  // i16: in tiles over 4096, y up; and which piece of it: how high that lies over 255, 128 times, and one of 128
    @location(6) n: vec4<f32>,  // snorm8, the last how open the sky is
    @location(7) uv: vec2<i32>, // i16: over 2048
    @location(8) b: vec4<u32>,  // u8: of what it is, how high the sun must stand over 2.5, and 1 a window, 2 the town's cloth (with 8 what is sewn on it, in its own colours), 4 fire, 8 metal, 16 a leaf (with 8 a blade of grass), how bright that is, or how the sun reaches it at the other quarters (`quarter_sun`); 32, 64, 128 a crop (crops.part.wgsl)
}
struct Varying {
    @builtin(position) position: vec4<f32>,
    @location(0) uv: vec2<f32>,
    @location(1) n: vec4<f32>,
    @location(2) at: vec4<f32>,     // on the screen, how high in tiles, what is left of it
    @location(3) world: vec3<f32>,  // in tiles
    @location(4) lamp: vec3<f32>,
    @location(5) dark: vec2<f32>,   // how high the sun must stand; how bright a leaf is there
    @location(6) @interpolate(flat) tint: vec4<f32>,
    @location(7) @interpolate(flat) own: vec4<f32>,
    @location(8) @interpolate(flat) what: vec4<u32>,  // of what, what else (Corner.b), which piece; 1 when it is chosen, and how broken it is (`undone`)
    @location(9) foot: vec2<f32>,   // the place of the ground it is over
    @location(10) glow: f32,        // how much a deep liquid glows of itself: its spread, where it does not move
}

// Tints and light are given as the screen shows colours, and multiply pictures as amounts of light.
fn lit(c: vec3<f32>) -> vec3<f32> {
    return select(c / 12.92, pow((c + vec3<f32>(0.055)) / 1.055, vec3<f32>(2.4)), c > vec3<f32>(0.04045));
}

fn lamps_now() -> vec2<f32> { return numbers.sheet.zw; }
const FALLS: f32 = 0.14;    // seconds a piece takes to fall into its place
const GIVE_T: f32 = 0.52;   // seconds a shape takes to give and settle
const POP_T: f32 = 0.52;    // seconds a finished shape takes to pop up and settle
const SHAKE_T: f32 = 0.25;  // seconds a shape shakes

// Height and width of a shape giving under a touch: pressed down within three frames, then up past itself and still,
// as something sprung does. `deep` is how much of its height it gives.
fn sprung(age: f32, deep: f32) -> vec2<f32> {
    let swing = smoothstep(0.0, 0.05, age) * exp(-7.5 * age) * cos(6.2831853 * (age - 0.05) / 0.27);
    let last = 1.0 - smoothstep(0.75, 1.0, age / GIVE_T);
    return vec2<f32>(1.0 - deep * swing * last, 1.0 + 0.45 * deep * swing * last);
}

fn give_scale(age: f32) -> vec2<f32> {
    if (age < 0.0 || age >= GIVE_T) { return vec2<f32>(1.0, 1.0); }
    return sprung(age, 0.17);
}

// Scale of a finished shape popping up: from 0.82, past itself, and still.
fn pop_scale(age: f32) -> f32 {
    if (age < 0.0 || age >= POP_T) { return 1.0; }
    let last = 1.0 - smoothstep(0.75, 1.0, age / POP_T);
    return 1.0 - 0.18 * exp(-8.0 * age) * cos(6.2831853 * age / 0.30) * last;
}

// A shape that is refused: two swings of 3 degrees.
fn shake_angle(age: f32) -> f32 {
    if (age < 0.0 || age >= SHAKE_T) { return 0.0; }
    return 0.05235988 * sin(6.2831853 * age / SHAKE_T);
}

// How much of a breaking shape is gone, 0 to 1, and how much of its height still stands, 1 to 0, when it comes down.
fn undone(s: Standing) -> vec2<f32> {
    let was = s.more.z % 256.0 / 100.0;
    let is_ = floor(s.more.z / 256.0) / 100.0;
    var age = select(1000.0, max(door.time - s.when.x, 0.0), door.time > 0.0);
    if (door.time - s.when.x < -1800.0) { age += 3600.0; }
    let t = clamp(age / max(s.when.y, 0.01), 0.0, 1.0);
    if (is_ > 1.0) { return vec2<f32>(min(was, 1.0), 1.0 - t); }
    return vec2<f32>(was + (is_ - was) * t, 1.0);
}

// Turned so many quarters over the ground: what looks down the land's y looks up its x after one.
fn turned_quarters(p: vec3<f32>, quarters: u32) -> vec3<f32> {
    if (quarters == 1u) { return vec3<f32>(p.z, p.y, -p.x); }
    if (quarters == 2u) { return vec3<f32>(-p.x, p.y, -p.z); }
    if (quarters == 3u) { return vec3<f32>(-p.z, p.y, p.x); }
    return p;
}

// How high the sun must stand to reach a corner of a turned shape, over 2.5: one of six steps for each quarter, all in one byte.
fn quarter_sun(three: u32, quarters: u32) -> f32 {
    var k = three;
    if (quarters == 2u) { k = k / 6u; }
    if (quarters == 3u) { k = k / 36u; }
    k = k % 6u;
    return select(select(0.144, 0.26, k > 1u), select(select(0.44, 0.72, k > 3u), 1.0, k > 4u), k > 2u) * f32(min(k, 1u));
}

@vertex
fn vs(s_: Standing, shape: Corner) -> Varying {
    let c = shape;
    var s = s_;
    let steps = u32(s.more.x / 8.0 + 0.01);
    s.more.x -= 8.0 * f32(steps);
    let quarters = (steps / 256u) % 4u;
    let rest = steps % 256u;
    var p = turned_quarters(vec3<f32>(c.p.xyz) / 4096.0 * s.place.w, quarters);
    var n = turned_quarters(c.n.xyz, quarters);
    if (rest > 0u) {
        let a = f32(rest) * 0.00613592315;
        p = turned_so(p, vec2<f32>(cos(a), sin(a)));
        n = turned_so(n, vec2<f32>(cos(a), sin(a)));
    }
    let grows = s.more.x > 1.5;
    let leaf = (c.b.z & 240u) == 16u;
    if (grows) {
        let by = turned_by(s.place.xy);
        p = in_wind(turned_so(p, by) * grown_to(s.more.x, numbers.more.x), s.place.xy, leaf, leaf && (c.b.z & 8u) != 0u);
        n = turned_so(n, by);
    }
    let piece = u32(c.p.w);
    let high = f32(piece / 128u) / 255.0;
    let some = f32(piece % 128u) / 127.0;
    var out: Varying;
    let tile = numbers.sheet.y;
    if (beside(on_screen(s.place.xy) - vec2<f32>(0.0, s.place.z * door.zoom), select(9.0, 4.2, grows) * tile * max(s.place.w, 1.0))) { out.position = nowhere(); return out; }
    var there = 1.0;
    var give_at = -1.0;
    if (s.when.z > 0.5 && door.time > 0.0) {
        let gone = door.time - s.when.x;
        if (s.when.z < 1.5) {
            // From the ground up, quickly, each piece with a tiny squash as it lands.
            let t = (gone - s.when.y * (0.8 * high + 0.2 * some)) / FALLS;
            if (t < 0.0) { there = 0.0; }
            let fall = clamp(t, 0.0, 1.0);
            let from_ = 1.4 + 1.2 * some;
            var over = 0.0;
            if (t < 1.0) { over = (1.0 - fall * fall) * from_; }
            else {
                let u = min(t - 1.0, 1.0);
                over = -0.045 * sin(u * 19.0) * exp(-u * 10.0);
            }
            p.y += over;
            // At the last piece the whole shape gives once.
            give_at = gone - (s.when.y + FALLS);
        } else if (s.when.z < 2.5) {
            // Apart: pieces fly out and fall away in a breath.
            let span = max(s.when.y, 0.01);
            let late = span * 0.22 * (0.75 * (1.0 - high) + 0.25 * some);
            let t = clamp((gone - late) / (span * 0.78), 0.0, 1.0);
            let dir = normalize(vec2<f32>(p.x, p.z) + vec2<f32>(sin(some * 21.0 + high * 9.0), cos(some * 13.0 + high * 7.0)) * 0.5 + vec2<f32>(0.001, 0.0));
            let out = (0.9 + 0.7 * some) * t * t;
            p.x += dir.x * out;
            p.z += dir.y * out;
            p.y += (0.8 * t - 1.3 * t * t) * (0.35 + 0.65 * high);
            there = 1.0 - smoothstep(0.55, 1.0, t);
            if (gone >= span) { there = 0.0; }
        } else {
            // Down: it drops away quickly.
            let t = clamp(gone / max(s.when.y, 0.01), 0.0, 1.0);
            p.y -= t * t * 1.4;
            there = 1.0 - smoothstep(0.70, 1.0, t);
            if (gone >= s.when.y) { there = 0.0; }
        }
    }
    // Cloth waves in the one wind that goes over the land, in gusts. All of a cloth goes one way, edges and back too, so
    // that it stays whole, and more to the eye than into the wall behind it.
    if ((c.b.z & 2u) != 0u) {
        let gust = 0.65 + 0.35 * sin(door.time * 0.7 - s.place.x * 0.011 - s.place.y * 0.007);
        let w = sin(door.time * 3.4 - (p.x - p.z) * 9.0 + p.y * 6.0 - s.place.x * 0.021) * 0.65 + sin(door.time * 5.9 - (p.x - p.z) * 15.0 + p.y * 9.0) * 0.25;
        let blown = (w + 0.25) * gust * 0.024;
        p += vec3<f32>(blown, 0.0, blown);
    }
    let crop = is_crop(c.b.z);
    if (crop) { p.x += crop_sways(p.y, s.place.xy); }
    var trail = vec2<f32>(0.0);
    // The whole shape gives once the last piece is down, or answers the hand by its own record.
    if (give_at >= 0.0) {
        let gv = give_scale(give_at);
        p = vec3<f32>(p.x * gv.y, p.y * gv.x, p.z * gv.y);
    }
    if (door.time > 0.0) {
        let age = door.time - s.when.x;
        if (s.more.y > 0.5 && s.more.y < 1.5) {
            let gv = give_scale(age);
            p = vec3<f32>(p.x * gv.y, p.y * gv.x, p.z * gv.y);
        } else if (s.more.y > 1.5 && s.more.y < 2.5) {
            p *= pop_scale(age);
        } else if (s.more.y > 2.5 && s.more.y < 3.5) {
            let lean = 0.6124 * sin(shake_angle(age)) * p.y;
            p.x += lean;
            p.z -= lean;
        } else if (s.more.y > 3.5 && s.more.y < 4.5) {
            // Held: on its way to where it stands from as far off as its last two numbers say, quickly, its top a
            // little behind its foot.
            let rest = pow(1.0 - clamp(age / 0.085, 0.0, 1.0), 3.0);
            trail = s.more.zw * rest;
            let way = vec2<f32>(trail.x + 2.0 * trail.y, 2.0 * trail.y - trail.x) / tile;
            let far = way * (min(length(way), 1.2) / max(length(way), 0.001)) * 0.16 * p.y;
            p.x += far.x;
            p.z += far.y;
        } else if (s.more.y > 4.5 && s.more.y < 5.5 && age > 0.0) {
            let way = normalize(vec2<f32>(s.more.z + 2.0 * s.more.w, 2.0 * s.more.w - s.more.z) + vec2<f32>(0.0001, 0.0));
            p = toppled(p, way, felled_by(age)) - vec3<f32>(0.0, sunk_by(age), 0.0);
            n = toppled(n, way, felled_by(age));
            if (age > SUNK) { there = 0.0; }
        }
    }
    // Broken: what is gone of it no pixel shows (shapes_cut.wgsl).
    var marks = 0u;
    if (s.more.y > 5.5) {
        let left = undone(s);
        let some_ = fract(s.place.x * 0.137 + s.place.y * 0.311);
        if (left.y <= 0.0) { there = 0.0; }
        marks = 2u | (u32(clamp(left.x, 0.0, 1.0) * 100.0) << 2u) | (u32(some_ * 255.0) << 10u) | (select(0u, 1u, s.more.w < 0.0) << 9u) | (u32(clamp(abs(s.more.w) * 8.0, 1.0, 63.0)) << 18u) | (select(0u, 1u, s.more.y > 6.5) << 25u) | (u32(ceil(left.y * 63.0)) << 26u);
    }
    let flat_ = s.place.xy + trail + vec2<f32>((p.x - p.z) * 0.5, (p.x + p.z) * 0.25) * tile;
    let lift = s.place.z + p.y * 0.612375 * tile;
    let at = on_screen(flat_) - vec2<f32>(0.0, lift * door.zoom);
    out.position = door_place(at);
    out.position.z = how_deep(flat_, lift + 3.0 * s.when.w);
    // What is not there yet is no triangle.
    if (there <= 0.0) { out.position = vec4<f32>(2.0, 2.0, 2.0, 1.0); }
    out.at = vec4<f32>(at, p.y, there);
    var uv_ = vec2<f32>(c.uv) / 2048.0;
    if (crop) { uv_.x = along_wind(flat_ / tile); }
    out.uv = uv_;
    out.n = vec4<f32>(n.x, n.z, n.y, c.n.w);
    out.world = vec3<f32>(p.x, p.z, p.y);
    out.dark = vec2<f32>(f32(c.b.y), f32(c.b.w)) / 255.0;
    // A crop has no room for them: it stands in the open.
    if (quarters > 0u) { out.dark.x = select(quarter_sun(c.b.w, quarters), 0.0, (c.b.z & 240u) != 0u); }
    out.lamp = vec3<f32>(0.0);
    out.foot = flat_;
    if (numbers.sheet.w > 0.5) {
        // Where pixels do not ask the lamps, corners do.
        if (numbers.hour.mood.x > 0.0 && numbers.hour.mood.w <= 0.5) { out.lamp = lamps_at_corner(flat_, p.y * 0.612375 * tile, normalize(vec3<f32>(n.x, n.z, n.y))); }
        else { out.lamp = lamplight(flat_ + vec2<f32>((n.x - n.z) * 10.0, (n.x + n.z) * 5.0)); }
    }
    // The colour of what grows is that of its leaves.
    out.tint = vec4<f32>(select(lit(s.tint.rgb) * 4.0, vec3<f32>(1.0), grows && !leaf), s.tint.a);
    out.own = vec4<f32>(lit(s.own.rgb), over_ridge(s.own.a));
    out.glow = clamp(s.when.y, 0.0, 1.0);
    var of_ = c.b.x;
    // Its pale stone stands first among the stuffs, and the same in red last.
    if (s.more.x > 0.5 && s.more.x < 1.5 && of_ < 3u) { of_ += u32(numbers.sheet.x + 0.5); }
    let chosen = numbers.more.z > 0.0 && abs(s.place.x - numbers.more.z) < 0.6 && abs(s.place.y - numbers.more.w) < 0.6;
    out.what = vec4<u32>(of_, c.b.z | (c.b.w << 8u), piece, select(0u, 1u, chosen) | marks);
    return out;
}

// The leads of a window in a mood, 0 where one runs: small panes, set on their points.
fn leaded(at: vec3<f32>, px: f32) -> f32 {
    let q = vec2<f32>(at.x + at.y + at.z, at.x + at.y - at.z) / 0.052;
    let d = abs(fract(q) - 0.5);
    let bar = smoothstep(0.30, 0.42, max(d.x, d.y));
    // Each pane is of another glass; from afar they run together.
    let pane = floor(q);
    let glass = 0.55 + 0.75 * fract(sin(pane.x * 12.9 + pane.y * 78.2) * 437.5);
    return mix(0.62, glass * (1.0 - 0.92 * bar), smoothstep(1.4, 3.2, px));
}

// The colour `own` of what has stood in the weather. The stuff's own heights, seen many times as large, say where it is
// lighter and where darker, so that no square of it looks like the next; damp climbs from the ground.
fn weathered(own: vec3<f32>, v: Varying, up: f32, small: f32) -> vec3<f32> {
    let patch_ = clamp((textureSampleLevel(stuff, door_round, v.uv * 0.19 + v.own.xy, v.what.x, max(small - 2.4, 2.6)).a - 0.5) * 2.6, -0.5, 0.5);
    let damp = (1.0 - smoothstep(0.0, 0.42 + 0.5 * patch_, v.at.z)) * (1.0 - smoothstep(0.5, 0.8, up));
    return own * (1.0 + numbers.worn.x * 0.85 * patch_) * mix(vec3<f32>(1.0), vec3<f32>(0.46, 0.50, 0.38), damp * 0.8 * numbers.worn.x);
}

// The colour of a place on it, without what cuts it. `dx` and `dy` are how its place in its stuff changes over a pixel, `wx` and `wy` how that in the world does.
fn painted(v: Varying, dx: vec2<f32>, dy: vec2<f32>, wx: vec3<f32>, wy: vec3<f32>) -> vec4<f32> {
    let px = door.zoom * door.scale;
    let a = min(v.tint.a, 1.0) * door_cover(v.at.xy);
    if (a <= 0.0) { return vec4<f32>(0.0); }

    let small = level_of(textureDimensions(stuff), dx, dy);
    let c = textureSampleLevel(stuff, door_round, v.uv, v.what.x, small);
    if (numbers.hour.how.w < 0.5) { return vec4<f32>(c.rgb, 1.0) * a; }
    let raw = as_light(c.rgb);
    var own = raw;
    var n = normalize(v.n.xyz);
    let leaf = (v.what.y & 240u) == 16u;
    if (is_crop(v.what.y)) {
        own = crop_tone(v.what.y, v.uv, v.world, f32(v.what.z), n);
    } else {
        if ((v.what.y & 10u) == 2u) { own = v.own.rgb * (0.35 + 0.65 * clamp(own.g * 1.5, 0.0, 1.0)); }
        if (leaf) { own = leaf_tone(v.tint.rgb, v.dark.y, raw.g * 18.0) * (0.42 + 0.66 * clamp(v.n.w, 0.0, 1.0)); }
        else { own *= v.tint.rgb; }
        if (numbers.worn.x > 0.0 && (v.what.y & 255u) == 0u) { own = weathered(own, v, n.z, small); }
    }
    // Its hollows and edges, from how high its picture says it is.
    let near_ = smoothstep(0.5, 1.6, px);
    if (near_ > 0.0 && !is_crop(v.what.y)) {
        let hx = textureSampleLevel(stuff, door_round, v.uv + dx, v.what.x, small).a - c.a;
        let hy = textureSampleLevel(stuff, door_round, v.uv + dy, v.what.x, small).a - c.a;
        let r1 = cross(wy, n);
        let r2 = cross(n, wx);
        let det = dot(wx, r1);
        let lean = (hx * r1 + hy * r2) * sign(det) * 0.045;
        let m = abs(det) * n - clamp(lean, vec3<f32>(-abs(det)), vec3<f32>(abs(det))) * near_;
        n = normalize(m + n * 1e-9);
    }
    let open = clamp(v.n.w, 0.0, 1.0);
    // Snow bridges the joints of what is laid: only their shade is left in it.
    if ((v.what.y & 5u) == 0u) { own = snowed(own, n.z, open, select(0.42 + 0.24 * c.a, min(raw.g * 9.0, 1.0), leaf)); }
    return shone(v, own, raw, n, open, over_ridge(v.dark.x) * v.own.a, a);
}

// Whether a stuff is a deep liquid, by the bits `Shapes.liquids` gives.
fn is_liquid(stuff: u32) -> bool {
    if (stuff >= 96u) { return false; }
    return ((u32(numbers.liquid.bits[stuff / 24u] + 0.5) >> (stuff % 24u)) & 1u) != 0u;
}

// A deep liquid in the light of the hour: colour by how much liquid the eye looks through, from `deep` where it
// is thick to `edge` where it thins against what holds it, a sky reflected by fresnel with one sharp highlight
// from sun or moon and a warm one from the nearest fire, rings running out from where streams meet it, and its
// own light by how much its sprite's dark says (`glow`).
fn liquid_light(v: Varying, n_in: vec3<f32>, open: f32, sun_: f32) -> vec3<f32> {
    let t = door.time;
    let wide = max(numbers.liquid.misc.x, 0.001);
    let r = length(v.world.xy) / wide;
    let edge = max(smoothstep(0.80, 0.97, r), smoothstep(0.20, 0.05, r));
    // Two slow waves bend the normal, so the highlights slide and break up gently even at rest.
    let w1 = sin(v.world.x * 23.0 + t * 1.3) + sin(v.world.y * 17.0 - t * 1.1);
    let w2 = cos(v.world.x * 13.0 - t * 0.9) + cos(v.world.y * 27.0 + t * 1.6);
    // Rings running outward from where streams meet it, and dying.
    let rd = v.world.xy - numbers.liquid.misc.yz;
    let rl = length(rd);
    let rdir = rd / max(rl, 0.001);
    let ring = sin(rl * 34.0 - t * 2.8) * exp(-rl * 4.5) * smoothstep(0.5, 0.05, rl);
    var n = normalize(vec3<f32>(n_in.x + w1 * 0.055 + rdir.x * ring * 0.35, n_in.y, n_in.z + w2 * 0.055 + rdir.y * ring * 0.35));
    let view = to_eye();
    let ndv = clamp(dot(n, view), 0.0, 1.0);
    let fres = 0.04 + 0.96 * pow(1.0 - ndv, 5.0);
    let refl = reflect(-view, n);
    let sky_col = mix(numbers.hour.ground.rgb * 0.30, numbers.hour.sky.rgb, smoothstep(-0.05, 0.45, refl.y));
    let body = mix(numbers.liquid.deep.rgb, numbers.liquid.edge.rgb, edge);
    var col = body * (v.tint.rgb * 0.25) * (0.55 + numbers.hour.sky.rgb * open * 0.9);
    col = mix(col, sky_col * 1.7 * (0.35 + 0.65 * open), clamp(fres, 0.0, 1.0) * 0.9);
    let half_ = normalize(view + to_sun());
    col += numbers.hour.sun.rgb * sun_ * pow(max(dot(n, half_), 0.0), 240.0) * 2.6 * (0.35 + 0.65 * open);
    if (numbers.sheet.w > 0.5) {
        let g = lamps_on(v.foot, max(v.at.z, 0.0) * 0.612375 * numbers.sheet.y, n, n, 90.0);
        col += g.glint * vec3<f32>(1.0, 0.55, 0.28) * 1.1 + g.on * vec3<f32>(0.5, 0.07, 0.04) * 0.5;
    }
    col += vec3<f32>(0.12, 0.02, 0.012) * max(ring, 0.0) * (v.tint.rgb * 0.25 + vec3<f32>(0.4));
    let glow_amt = clamp(v.glow, 0.0, 1.0);
    if (glow_amt > 0.0) {
        let pulse = 0.62 + 0.38 * sin(t * 2.5133 + length(v.world.xy) * 9.0);
        col += numbers.liquid.glow.rgb * glow_amt * pulse * (1.15 - 0.55 * edge) * 0.55 * (1.0 + 0.9 * numbers.hour.sky.w);
    }
    return col;
}

// Stuff of the colour `own` in the light of the hour: `n` is the way it looks, `open` how much sky it has, `sun_` how much of the sun.
fn shone(v: Varying, own: vec3<f32>, raw: vec3<f32>, n: vec3<f32>, open: f32, sun_: f32, a: f32) -> vec4<f32> {
    let px = door.zoom * door.scale;
    let leaf = (v.what.y & 240u) == 16u;
    if (is_liquid(v.what.x)) {
        var liquid = liquid_light(v, n, open, sun_);
        if ((v.what.w & 1u) != 0u) {
            liquid += vec3<f32>(1.0, 0.74, 0.34) * 0.45 * smoothstep(0.62, 0.95, 1.0 - max(dot(normalize(v.n.xyz), to_eye()), 0.0));
        }
        return vec4<f32>(as_seen(liquid), 1.0) * a;
    }
    let sun_dir = to_sun();
    // The sun shines through leaves, so they turn dark slowly.
    let square = dot(n, sun_dir);
    let face = select(max(square, 0.0), max(square * 0.72 + 0.28, 0.0), leaf);
    let bright = numbers.hour.sun.rgb * sun_ * (face * 0.97 + 0.03);
    let ambient = open * open * 0.35 + open * 0.65;
    let around = numbers.hour.sky.rgb * (0.50 + 0.50 * n.z) * ambient * 1.15 + numbers.hour.ground.rgb * (0.35 + 0.65 * (1.0 - n.z)) * (0.25 + 0.75 * open);
    // In a mood little of the sky is left for roofs, which are seen the most.
    var light = own * (bright + around * mix(1.0, mix(0.90, 0.42, clamp(n.z, 0.0, 1.0)), numbers.hour.mood.x));
    if (max(v.lamp.r, max(v.lamp.g, v.lamp.b)) > 0.0) {
        let from_corners = own * v.lamp * (0.40 + 0.60 * open) * exp(-max(v.at.z, 0.0) * 0.55);
        if (numbers.hour.mood.x > 0.0 && numbers.hour.mood.w > 0.5) {
            let shiny = (v.what.y & 9u) != 0u;
            let g = lamps_on(v.foot, max(v.at.z, 0.0) * 0.612375 * numbers.sheet.y, n, n, select(16.0, 60.0, shiny));
            light += mix(from_corners, own * g.on * (0.35 + 0.65 * open) + g.glint * select(0.07, 0.6, shiny) * open, numbers.hour.mood.x);
        } else { light += from_corners; }
    }
    // The sky on whatever is turned away from the eye, more of it on metal and glass.
    let eye = to_eye();
    let away = 1.0 - max(dot(n, eye), 0.0);
    let away2 = away * away;
    let turned = away2 * away2;
    let metal = select(0.0, 1.0, (v.what.y & 9u) != 0u && (v.what.y & 2u) == 0u && !leaf);
    light += numbers.hour.sky.rgb * turned * (0.10 + 0.5 * metal) * open;
    if (sun_ > 0.0 && face >= 0.001) {
        let half_ = normalize(eye + sun_dir);
        light += numbers.hour.sun.rgb * sun_ * pow(max(dot(n, half_), 0.0), mix(24.0, 60.0, metal)) * mix(0.035, 0.7, metal);
    }
    // Lamps are lit behind most windows when it gets dark.
    if ((v.what.y & 1u) != 0u) {
        let some = fract(f32(v.what.z) * 0.6180339 + v.own.r * 7.0);
        let burns = smoothstep(0.42, 0.95, numbers.hour.ground.w) * step(0.22, some);
        let through = mix(vec3<f32>(1.0, 0.50, 0.15) * (1.5 + 0.8 * some), vec3<f32>(1.0, 0.43, 0.12) * (0.35 + 0.75 * some * some) * leaded(v.world, px), numbers.hour.mood.x);
        light = mix(light, light * 0.4, burns * numbers.hour.mood.x) + through * burns * (0.93 + 0.07 * sin(door.time * (3.0 + some * 4.0) + some * 40.0));
    }
    if ((v.what.y & 4u) != 0u) {
        light = raw * (2.2 + 0.5 * sin(door.time * 9.0 + v.world.z * 30.0));
        // Pale and violet fire stays behind its panes; what is warm burns on.
        if (numbers.hour.mood.x > 0.0) { light = mix(light, light * vec3<f32>(0.80, 0.50, 0.26) * mix(0.42, 1.0, smoothstep(0.9, 1.6, raw.r / max(raw.b, 0.001))) * leaded(v.world, px) * 1.3, numbers.hour.mood.x); }
    }
    if ((v.what.w & 1u) != 0u) {
        // Chosen: a thin warm rim where it turns away, that does not stir. Its stone keeps its colour. It asks the wall,
        // not the relief of its stones, or each joint would have a rim.
        light += vec3<f32>(1.0, 0.74, 0.34) * 0.45 * smoothstep(0.62, 0.95, 1.0 - max(dot(normalize(v.n.xyz), eye), 0.0));
    }
    return vec4<f32>(as_seen(light), 1.0) * a;
}
