// The light of a land, as every shader of Life has it: `#include "life/light.part.wgsl"`.
const EYE_OPEN: f32 = 1.0; // 0.4..2 how wide the eye is open
const NIGHT_BLUE: f32 = 0.62; // 0..1 how far colour is lost in the dark
const CONTRAST: f32 = 0.14; // 0.02..0.4 how much light white takes
const BLEAK_ASH: f32 = 0.62; // 0..1 how much of its colour a bleak land loses
const BLEAK_DEPTH: f32 = 0.030; // 0..0.1 how black its shadows are
// What a mood (`Sky.mood`) does to a picture: its darks go to teal and its lights to orange, along a steeper curve.
const MOOD_DARKS: vec3<f32> = vec3<f32>(0.72, 1.03, 1.08);
const MOOD_LIGHTS: vec3<f32> = vec3<f32>(1.05, 1.00, 0.90);
const MOOD_BLUE: vec3<f32> = vec3<f32>(0.66, 1.02, 1.12); // how the dark is seen in it
const MOOD_CURVE: f32 = 0.42; // 0..1
const MOOD_LIFT: f32 = 0.9; // 0..3 how much more is seen of what no lamp reaches, so that it can be read on a small screen
// Toward the sun. x and y run along the tiles, both toward whoever looks; z is up. It comes from the left and from this side.
fn to_sun() -> vec3<f32> { return normalize(vec3<f32>(-0.28, 0.96, max(numbers.hour.sun.w, 0.02))); }

// How much of the sun is over the horizon that a place has: `dark` is how high it must stand, over 2.5.
fn over_ridge(dark: f32) -> f32 {
    let soft = 0.05 + 0.10 * min(numbers.hour.sun.w, 1.0);
    return smoothstep(-soft, soft * 0.6, numbers.hour.sun.w - dark * 2.5);
}

// A bleak land (`life.Sky.bleak`): moss and sea turn to ash and lead and shadows sink, while blood, fire and candlelight keep
// all of their red, and dyed cloth its blue.
fn bleak(c: vec3<f32>, much: f32) -> vec3<f32> {
    let b = numbers.hour.how.w - 1.0;
    let red = smoothstep(0.16, 0.62, (c.r - max(c.g * 0.92, c.b)) / (c.r + 0.02));
    let blue = smoothstep(0.32, 0.55, (c.b - max(c.r, c.g)) / (c.b + 0.02));
    let ash = much * vec3<f32>(1.00, 0.97, 1.07);
    return mix(c, ash, b * BLEAK_ASH * (1.0 - max(red, blue))) * (much / (much + BLEAK_DEPTH * b + 0.00001));
}

// Amounts of light as a screen shows them: bright things run softly into white, and in the dark the eye loses hue and sees blue.
fn as_seen(light_: vec3<f32>) -> vec3<f32> {
    let least = 1.0 - smoothstep(0.0, 0.14, dot(light_, vec3<f32>(0.25, 0.60, 0.15)));
    let open = light_ * (EYE_OPEN + numbers.hour.mood.x * MOOD_LIFT * least);
    let much = dot(open, vec3<f32>(0.25, 0.60, 0.15));
    let light = bleak(open, much);
    let blind = NIGHT_BLUE * numbers.hour.sky.w * (1.0 - smoothstep(0.03, 0.30, much));
    let mood = numbers.hour.mood.x;
    let x = mix(light, much * mix(vec3<f32>(0.66, 0.96, 1.42), MOOD_BLUE, mood), blind);
    let y = clamp((x * (2.51 * x + 0.03)) / (x * (2.43 * x + 0.59) + CONTRAST), vec3<f32>(0.0), vec3<f32>(1.0));
    // y to the power of 1/2.2, to half a step of a screen's 255, with two roots in place of a logarithm.
    let r = sqrt(y);
    let seen = r * 1.00482314 + sqrt(r) * 0.0712908 - y * 0.07790138;
    if (mood <= 0.0) { return seen; }
    let glow = dot(seen, vec3<f32>(0.25, 0.60, 0.15));
    let toned = clamp(seen * mix(MOOD_DARKS, MOOD_LIGHTS, smoothstep(0.12, 0.62, glow)), vec3<f32>(0.0), vec3<f32>(1.0));
    return mix(seen, mix(toned, toned * toned * (3.0 - 2.0 * toned), MOOD_CURVE), mood);
}

// What was painted, as amounts of light: to the power of 2.2, to a fifth of a step of a screen's 255.
fn as_light(c_: vec3<f32>) -> vec3<f32> {
    let c = max(c_, vec3<f32>(0.0));
    return c * c * (0.37184853 + 0.89850606 * sqrt(c) - 0.27193515 * c);
}

// Ground that fingers turn (`door.orbit`) keeps its places; the eye goes round it. Toward the eye, as `to_sun` has it.
fn to_eye() -> vec3<f32> {
    let c = door.orbit.x;
    let s = door.orbit.z * 2.0;
    return vec3<f32>((s + c) * 0.6123724, (c - s) * 0.6123724, 0.5);
}

// A way over the ground as it is before the eye: x to the right, y toward it, and no shorter for that.
fn seen_way(v: vec2<f32>) -> vec2<f32> {
    let s = door.orbit.z * 2.0;
    return vec2<f32>(door.orbit.x * v.x - s * v.y, s * v.x + door.orbit.x * v.y);
}

// The land's numbers are of a picture, whose points down are half as far as those across; the door's ground is flat and
// tilts by itself. A floor that is not tilted is as it is painted.
fn laid(p: vec2<f32>) -> vec2<f32> { return vec2<f32>(p.x, p.y / max(length(door.orbit.zw), 0.01)); }

// The place on the screen of a place of the land.
fn on_screen(p: vec2<f32>) -> vec2<f32> { return door_on_screen(vec3<f32>(laid(p), 0.0)); }

// Whether something at `at` on the screen that reaches `far` points of the land about it is nowhere to be seen. A shader
// asks it of a whole record first and leaves the rest of its work (`nowhere`).
fn beside(at: vec2<f32>, far: f32) -> bool {
    let d = abs(at - door.box_rect.xy - door.box_rect.zw * 0.5) - door.box_rect.zw * 0.5;
    return max(d.x, d.y) > far * door.zoom;
}
fn nowhere() -> vec4<f32> { return vec4<f32>(2.0, 2.0, 2.0, 1.0); }

// From where on the screen the sun comes: x to the right, y toward the eye.
fn sun_side() -> vec2<f32> { return seen_way(vec2<f32>(-0.877, 0.481)); }

// How many points of ground, away from the eye, a door with `depth` tells apart: all that shows, and what is hidden by it.
fn how_far() -> f32 { return door.box_rect.w / max(door.zoom, 0.0001) * 1.3 + 1800.0; }

// How deep in it a place of the ground is, `lift` points over it.
fn how_deep(p: vec2<f32>, lift: f32) -> f32 {
    let y = dot(door.orbit.zw, laid(p)) + (door.origin.y - door.box_rect.y - door.box_rect.w * 0.5) / max(door.zoom, 0.0001);
    return clamp(0.5 - (y + lift / 3.0) / how_far(), 0.001, 0.999);
}

// Which of the ever smaller copies of a picture of `size` pixels a place is read from, when it goes on by `dx` and `dy` to the
// next pixels: what a chip finds itself when it is given both, but a chip takes far longer for a read that is.
fn level_of(size: vec2<u32>, dx: vec2<f32>, dy: vec2<f32>) -> f32 {
    let x = dx * vec2<f32>(size);
    let y = dy * vec2<f32>(size);
    return 0.5 * log2(max(max(dot(x, x), dot(y, y)), 1e-8));
}

// How bright a fire at a place of the land burns just now, 0 to 1: the fire and the light that it throws ask the same, and go
// up and down together. It hardly changes with the depth of the place, as a lamp stands a little before its fire.
fn flicker(p: vec2<f32>) -> f32 {
    let own = p.x * 0.37 + p.y * 0.013;
    return 0.5 + 0.5 * sin(door.time * 8.7 + own) * sin(door.time * 3.1 + own * 0.7);
}
