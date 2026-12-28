// Light that is thrown, laid and raised: each is a plate before the eye on which it is worked out. One record goes through
// its whole life by the clock, and begins again if it is to.
struct Flare {
    @location(0) at: vec4<f32>,   // where in the world, how far lifted; what it is: 0 a bolt, 1 a dome, 2 a circle, 3 wisps, 5 a sweep, 6 a shock, 7 a spray, 8 fury, 9 embers, 10 an arrow
    @location(1) to: vec4<f32>,   // where a bolt strikes or a spray goes, how far lifted (a sweep: the angle it begins at, how far round it goes, how
                                  // much of the depth of its plane is seen); how large it is in points
    @location(2) when: vec4<f32>, // from when on, after how long again (0: never), how long it lasts, which it is
    @location(3) tint: vec4<f32>, // its colour; how far off a bolt may strike (a sweep: how its plane is rolled)
}

struct Numbers {
    sun: vec4<f32>,
    sky: vec4<f32>,
    ground: vec4<f32>,
    haze: vec4<f32>,
    how: vec4<f32>,
}
@group(0) @binding(3) var<uniform> numbers: Numbers;

#include "light.part.wgsl"

struct Varying {
    @builtin(position) position: vec4<f32>,
    @location(0) at: vec2<f32>,  // on the plate, in its own sizes
    @location(1) @interpolate(flat) how: vec4<f32>,  // what it is (4: a bolt that has struck), how far through its life, which it is, how strong
    @location(2) @interpolate(flat) tint: vec3<f32>,
    @location(3) on: vec2<f32>,  // on the screen
    @location(4) @interpolate(flat) more: vec4<f32>, // a sweep's four numbers; the way a spray goes
}

const BURST: f32 = 0.70; // how long a bolt burns where it struck, in seconds
const LOW: f32 = 0.5;     // how much of the depth of the ground is seen
const TALL: f32 = 0.8660254;

fn dice(i: vec2<f32>) -> f32 {
    let p = fract(i * vec2<f32>(0.1031, 0.1030));
    let q = p + dot(p, p.yx + 33.33);
    return fract((q.x + q.y) * q.x * 7.13);
}
fn soft(p: vec2<f32>) -> f32 {
    let i = floor(p);
    let f = p - i;
    let u = f * f * (3.0 - 2.0 * f);
    return mix(mix(dice(i), dice(i + vec2<f32>(1.0, 0.0)), u.x), mix(dice(i + vec2<f32>(0.0, 1.0)), dice(i + vec2<f32>(1.0, 1.0)), u.x), u.y);
}

@vertex
fn vs(flare: Flare, @builtin(vertex_index) i: u32) -> Varying {
    var out: Varying;
    let every = flare.when.y;
    // The clock of shaders is within the hour.
    var gone = door.time - flare.when.x;
    if (every <= 0.0 && gone < -1800.0) { gone += 3600.0; }
    var turn = 0.0;
    if (every > 0.0) { turn = floor(gone / every); gone -= turn * every; }
    let kind = i32(flare.at.w + 0.5);
    let whole = flare.when.z + select(select(0.0, BURST, kind == 0), flare.tint.w, kind == 10);
    if (gone < 0.0 || gone > whole) { out.position = nowhere(); return out; }
    let corner = vec2<f32>(f32(i == 1u || i == 3u || i == 4u), f32(i == 2u || i == 4u || i == 5u)) * 2.0 - 1.0;
    let size = flare.to.w;
    var spot = flare.at.xyz;
    var p = corner;
    var ahead = vec2<f32>(1.0, 0.0);
    var how = vec4<f32>(f32(kind), gone / flare.when.z, flare.when.w + turn * 0.37, 1.0);
    var reach = size;
    var more = vec4<f32>(0.0);
    if (kind == 0) {
        let off = (vec2<f32>(dice(vec2<f32>(turn + 3.0, flare.when.w * 91.0)), dice(vec2<f32>(turn + 11.0, flare.when.w * 57.0))) - 0.5) * 2.0 * flare.tint.w;
        let end = flare.to.xyz + vec3<f32>(off.x, off.y * 0.5, 0.0);
        if (gone < flare.when.z) {
            let t = gone / flare.when.z;
            let far = distance(flare.at.xy * vec2<f32>(1.0, 2.0), end.xy * vec2<f32>(1.0, 2.0));
            let arc = far * 0.16;
            spot = mix(flare.at.xyz, end, t) + vec3<f32>(0.0, 0.0, arc * 4.0 * t * (1.0 - t));
            let u = t + 0.02;
            let next = mix(flare.at.xyz, end, u) + vec3<f32>(0.0, 0.0, arc * 4.0 * u * (1.0 - u));
            let way = (on_screen(next.xy) - on_screen(spot.xy)) - vec2<f32>(0.0, (next.z - spot.z) * door.zoom);
            ahead = way / max(length(way), 0.0001);
            // Its tail is as long as four of it, and no longer than it has come.
            p = vec2<f32>(corner.x * 3.0 - 2.0, corner.y);
            how.y = t;
        } else {
            spot = end;
            how.x = 4.0;
            how.y = (gone - flare.when.z) / BURST;
            reach = size * 3.4;
        }
    } else if (kind == 10) {
        // Up and over, and where it comes down it stays as it came.
        let t = min(gone / flare.when.z, 1.0);
        let end = flare.to.xyz;
        let arc = distance(flare.at.xy * vec2<f32>(1.0, 2.0), end.xy * vec2<f32>(1.0, 2.0)) * 0.13;
        spot = mix(flare.at.xyz, end, t) + vec3<f32>(0.0, 0.0, arc * 4.0 * t * (1.0 - t));
        let u = min(t, 0.98) + 0.02;
        let from_ = mix(flare.at.xyz, end, u - 0.02) + vec3<f32>(0.0, 0.0, arc * 4.0 * (u - 0.02) * (1.02 - u));
        let next = mix(flare.at.xyz, end, u) + vec3<f32>(0.0, 0.0, arc * 4.0 * u * (1.0 - u));
        let way = (on_screen(next.xy) - on_screen(from_.xy)) - vec2<f32>(0.0, (next.z - from_.z) * door.zoom);
        ahead = way / max(length(way), 0.0001);
        // Its head is at the place, what is behind that follows; it is never drawn thinner than can be seen.
        let thick = max(0.055, 0.8 / max(size * door.zoom, 0.1));
        p = vec2<f32>(corner.x * 0.55 - 0.45, corner.y * thick);
        how.y = t;
        more = vec4<f32>(thick, select(0.0, clamp((gone - flare.when.z) / max(flare.tint.w, 0.01), 0.0, 1.0), t >= 1.0), 0.0, 0.0);
    } else if (kind == 1) {
        p = corner * vec2<f32>(1.08, 0.80) + vec2<f32>(0.0, 0.27);
    } else if (kind == 2) {
        p = corner * vec2<f32>(1.05, 0.80) + vec2<f32>(0.0, 0.26);
    } else if (kind == 5) {
        // Its angle is one on the ground, so it goes round with the camera.
        let far = spot.xy + vec2<f32>(cos(flare.to.x), sin(flare.to.x) * LOW) * 10.0;
        let way = on_screen(far) - on_screen(spot.xy);
        more = vec4<f32>(atan2(way.y / LOW, way.x), flare.to.y, flare.to.z, flare.tint.w);
        p = corner * 1.06;
    } else if (kind == 6) {
        p = corner * vec2<f32>(1.05, 0.85) + vec2<f32>(0.0, 0.30);
    } else if (kind == 7) {
        let way = on_screen(flare.to.xy) - on_screen(spot.xy);
        more = vec4<f32>(way / max(length(way), 0.001), 0.0, 0.0);
        p = corner * vec2<f32>(1.1, 1.0);
    } else if (kind == 8) {
        p = corner * vec2<f32>(0.72, 0.78) + vec2<f32>(0.0, 0.50);
    } else if (kind == 9) {
        p = corner * vec2<f32>(0.60, 0.62) + vec2<f32>(0.10, 0.60);
    } else {
        p = corner * vec2<f32>(0.55, 0.60) + vec2<f32>(0.0, 0.52);
    }
    out.more = more;
    // What is there for good is in the middle of its life, and comes in at once.
    if (flare.when.z > 600.0) { how.y = 0.5; }
    let foot = on_screen(spot.xy) - vec2<f32>(0.0, spot.z * door.zoom);
    if (beside(foot, reach * 5.0)) { out.position = nowhere(); return out; }
    var q = vec2<f32>(p.x, -p.y);
    if (kind == 10 || kind == 0 && how.x < 1.0) { q = ahead * p.x + vec2<f32>(-ahead.y, ahead.x) * p.y; }
    out.at = p;
    out.how = how;
    out.tint = flare.tint.rgb;
    out.on = foot + q * reach * door.zoom;
    out.position = door_place(out.on);
    // What stands about it is in the light, not before it.
    let before = select(10.0, size * 0.9, kind == 1);
    out.position.z = clamp(how_deep(spot.xy, spot.z) - before / how_far(), 0.001, 0.999);
    if (kind == 2 || kind == 6) { out.position.z = clamp(how_deep(spot.xy, spot.z) - 1.0 / how_far(), 0.001, 0.999); }
    return out;
}

// From its own colour to white, the hotter it is.
fn glowing(tint: vec3<f32>, much: f32) -> vec3<f32> {
    return mix(tint * min(much * 1.5, 1.0), vec3<f32>(1.0, 0.98, 0.94), smoothstep(0.62, 1.25, much));
}

// A circle drawn at `r` that is `thin`.
fn line_(x: f32, r: f32, thin: f32) -> f32 { return exp(-(x - r) * (x - r) / (thin * thin)); }

// Lines of six sided cells, 1 on a line.
fn cells(p: vec2<f32>) -> f32 {
    let s = vec2<f32>(1.0, 1.7320508);
    let a = (fract(p / s) - 0.5) * s;
    let b = (fract(p / s + 0.5) - 0.5) * s;
    let g = select(b, a, dot(a, a) < dot(b, b));
    let q = abs(g);
    let d = 0.5 - max(dot(q, vec2<f32>(0.5, 0.8660254)), q.x);
    return exp(-d * d * 420.0);
}

@fragment
fn fs(v: Varying) -> @location(0) vec4<f32> {
    let p = v.at;
    let kind = i32(v.how.x + 0.5);
    let t = v.how.y;
    let seed = v.how.z;
    let clock = door.time;
    // By day light needs more to be seen, and takes a little of what is behind it.
    let night = numbers.sky.w;
    var much = 0.0;
    var solid_ = 0.0;
    if (kind == 0) {
        // The head of it, and a tail that is torn by the air.
        let back = max(-p.x, 0.0) / 5.0;
        let grown = smoothstep(0.0, 0.12, t);
        let rag = soft(vec2<f32>(p.x * 1.6 + clock * 9.0, p.y * 3.2 + seed * 9.0)) - 0.5;
        let wide = 0.62 * pow(max(1.0 - back, 0.0), 0.8) * (0.6 + 0.4 * grown);
        let y = p.y + rag * 0.9 * back;
        let tail = exp(-y * y / max(wide * wide * 0.32, 0.0004)) * (1.0 - smoothstep(0.35, 1.0, back)) * (0.75 + 0.9 * rag * back);
        let r = length(p);
        much = tail * 0.85 * step(p.x, 0.2) + exp(-r * r * 9.0) * 1.5 + 0.22 * max(1.0 - r, 0.0);
        solid_ = tail * 0.5;
        // Sparks that stay behind.
        for (var k = 0; k < 5; k++) {
            let own = f32(k) * 1.9 + seed * 7.0;
            let fall = fract(clock * 2.3 + own);
            let s = vec2<f32>(-0.4 - fall * 4.0, (dice(vec2<f32>(own, floor(clock * 2.3 + own))) - 0.5) * 1.5 * (0.3 + fall));
            much += smoothstep(0.10, 0.02, length(p - s)) * (1.0 - fall);
        }
        much *= grown;
    } else if (kind == 4) {
        let r = length(p * vec2<f32>(1.0, 1.15));
        let a = atan2(p.y, p.x);
        let out_ = 1.0 - pow(1.0 - t, 3.0);
        // A ball of fire that tears open,
        let roll = soft(vec2<f32>(a * 2.2 + seed * 5.0, r * 5.0 - t * 5.0)) * 0.6 + soft(vec2<f32>(p.x * 9.0 + seed, p.y * 9.0 - t * 6.0)) * 0.4;
        let ball = smoothstep(0.0, 0.45, 0.62 * out_ + (roll - 0.5) * 0.55 - r) * pow(1.0 - t, 1.4);
        // a ring that runs from it over the ground,
        let g = length(vec2<f32>(p.x, p.y / LOW));
        let ring = line_(g, 0.95 * out_, 0.045 + 0.05 * t) * pow(1.0 - t, 1.6);
        // and splinters.
        let ray = floor(a * 3.5 + seed * 3.0);
        let far = (0.45 + 0.55 * dice(vec2<f32>(ray, seed * 31.0))) * out_;
        let splinter = smoothstep(0.10, 0.0, abs(r - far)) * smoothstep(0.42, 0.1, abs(fract(a * 3.5 + seed * 3.0) - 0.5)) * (1.0 - t);
        much = ball * 1.7 + ring * 0.8 + splinter * 0.9 + exp(-r * r * 5.0) * pow(1.0 - t, 5.0) * 1.6 + 0.35 * pow(max(1.0 - r, 0.0), 2.0) * (1.0 - t);
        solid_ = ball * 0.8;
    } else if (kind == 1) {
        // The half of a ball that stands on the ground: where the look goes in, and where it goes out.
        let rr = dot(p, p);
        let grown = smoothstep(0.0, 0.06, t) * (1.0 - smoothstep(0.90, 1.0, t));
        // It flares up when it is raised, and is hardly there after but where it is struck: who is under it must be seen.
        let calm = mix(1.0, 0.30, smoothstep(0.05, 0.22, t));
        if (rr < 1.0) {
            let k = sqrt(1.0 - rr);
            for (var side = 0; side < 2; side++) {
                let e = select(k, -k, side == 1);
                let n = vec3<f32>(p.x, -LOW * p.y + TALL * e, TALL * p.y + LOW * e);
                if (n.z < 0.0) { continue; }
                let strength = select(1.0, 0.35, side == 1);
                let ball = vec2<f32>(atan2(n.x, n.y + 0.001), n.z) * vec2<f32>(3.2, 4.4);
                let shine = 0.5 + 0.5 * sin(n.z * 9.0 - clock * 2.4 + seed * 6.0);
                let edge = pow(1.0 - abs(e), 3.0);
                // Where something strikes it, it rings.
                let hit = floor(clock * 1.7 + seed * 5.0);
                let since = fract(clock * 1.7 + seed * 5.0);
                let spot = normalize(vec3<f32>(dice(vec2<f32>(hit, 3.0)) - 0.5, 0.5, 0.25 + 0.6 * dice(vec2<f32>(hit, 7.0))));
                let away = distance(n, spot);
                let wave = line_(away, since * 0.9, 0.07) * (1.0 - since);
                much += strength * (edge * 0.75 * calm + cells(ball * 1.5) * ((0.10 + 0.22 * shine) * calm * calm + 0.9 * wave) + wave * 0.35 + 0.05 * calm * calm);
                // The rim on the ground.
                much += strength * exp(-n.z * n.z * 260.0) * 0.55 * calm;
            }
        }
        much *= grown;
    } else if (kind == 2) {
        // Drawn on the ground: two rings that turn against each other, signs between them, a star in the middle.
        let g = vec2<f32>(p.x, p.y / LOW);
        let r = length(g);
        let a = atan2(g.y, g.x);
        let grown = smoothstep(0.0, 0.10, t);
        let on = grown * (1.0 - smoothstep(0.85, 1.0, t));
        let wide = mix(0.55, 1.0, grown);
        let turn = clock * 0.5 + seed;
        much = line_(r, 0.93 * wide, 0.018) + line_(r, 0.72 * wide, 0.014) * 0.8;
        let cell = (a + turn) * 2.5464791;
        let sign_ = dice(vec2<f32>(floor(cell), 5.0 + floor(seed * 9.0)));
        let within_ = fract(cell) - 0.5;
        let up = (r / wide - 0.825) / 0.07;
        let stroke = max(smoothstep(0.10, 0.03, abs(within_ - (sign_ - 0.5) * 0.4)), smoothstep(0.12, 0.04, abs(up - (sign_ - 0.5))) * step(abs(within_), 0.28));
        much += stroke * step(abs(up), 1.0) * 0.9;
        let star = abs(sin((a - turn * 0.7) * 1.5));
        much += line_(r * mix(1.0, 0.62, star), 0.42 * wide, 0.020) * 0.6 * step(r, 0.71 * wide);
        much += 0.16 * max(1.0 - r / wide, 0.0) + 0.10 * step(r, 0.93 * wide);
        much *= 0.75 + 0.25 * sin(clock * 3.0 + seed * 9.0);
        // What goes up from it.
        for (var k = 0; k < 9; k++) {
            let own = f32(k) * 2.39996;
            let life_ = fract(clock * (0.35 + 0.05 * f32(k % 3)) + f32(k) * 0.37 + seed);
            let far = 0.25 + 0.6 * dice(vec2<f32>(f32(k), 3.0));
            let s = vec2<f32>(cos(own + clock * 0.3) * far, sin(own + clock * 0.3) * far * LOW + life_ * 0.85);
            let d = (p - s) * vec2<f32>(1.0, 0.34);
            much += smoothstep(0.034, 0.004, length(d)) * sin(life_ * 3.14159) * 1.3;
        }
        much *= on;
    } else if (kind == 5) {
        // The way an edge has gone through the air: bright where it is, thinner and darker the longer ago it was there.
        let c = cos(v.more.w);
        let s = sin(v.more.w);
        let q = vec2<f32>(p.x * c + p.y * s, p.y * c - p.x * s);
        let g = vec2<f32>(q.x, -q.y / max(v.more.z, 0.05));
        let r = length(g);
        let far = abs(v.more.y);
        let on = smoothstep(0.0, 0.55, t);
        let head = v.more.x + v.more.y * on;
        let behind = fract((head - atan2(g.y, g.x)) * sign(v.more.y) / 6.2831853) * 6.2831853;
        let come = min(far * on, 2.6);
        let k = clamp(behind / max(come, 0.001), 0.0, 1.0);
        let within_ = step(behind, come);
        let thin = pow(1.0 - k, 1.4);
        let rag = soft(vec2<f32>(behind * 3.0 + seed * 9.0, r * 14.0));
        let band = smoothstep(1.0 - 0.52 * thin - 0.02, 0.97, r) * (1.0 - smoothstep(0.97, 1.01, r));
        let edge = line_(r, 0.96, 0.02 + 0.03 * thin) * thin;
        much = within_ * (band * band * thin * (0.55 + 0.75 * rag) + edge * 1.25) * (1.0 - smoothstep(0.55, 1.0, t));
        solid_ = much * 0.35;
    } else if (kind == 6) {
        // Something heavy has come down: a ring that runs off over the ground, cracks that glow and go out, stones.
        let g = vec2<f32>(p.x, p.y / LOW);
        let r = length(g);
        let a = atan2(g.y, g.x);
        let out_ = 1.0 - pow(1.0 - t, 3.0);
        let low = step(-1.0, p.y);
        much = (line_(r, 0.95 * out_, 0.035 + 0.05 * t) * pow(1.0 - t, 1.3) + 0.5 * pow(max(1.0 - r / max(out_, 0.05), 0.0), 1.5) * pow(1.0 - t, 4.0)) * low;
        let bent = a + (soft(vec2<f32>(r * 7.0, seed * 13.0)) - 0.5) * 0.7;
        let own = floor(bent * 1.4323945 + seed * 5.0);
        let off = abs(fract(bent * 1.4323945 + seed * 5.0) - 0.5) * r;
        let long = (0.45 + 0.45 * dice(vec2<f32>(own, seed * 17.0))) * min(out_ * 1.6, 1.0);
        much += smoothstep(0.035, 0.006, off) * step(r, long) * (1.0 - r / max(long, 0.01) * 0.6) * pow(1.0 - t, 1.6) * 1.1;
        for (var k = 0; k < 8; k++) {
            let turn = f32(k) * 0.7853982 + seed * 9.0;
            let far = 0.35 + 0.5 * dice(vec2<f32>(f32(k), seed * 7.0));
            let up = 0.9 + 0.8 * dice(vec2<f32>(f32(k), seed * 3.0 + 5.0));
            let s = vec2<f32>(cos(turn) * far * t * 1.4, sin(turn) * far * t * 1.4 * LOW + up * t * (1.0 - t) * 1.5);
            let there = smoothstep(0.030, 0.016, length(p - s)) * (1.0 - smoothstep(0.75, 1.0, t));
            solid_ = max(solid_, there * 0.9);
        }
    } else if (kind == 7) {
        // Drops that a blow throws: they are what they are, and do not shine.
        var there = 0.0;
        for (var k = 0; k < 14; k++) {
            let own = vec2<f32>(f32(k) * 1.7, seed * 37.0 + 1.0);
            let speed = 0.45 + 0.95 * dice(own);
            let aside = (dice(own + 7.0) - 0.5) * 1.5;
            let way = vec2<f32>(v.more.x - v.more.y * aside, v.more.y + v.more.x * aside);
            let u = t * 0.95;
            let s = vec2<f32>(way.x, -way.y) * speed * u + vec2<f32>(0.0, (0.75 + 0.5 * dice(own + 3.0)) * u - 2.1 * u * u);
            let go = normalize(vec2<f32>(way.x * speed, -way.y * speed + 0.9 - 4.2 * u) + vec2<f32>(0.0001, 0.0));
            let d = p - s;
            let long = dot(d, go);
            let thick = mix(0.055, 0.018, dice(own + 5.0)) * (1.0 - 0.5 * t);
            there = max(there, smoothstep(1.0, 0.55, length(vec2<f32>(long / 2.2, dot(d, vec2<f32>(-go.y, go.x)))) / thick));
        }
        let mist = pow(max(1.0 - length(p - vec2<f32>(v.more.x, -v.more.y) * 0.18) / 0.34, 0.0), 1.5) * soft(p * 9.0 + seed) * pow(1.0 - t, 5.0);
        let on = max(there * (1.0 - smoothstep(0.75, 1.0, t)), mist * 1.1);
        if (on <= 0.004) { return vec4<f32>(0.0); }
        return vec4<f32>(v.tint * mix(1.0, 0.42, night) * on, on * 0.95) * door_cover(v.on);
    } else if (kind == 10) {
        // A shaft, a head of iron, and feathers; a pale streak behind it as long as it flies.
        let y = abs(p.y) / v.more.x;
        let shaft = smoothstep(0.55, 0.25, y) * step(-0.92, p.x) * step(p.x, 0.08);
        let feathers = smoothstep(1.0, 0.7, y + smoothstep(-0.72, -0.62, p.x) * 2.0) * step(-0.94, p.x);
        let head_ = smoothstep(0.9, 0.6, y + smoothstep(-0.06, 0.08, p.x)) * step(-0.08, p.x);
        let on = max(max(shaft, feathers * 0.9), head_) * (1.0 - smoothstep(0.8, 1.0, v.more.y)) * smoothstep(0.0, 0.05, t);
        if (on <= 0.004) { return vec4<f32>(0.0); }
        let c = mix(mix(vec3<f32>(0.42, 0.32, 0.20), vec3<f32>(0.58, 0.54, 0.47), feathers), vec3<f32>(0.55, 0.57, 0.60), head_) * mix(1.0, 0.40, night);
        return vec4<f32>(c * on, on) * door_cover(v.on);
    } else if (kind == 8) {
        // Whoever is in it burns without being burnt: tongues that go up about them, a ring at their feet, sparks.
        let on = smoothstep(0.0, 0.06, t) * (1.0 - smoothstep(0.88, 1.0, t));
        let up = clamp(p.y, 0.0, 1.3);
        let x = p.x / (0.34 + 0.10 * up);
        let roll = soft(vec2<f32>(p.x * 6.0 + seed * 9.0, p.y * 3.6 - clock * 3.4)) * 0.62 + soft(vec2<f32>(p.x * 13.0, p.y * 8.0 - clock * 5.6 + seed)) * 0.38;
        let shell = exp(-(abs(x) - 0.72) * (abs(x) - 0.72) * 7.0) + 0.16;
        let tongue = smoothstep(0.42, 0.95, roll + 0.42 - up * 0.62) * shell * step(0.0, p.y) * (1.0 - smoothstep(1.0, 1.7, abs(x)));
        let r = length(vec2<f32>(p.x, p.y / LOW));
        let beat_ = 0.75 + 0.25 * sin(clock * 9.0 + seed * 6.0);
        much = tongue * 0.46 + line_(r, 0.44, 0.04) * 0.40 * beat_ + 0.10 * max(1.0 - r / 0.62, 0.0) * beat_;
        for (var k = 0; k < 7; k++) {
            let own = f32(k) * 2.39996 + seed * 5.0;
            let life_ = fract(clock * (0.8 + 0.13 * f32(k % 3)) + f32(k) * 0.41);
            let s = vec2<f32>(sin(own + clock * 1.6) * (0.36 - 0.10 * life_), life_ * 1.15);
            much += smoothstep(0.022, 0.004, length((p - s) * vec2<f32>(1.0, 0.5))) * (1.0 - life_) * 1.4;
        }
        much *= on;
    } else if (kind == 9) {
        // Embers that a fire lets go: they rise, sway, are carried off by the wind and die.
        for (var k = 0; k < 16; k++) {
            let own = f32(k) * 2.39996 + seed * 11.0;
            let pace = 0.16 + 0.10 * dice(vec2<f32>(f32(k), 3.0));
            let run = clock * pace + f32(k) * 0.381;
            let life_ = fract(run);
            let turn = dice(vec2<f32>(floor(run), f32(k) + 9.0));
            let s = vec2<f32>((turn - 0.5) * 0.26 + sin(own + life_ * 7.0) * 0.07 * (0.3 + life_) + life_ * life_ * 0.42, life_ * (0.75 + 0.4 * turn));
            let r = length(p - s);
            let glow = 0.6 + 0.4 * sin(clock * 11.0 + own * 3.0);
            much += (smoothstep(0.0145, 0.005, r) * 2.4 + 0.20 * smoothstep(0.05, 0.0, r)) * (1.0 - life_ * life_) * smoothstep(0.0, 0.08, life_) * glow;
        }
    } else {
        // Wisps that wind about each other on their way up, each with a head and a tail that thins out.
        let on = smoothstep(0.0, 0.10, t) * (1.0 - smoothstep(0.80, 1.0, t));
        for (var k = 0; k < 4; k++) {
            let own = f32(k) * 1.5708 + seed * 6.0;
            let head = fract(clock * 0.42 + f32(k) * 0.29 + seed) * 1.35;
            let y = p.y;
            let behind = head - y;
            if (behind < -0.05 || behind > 0.60) { continue; }
            let wind = sin(y * 6.5 + own + clock * 1.1) * 0.20 * (0.4 + y) + (soft(vec2<f32>(y * 4.0 - clock, own)) - 0.5) * 0.12;
            let thin = mix(0.055, 0.010, clamp(behind / 0.6, 0.0, 1.0));
            let x = p.x - wind;
            let body = exp(-x * x / (thin * thin)) * smoothstep(-0.05, 0.02, behind) * pow(1.0 - clamp(behind / 0.6, 0.0, 1.0), 1.3);
            // Two holes where eyes were.
            let eyes = smoothstep(0.018, 0.010, length(vec2<f32>(abs(x) - 0.020, behind - 0.045)));
            much += body * (1.0 - 0.9 * eyes) * (1.0 - smoothstep(0.85, 1.2, head)) * 1.05;
        }
        much += 0.35 * exp(-dot(p * vec2<f32>(2.6, 5.0), p * vec2<f32>(2.6, 5.0)));
        much *= on;
    }
    if (much <= 0.002) { return vec4<f32>(0.0); }
    let c = glowing(v.tint, much);
    let hides = clamp(max(solid_, much * 0.35 * (1.0 - night)), 0.0, 0.8);
    return vec4<f32>(c * min(much, 1.0), hides) * door_cover(v.on);
}
