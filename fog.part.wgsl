// The fog of `Sky.mood`, that lies over the ground at one height. `air.wgsl` lays it as a sheet over all that stands in it. A
// sheet ends sharply where a hill comes through it, so the ground itself goes on with the same fog from there, thinner and
// thinner up the slope (`up_the_slope`). It needs `numbers.hour`, the lamps, and `chance`, which is `life.soil`.
const FOG_LIES: f32 = 6.0; // points over the ground: to the knee of who walks in it (`FOG_LIES` in air.blood)
const FOG_CLIMBS: f32 = 44.0; // points higher up nothing is left of it
const FOG_COLD: vec3<f32> = vec3<f32>(0.026, 0.054, 0.058); // what the night gives it
const FOG_LAMP: f32 = 0.10; // how much of the lamps' light it holds
const FOG_MOST: f32 = 0.70; // how much it hides where it is thickest

// Its colour as it is seen and how much it hides at a place of the ground, in the lamps' `light` there. Broad banks drift one
// way and bend the smaller ones that drift through them.
fn fog_at(place: vec2<f32>, light: vec3<f32>) -> vec4<f32> {
    let q = place * vec2<f32>(1.0, 2.0);
    let t = door.time;
    let broad = textureSampleLevel(chance, door_round, q / 3100.0 + t * vec2<f32>(0.0011, -0.0005), 0, 2.0);
    let small = textureSampleLevel(chance, door_round, (vec2<f32>(q.x * 0.8 + q.y * 0.6, q.y * 0.8 - q.x * 0.6) + (broad.gr - 0.5) * 260.0) / 1300.0 - t * vec2<f32>(0.0016, 0.0009), 0, 1.6);
    let thick = broad.b * 0.55 + small.b * 0.45;
    // A lamp eats it about itself, and lights what is left.
    let a = smoothstep(0.38, 0.70, thick) / (1.0 + 1.6 * dot(light, vec3<f32>(0.4, 0.5, 0.1))) * numbers.hour.mood.z * numbers.hour.mood.x * FOG_MOST;
    let seen_ = FOG_COLD * mix(1.0, 0.75, lamps_lit()) + numbers.hour.sky.rgb * 0.45 + numbers.hour.sun.rgb * 0.06 + light * vec3<f32>(1.0, 1.35, 2.2) * FOG_LAMP;
    return vec4<f32>(as_seen(seen_), a);
}

// The ground's colour, as it is seen, where it rises out of the sheet at `high` points: right at the sheet it is as thick as that.
fn up_the_slope(c: vec3<f32>, place: vec2<f32>, high: f32, light: vec3<f32>) -> vec3<f32> {
    if (high <= FOG_LIES || high >= FOG_CLIMBS || numbers.hour.mood.x * numbers.hour.mood.z <= 0.0) { return c; }
    let fog = fog_at(place, light);
    return mix(c, fog.rgb, fog.a * (1.0 - smoothstep(FOG_LIES, FOG_CLIMBS, high)));
}
// What the lamps give it at a corner of the ground.
fn slope_light(place: vec2<f32>, high: f32) -> vec3<f32> {
    if (high <= FOG_LIES - 30.0 || high >= FOG_CLIMBS + 30.0 || numbers.hour.mood.x * numbers.hour.mood.z <= 0.0) { return vec3<f32>(0.0); }
    return lamplight(place);
}
