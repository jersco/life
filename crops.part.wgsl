// Crops: rows of stalks that sway and have colours of their own. Which corners are of a crop, and what of it, is in the third
// of a corner's own four numbers: 32 ripe, 64 or 128 green, and with 16 a stalk of its own, else the dark inside of a row. A corner's
// place in its stuff is then how high up the stalk it is. It needs `door` and `as_light`.

const WIND: vec2<f32> = vec2<f32>(0.9284767, 0.3713907);

fn is_crop(bits: u32) -> bool { return (bits & 224u) != 0u; }

// The tops take the wind as the leaves do, the more the higher the corner.
fn crop_sways(height: f32, foot: vec2<f32>) -> f32 {
    if (door.time <= 0.0) { return 0.0; }
    let high = clamp((height - 0.07) / 0.18, 0.0, 1.0);
    let sway = sin(door.time * 1.3 + foot.x * 0.021 + foot.y * 0.013) * 0.012 + sin(door.time * 3.1 + foot.x * 0.11) * 0.006;
    return high * high * sway * 1.5;
}

// How far along the wind a place of the land is, in half tiles: brightness runs over a field in waves.
fn along_wind(tiles: vec2<f32>) -> f32 { return dot(tiles, WIND) * 2.0; }

// A crop's colour: ripe and green stalks each take their own random ear colour, lighter toward the ear and 45% as
// light at the foot, with a slow wave of brightness over the upper third. The row's inside is a flat dark colour. Only
// the far row keeps the old sine-made streaks and ears, faded with distance, coloured as the average of ears and shade.
fn crop_tone(bits: u32, at: vec2<f32>, world: vec3<f32>, piece: f32, n: vec3<f32>) -> vec3<f32> {
    let ripe = (bits & 32u) != 0u;
    let grain = (bits & 16u) != 0u;
    let rnd = f32((bits >> 8u) & 255u) / 255.0;
    let far_shape = select(0.0, 1.0, door.zoom < 0.8);
    let wave = sin(at.x * 0.9 - door.time * 1.4);
    let lo_ear = select(vec3<f32>(84.0, 112.0, 48.0) / 255.0, vec3<f32>(120.0, 98.0, 68.0) / 255.0, ripe);
    let hi_ear = select(vec3<f32>(124.0, 150.0, 72.0) / 255.0, vec3<f32>(170.0, 144.0, 100.0) / 255.0, ripe);
    if (far_shape > 0.5) {
        let far_c = select(select(vec3<f32>(80.0, 104.0, 46.0), vec3<f32>(78.0, 99.0, 45.0), (bits & 64u) != 0u) / 255.0,
                           vec3<f32>(104.0, 87.0, 60.0) / 255.0, ripe);
        var own = as_light(far_c);
        let detail = smoothstep(0.32, 0.55, door.zoom);
        if (detail > 0.0) {
            let row = fract(piece * 0.6180339 + 0.37);
            let seed = row * 13.0;
            let top = smoothstep(0.42, 0.82, n.z);
            let side = 1.0 - top;
            let hdir = vec2<f32>(n.x, n.y);
            let hl = length(hdir);
            let dir = select(vec2<f32>(0.0, 1.0), hdir / max(hl, 0.001), hl > 0.001);
            let along = dot(world.xy, vec2<f32>(-dir.y, dir.x));
            let stalks = 0.5 + 0.5 * sin(along * 7.0 + 0.9 * sin(world.z * 17.0 + seed) + seed * 2.7);
            let fine = 0.5 + 0.5 * sin(along * 12.0 + seed * 5.1);
            let streak = mix(stalks, fine, 0.32);
            let cell = vec2<f32>(world.x * 8.0 + seed * 3.1, world.y * 8.0 + seed * 1.7);
            let id = floor(cell);
            let f = fract(cell) - vec2<f32>(0.5);
            let hsh = fract(sin(dot(id, vec2<f32>(127.1, 311.7)) + seed) * 43758.5453);
            let ear = (0.80 + 0.30 * hsh) * (0.86 + 0.14 * smoothstep(0.48, 0.12, length(f)));
            own *= mix(1.0, 0.78 + 0.38 * streak, side * detail);
            own *= mix(1.0, ear, top * detail);
        }
        own *= 1.0 + 0.10 * wave;
        return own;
    }
    if (!grain) {
        let dark = select(select(vec3<f32>(48.0, 62.0, 28.0) / 255.0, vec3<f32>(48.0, 60.0, 28.0) / 255.0, (bits & 64u) != 0u),
                          vec3<f32>(80.0, 62.0, 40.0) / 255.0, ripe);
        return as_light(dark);
    }
    var ear = mix(lo_ear, hi_ear, rnd);
    if (ripe) {
        if (rnd < 0.11111112) { ear = vec3<f32>(124.0, 88.0, 56.0) / 255.0; }
        else if (rnd < 0.18253968) { ear = vec3<f32>(128.0, 132.0, 64.0) / 255.0; }
        else { ear = mix(lo_ear, hi_ear, (rnd - 0.18253968) / 0.81746032); }
    }
    let hfrac = clamp(at.y, 0.0, 1.0);
    let rise = smoothstep(0.25, 0.65, hfrac);
    var own = as_light(ear) * mix(0.45, 1.0, rise);
    let upper = smoothstep(0.64, 0.70, hfrac);
    own *= 1.0 + 0.10 * wave * upper;
    return own;
}
