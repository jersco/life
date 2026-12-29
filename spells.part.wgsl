// What bursts, flies and breaks out, as bodies in space, for `flares.wgsl`: a burst of fire, something on fire in the air, dust,
// ice, lightning, spirits. `across` and `foot` are where the eye's ray passes a thing's place: to the right of it and over it
// (`p.y / up`), in its own sizes; the ray goes on away from the eye. After light, drift and blaze.

fn ray_at(across: f32, foot: f32, s: f32, side: vec2<f32>, slant: f32, up: f32) -> vec3<f32> {
    let near = 0.0 - up * s;
    return vec3<f32>(side.x * across + side.y * near, side.x * near - side.y * across, foot - slant * s);
}

// Colour of fire that is `h` hot, or of a spell of that `tint`.
fn hot_as(h: f32, tint: vec3<f32>, spell: bool) -> vec3<f32> {
    if (spell) { return glowing(tint, 0.12 + h * 0.62); }
    return fire_light(fire_heat(h));
}

// A great burst on the ground, `s` seconds on: a ball that is thrown open, white and then orange, rolls up into itself, cools from
// outside and climbs as black smoke; and dust that runs out from under it.
fn through_burst(across: f32, foot: f32, s: f32, seed: f32, n: f32, first: f32, side: vec2<f32>, slant: f32, tint: vec3<f32>, spell: bool) -> vec4<f32> {
    let up = sqrt(1.0 - slant * slant);
    let r = 0.50 * (1.0 - exp(-s * 10.0)) + 0.055 * s;
    let c = 0.16 + 0.30 * (1.0 - exp(-s * 3.0)) + 0.19 * s;
    let wide = r * 1.42 + 0.03;
    // Along the ray, from where it passes the middle.
    let mid = (foot - c) * slant;
    let low = (foot - c) * up;
    let h2 = wide * wide - across * across - low * low;
    var out = vec4<f32>(0.0);
    var through = 1.0;
    let sky = as_seen(vec3<f32>(0.034, 0.030, 0.027) * (numbers.hour.sun.rgb + numbers.hour.sky.rgb * 1.5));
    let sun = to_sun_over();
    let thin = 1.0 - smoothstep(0.8, 2.6, s);
    if (h2 > 0.0 && thin > 0.0) {
        let a = mid - sqrt(h2);
        let b = min(mid + sqrt(h2), foot / slant);
        let step_ = (b - a) / n;
        for (var i = 0; i < 16; i++) {
            if (f32(i) >= n || step_ <= 0.0 || through < 0.03) { break; }
            let p = ray_at(across, foot, a + (f32(i) + first) * step_, side, slant, up);
            let q = p - vec3<f32>(BLOWS * 0.05 * s * s, c);
            // It stands on a broad foot as long as it burns, and draws a stem after it when it climbs.
            let under = max(0.0 - q.z, 0.0);
            let squat = 1.0 - smoothstep(0.35, 1.2, s);
            let far = length(vec3<f32>(q.xy * (1.0 + (1.0 - squat) * 1.5 * under / r), select(q.z * 1.10, q.z * mix(0.55, 0.72, squat), q.z < 0.0)));
            // It rolls: what is in the middle goes up and outside it comes down again.
            let rolled = vec3<f32>(q.xy, q.z + (far - 0.55 * r) * 0.9 * min(s * 2.0, 1.0)) / (0.55 + r);
            let great = drift(rolled * vec3<f32>(0.62, 0.62, 0.50) + vec3<f32>(seed * 3.7, seed * 1.9, seed - s * 0.10)) - 0.5;
            let small = drift(rolled.yxz * vec3<f32>(1.55, 1.55, 1.20) + vec3<f32>(great * 0.22, seed, 0.0 - s * 0.24)) - 0.5;
            let torn = great * 0.62 + small * 0.34;
            let edge = (r - far) / r + torn * 1.05;
            let thick = smoothstep(0.0, 0.16, edge) * thin;
            if (thick <= 0.0) { continue; }
            // The cracks between its heaps stay hot longest.
            let heat = clamp(0.96 - s * 1.22 + 0.38 * edge - torn * (1.7 + 0.6 * min(s, 1.0)), 0.0, 1.0) * (1.0 - smoothstep(0.75, 1.35, s));
            // What has burnt out thins, so that those in it are seen again soon.
            let hides = 1.0 - exp(-thick * step_ / r * mix(2.1, 7.5, max(smoothstep(0.0, 0.30, heat), 1.0 - smoothstep(0.35, 0.85, s))));
            let look = clamp(dot(q.xy, sun) / r * 0.5 + q.z / r * 0.5 + small * 1.5, -1.0, 1.0);
            let c_ = sky * (1.0 + 0.7 * look) * (1.0 - smoothstep(0.0, 0.35, heat)) + hot_as(heat, tint, spell) * smoothstep(0.02, 0.22, heat);
            out += vec4<f32>(c_, select(1.0, 0.75, spell)) * hides * through;
            through *= 1.0 - hides;
        }
    }
    // Dust off the ground, that runs out in a ring.
    let g0 = ray_at(across, foot, foot / slant - 0.07, side, slant, up);
    let away = length(g0.xy);
    let ring = 0.98 * (1.0 - exp(-s * 4.2));
    let dust = (1.0 - smoothstep(0.0, 0.24, abs(away - ring + 0.14))) * (1.0 - smoothstep(0.25, 1.3, s));
    if (dust > 0.0 && !spell) {
        let torn = drift(vec3<f32>(g0.xy * 1.1 + seed, away * 0.7 - s * 0.6));
        let on = dust * smoothstep(0.22, 0.95, torn) * 0.60;
        out += vec4<f32>(as_seen(vec3<f32>(0.095, 0.072, 0.050) * (numbers.hour.sun.rgb + numbers.hour.sky.rgb)) * (0.7 + 0.6 * torn) + vec3<f32>(0.9, 0.26, 0.05) * exp(-s * 5.0), 1.0) * on * through;
    }
    return out;
}

// Something on fire that flies: its head at the middle, its flames blown back along `x`, round about the way it goes. `e` is depth.
fn through_comet(p: vec2<f32>, t: f32, seed: f32, long: f32, n: f32, first: f32, tint: vec3<f32>, spell: bool) -> vec4<f32> {
    let back = clamp(-p.x / long, 0.0, 1.0);
    let wide = 0.62 * pow(1.0 - back, 0.7) + 0.04;
    let reach = wide * 1.5 + 0.05;
    let head = max(p.x, 0.0);
    let h2 = reach * reach - p.y * p.y - head * head;
    if (h2 <= 0.0) { return vec4<f32>(0.0); }
    let half_ = sqrt(h2);
    let step_ = 2.0 * half_ / n;
    var out = vec4<f32>(0.0);
    var through = 1.0;
    for (var i = 0; i < 16; i++) {
        if (f32(i) >= n || through < 0.03) { break; }
        let e = (f32(i) + first) * step_ - half_;
        let r = length(vec3<f32>(p.y, e, head));
        let torn = 0.62 * (drift(vec3<f32>(vec2<f32>(p.y, e) * 0.42 + seed, p.x * 0.16 + t * 1.1)) - 0.5) + 0.40 * (drift(vec3<f32>(vec2<f32>(e, p.y) * 0.95 - seed, p.x * 0.36 + t * 1.9)) - 0.5);
        let edge = wide - r + torn * (0.30 + 1.6 * back);
        if (edge <= 0.0) { continue; }
        let hides = 1.0 - exp(-smoothstep(0.0, 0.16, edge) * step_ * 3.4);
        let heat = clamp(edge * 1.5 + 0.50 - 0.85 * back, 0.0, 1.0);
        out += vec4<f32>(hot_as(heat, tint, spell), 0.9) * hides * through;
        through *= 1.0 - hides;
    }
    return out;
}

// A heap of dust or smoke, round and torn, that turns over as it swells. `t` 0 to 1 is how far through its time.
fn through_puff(p: vec2<f32>, t: f32, seed: f32, n: f32, first: f32, side: vec2<f32>, slant: f32, dust: vec3<f32>, lamps: vec3<f32>) -> vec4<f32> {
    let h2 = 1.0 - dot(p, p);
    if (h2 <= 0.0) { return vec4<f32>(0.0); }
    let up = sqrt(1.0 - slant * slant);
    let half_ = sqrt(h2);
    let step_ = 2.0 * half_ / n;
    let sun = to_sun_over();
    var out = vec4<f32>(0.0);
    var through = 1.0;
    for (var i = 0; i < 16; i++) {
        if (f32(i) >= n || through < 0.05) { break; }
        let s = (f32(i) + first) * step_ - half_;
        // Its middle is where the ray is nearest: up on the screen is `up` of height and a little of depth.
        let near = 0.0 - slant * p.y - up * s;
        let q = vec3<f32>(side.x * p.x + side.y * near, side.x * near - side.y * p.x, up * p.y - slant * s);
        let r = length(q);
        let torn = 0.6 * (drift(vec3<f32>(q.xy * 0.34 + seed * 3.1, q.z * 0.34 - t * 0.32 + seed)) - 0.5) + 0.4 * (drift(vec3<f32>(q.yx * 0.80 - seed, q.z * 0.80 - t * 0.55)) - 0.5);
        let thick = smoothstep(0.05, 0.75, 0.78 - r + torn * 1.35);
        if (thick <= 0.0) { continue; }
        let hides = 1.0 - exp(-thick * step_ * 3.4);
        let look = clamp(dot(q.xy, sun) * 0.45 + q.z * 0.45 + torn * 0.9, -1.0, 1.0);
        // The light of the hour, from the sun's side and out of the sky, and that of fires from below.
        let lit = numbers.hour.sun.rgb * (0.55 + 0.45 * look) + numbers.hour.sky.rgb * (0.90 + 0.25 * look) + lamps * (0.30 - 0.10 * look);
        out += vec4<f32>(as_seen(dust * lit), 1.0) * hides * through;
        through *= 1.0 - hides;
    }
    return out;
}

// A nest of ice: spikes with five sides and a point, that lean out from the middle and shoot up one after another. The ray is
// cut by the sides of each, so that every facet is where it is. Gives its light and how much it hides.
fn through_ice(across: f32, foot: f32, secs: f32, sinks: f32, seed: f32, side: vec2<f32>, slant: f32, tint: vec3<f32>) -> vec4<f32> {
    let up = sqrt(1.0 - slant * slant);
    let d = vec3<f32>(0.0 - side.y * up, 0.0 - side.x * up, 0.0 - slant);
    let o = ray_at(across, foot, 0.0, side, slant, up);
    var best = 99.0;
    var last = 99.0;
    var n_in = vec3<f32>(0.0, 0.0, 1.0);
    var n_out = n_in;
    var low = 0.0;
    var behind = 0.0;
    for (var k = 0; k < 8; k++) {
        let own = f32(k);
        let one = dice(vec2<f32>(own + 1.0, seed * 91.0));
        let two = dice(vec2<f32>(own + 7.0, seed * 57.0));
        let grown = smoothstep(0.0, 1.0, (secs - own * 0.03) / 0.15) * (1.0 - sinks);
        if (grown <= 0.02) { continue; }
        let turn = own * 2.39996 + seed * 40.0 + one;
        let out_ = select(0.10 + 0.27 * sqrt(own / 7.0) + 0.05 * two, 0.0, k == 0);
        let lean = out_ * (0.9 + 0.8 * two);
        let high = (1.18 - 1.25 * out_ + 0.30 * one) * grown;
        let thick = 0.040 + 0.040 * two;
        let way = vec2<f32>(cos(turn), sin(turn));
        let u = normalize(vec3<f32>(way * lean, 1.0));
        let tip = vec3<f32>(way * out_, 0.0) + u * high;
        // Far from the ray: nothing of it is met.
        let c = tip - u * high * 0.5 - o;
        let off = c - d * dot(c, d);
        if (dot(off, off) > (high * 0.5 + 0.06) * (high * 0.5 + 0.06)) { continue; }
        let e1 = normalize(cross(u, vec3<f32>(0.31, 0.95, 0.0)));
        let e2 = cross(u, e1);
        var t0 = -9.0;
        var t1 = o.z / slant;
        var na = u;
        var nb = u;
        let w = o - tip;
        for (var j = 0; j < 5; j++) {
            let a = f32(j) * 1.2566371 + one * 6.0;
            let e = e1 * cos(a) + e2 * sin(a);
            // The shaft narrows a little, its point fast; the point is cut aslant.
            for (var m = 0; m < 2; m++) {
                let steep = select(0.115, 0.62 + 0.35 * sin(a + two * 6.0), m == 1);
                let v = e + u * steep;
                let at = dot(v, w) - select(thick * grown * 0.45, 0.0, m == 1);
                let by = dot(v, d);
                if (by < 0.0) { let s = 0.0 - at / by; if (s > t0) { t0 = s; na = v; } }
                else if (by > 0.0) { let s = 0.0 - at / by; if (s < t1) { t1 = s; nb = v; } }
                else if (at > 0.0) { t1 = -99.0; }
            }
        }
        if (t0 >= t1) { continue; }
        if (t0 < best) { behind = select(0.0, 1.0, best < 90.0); best = t0; last = t1; n_in = normalize(na); n_out = normalize(nb); low = clamp((o.z - slant * t0) / max(high, 0.01), 0.0, 1.0); }
        else { behind = 1.0; }
    }
    let flash = 1.0 - smoothstep(0.0, 0.45, secs);
    if (best > 90.0) {
        // Cold breath that spills out over the ground.
        let g = o + d * (foot / slant - 0.05);
        let r = length(g.xy);
        if (r > 0.92) { return vec4<f32>(0.0); }
        let mist = smoothstep(0.92, 0.25, r) * smoothstep(0.30, 0.85, drift(vec3<f32>(g.xy * 0.7 + seed, secs * 0.16 - r * 0.3))) * 0.34 * smoothstep(0.0, 0.3, secs) * (1.0 - sinks);
        let lit = as_seen(vec3<f32>(0.34, 0.40, 0.46) * (numbers.hour.sun.rgb * 0.7 + numbers.hour.sky.rgb * 1.2)) + tint * (0.05 + 0.5 * flash);
        return vec4<f32>(lit, 1.0) * mist;
    }
    let sun = normalize(vec3<f32>(to_sun_over(), max(numbers.hour.sun.w, 0.2)));
    let light = numbers.hour.sun.rgb * (0.10 + 0.85 * max(dot(n_in, sun), 0.0)) + numbers.hour.sky.rgb * (0.65 + 0.35 * n_in.z);
    let through = clamp((last - best) / 0.22, 0.0, 1.0);
    // Pale where it is thin and at its top, deep and blue where one looks far into it; its back sides show through.
    var own = mix(vec3<f32>(0.50, 0.62, 0.70), vec3<f32>(0.055, 0.135, 0.215), through * (0.95 - 0.45 * low));
    own *= 0.72 + 0.56 * abs(dot(n_out, vec3<f32>(0.36, 0.48, 0.80)));
    let edge = pow(1.0 + dot(n_in, d), 3.0);
    let glint = pow(max(dot(reflect(d, n_in), sun), 0.0), 26.0);
    var c = as_seen(own * light + vec3<f32>(0.55, 0.68, 0.80) * edge * (numbers.hour.sky.rgb + numbers.hour.sun.rgb * 0.25) * 0.8) + (numbers.hour.sun.rgb + numbers.hour.sky.rgb) * glint * 0.45;
    c += tint * (0.05 + 0.16 * (1.0 - through) + 0.40 * flash) * (0.45 + 0.75 * abs(dot(n_in, vec3<f32>(0.62, 0.35, 0.70))) + edge);
    let hides = (0.80 + 0.16 * max(through, behind)) * smoothstep(0.0, 0.06, low + 0.03);
    return vec4<f32>(min(c, vec3<f32>(1.0)), 1.0) * hides;
}

// How far lightning is off its line at `u` (0 to 1), to two sides: jagged, and at its ends on it.
fn jag(x: f32, own: f32) -> vec2<f32> {
    let i = floor(x);
    let a = vec2<f32>(dice(vec2<f32>(i, own)), dice(vec2<f32>(i, own + 31.0)));
    let b = vec2<f32>(dice(vec2<f32>(i + 1.0, own)), dice(vec2<f32>(i + 1.0, own + 31.0)));
    return mix(a, b, x - i) - 0.5;
}
fn strays(u: f32, own: f32) -> vec2<f32> {
    return (jag(u * 5.0, own) * 0.30 + jag(u * 13.0, own + 3.0) * 0.13 + jag(u * 31.0, own + 5.0) * 0.045) * min(min(u, 1.0 - u) * 7.0, 1.0);
}
// Lightning from one place to another, and its branches, as wires of light in space: `sees` is how much of either side one sees
// from here. Lengths are in halves of its own; `fine` is a pixel.
fn through_bolt(p: vec2<f32>, own: f32, sees: vec2<f32>, fine: f32) -> f32 {
    let u = p.x * 0.5 + 0.5;
    var much = 0.0;
    let thin = max(0.0065, fine * 0.75);
    if (u >= 0.0 && u <= 1.0) {
        let y = dot(strays(u, own), sees);
        let slope = (dot(strays(u + 0.004, own), sees) - y) / 0.008;
        let off = abs(p.y - y) / sqrt(1.0 + slope * slope);
        much = exp(-off * off / (thin * thin)) * 1.7 + 0.30 * exp(-off * 26.0);
    }
    for (var k = 0; k < 4; k++) {
        let b = f32(k) * 9.0 + own;
        let from_ = 0.10 + 0.19 * f32(k) + 0.12 * dice(vec2<f32>(b, 2.0));
        let long = 0.16 + 0.20 * dice(vec2<f32>(b, 4.0));
        let v = (u - from_) / long;
        if (v < 0.0 || v > 1.0) { continue; }
        let a = dice(vec2<f32>(b, 6.0)) * 6.2831853;
        let y = dot(strays(from_, own) + (vec2<f32>(cos(a), sin(a)) * 0.34 * v * long * 2.6 + jag(v * 6.0, b) * 0.10 * min(v * 5.0, 1.0)), sees);
        let y1 = dot(strays(from_, own) + (vec2<f32>(cos(a), sin(a)) * 0.34 * (v + 0.02) * long * 2.6 + jag((v + 0.02) * 6.0, b) * 0.10 * min((v + 0.02) * 5.0, 1.0)), sees);
        let slope = (y1 - y) / (0.04 * long);
        let off = abs(p.y - y) / sqrt(1.0 + slope * slope);
        let slim = max(thin * 0.6, fine * 0.6);
        much += (exp(-off * off / (slim * slim)) * 0.8 + 0.10 * exp(-off * 40.0)) * (1.0 - v);
    }
    return much;
}

// Threads of light that wind up about a place, some before it and some behind.
fn through_wisps(p: vec2<f32>, clock: f32, seed: f32, side: vec2<f32>, slant: f32) -> f32 {
    let up = sqrt(1.0 - slant * slant);
    var much = 0.0;
    for (var k = 0; k < 5; k++) {
        let own = f32(k) * 1.2566371 + seed * 6.2831853;
        var near = 0.0;
        var x = 0.0;
        var z = 0.0;
        for (var i = 0; i < 3; i++) {
            z = clamp((p.y + slant * near) / up, 0.0, 2.1);
            let a = own + z * (2.3 + 0.35 * f32(k % 3)) - clock * 2.0;
            let r = (0.52 - 0.17 * z) * (0.85 + 0.15 * sin(clock * 1.3 + own * 3.0));
            let q = vec2<f32>(cos(a), sin(a)) * r;
            x = side.x * q.x - side.y * q.y;
            near = side.y * q.x + side.x * q.y;
        }
        let run = drift(vec3<f32>(own * 0.13, 0.3, z * 0.42 - clock * 0.42));
        let on = smoothstep(0.30, 0.66, run) * smoothstep(0.0, 0.12, z) * (1.0 - smoothstep(1.0, 1.95, z));
        let off = abs(p.x - x);
        much += (exp(-off * off * 1500.0) * 1.0 + 0.24 * exp(-off * 15.0)) * on * (0.65 + 0.70 * near);
    }
    return much;
}

// Light drawn into a ball, that turns.
fn through_orb(p: vec2<f32>, clock: f32, seed: f32, n: f32) -> f32 {
    let h2 = 0.36 - dot(p, p);
    if (h2 <= 0.0) { return 0.0; }
    let half_ = sqrt(h2);
    let step_ = 2.0 * half_ / n;
    var much = 0.0;
    let c = cos(clock * 1.7 + seed);
    let s = sin(clock * 1.7 + seed);
    for (var i = 0; i < 8; i++) {
        if (f32(i) >= n) { break; }
        let e = (f32(i) + 0.5) * step_ - half_;
        let q = vec3<f32>(p.x * c - e * s, p.x * s + e * c, p.y);
        let r = length(q) / 0.6;
        // Drawn round and in.
        let a = r * 2.6 - clock * 2.2;
        let w = vec2<f32>(q.x * cos(a) - q.y * sin(a), q.x * sin(a) + q.y * cos(a));
        much += smoothstep(0.52, 0.88, drift(vec3<f32>(w * 1.1 + seed, q.z * 1.4 + r * 0.6 - clock * 0.25)) + 0.16 * (1.0 - r)) * (1.0 - r) * step_ * 3.6;
    }
    return much;
}

// A spirit: a hood with nothing in it and arms held out, whose robe is torn off below. It looks the way it flies, `way` over the
// flat ground. How much light, and how much of it is hollow.
fn through_wraith(across: f32, foot: f32, clock: f32, there: f32, seed: f32, way: vec2<f32>, n: f32, first: f32, side: vec2<f32>, slant: f32) -> f32 {
    let up = sqrt(1.0 - slant * slant);
    let aside = vec2<f32>(0.0 - way.y, way.x);
    let half_ = sqrt(max(0.49 - across * across, 0.0));
    if (half_ <= 0.0) { return 0.0; }
    let a = max(0.0 - half_ / up, (foot - 1.95) / slant);
    let b = min(half_ / up, foot / slant);
    if (b <= a) { return 0.0; }
    let step_ = (b - a) / n;
    var much = 0.0;
    for (var i = 0; i < 16; i++) {
        if (f32(i) >= n) { break; }
        let p = ray_at(across, foot, a + (f32(i) + first) * step_, side, slant, up);
        // Ahead, aside and up of it; it leans the way it goes, and trails behind below.
        let f = dot(p.xy, way) - 0.24 * (p.z - 0.9) - 0.05 * sin(p.z * 5.0 - clock * 4.0);
        let g = dot(p.xy, aside) + 0.05 * sin(p.z * 4.0 - clock * 3.1 + seed);
        let torn = drift(vec3<f32>(vec2<f32>(f, g) * 1.0 + seed, p.z * 0.45 + clock * 0.30)) - 0.5;
        let head = 0.19 - length(vec3<f32>(f, g, p.z - 1.50) * vec3<f32>(0.9, 1.0, 0.82));
        let low = clamp(1.35 - p.z, 0.0, 1.35);
        let robe = 0.12 + 0.13 * smoothstep(0.0, 0.35, low) + 0.06 * low - length(vec2<f32>(f * 1.15, g)) - 0.6 * max(p.z - 1.42, 0.0) - 1.5 * max(0.35 - p.z, 0.0);
        let arm_f = clamp(f, 0.0, 0.42);
        let arm = 0.055 - length(vec3<f32>(f - arm_f, abs(g) - 0.17 + 0.10 * arm_f, p.z - 1.18 - 0.28 * arm_f));
        let body = max(max(head, robe), arm) + torn * (0.08 + 0.36 * low);
        // The face is a hole.
        let face = smoothstep(0.13, 0.07, length(vec3<f32>(f - 0.15, g, (p.z - 1.49) * 0.8)));
        much += smoothstep(-0.01, 0.10, body - (1.0 - there) * 0.35) * (1.0 - 0.95 * face) * (0.40 + 0.80 * smoothstep(0.4, 1.6, p.z)) * (1.0 - 0.50 * smoothstep(0.02, 0.14, body)) * step_ * 3.4;
    }
    return much;
}

// Flames about somebody who is not burnt by them: they stand in a ring and lick up past them.
fn through_fury(across: f32, foot: f32, clock: f32, seed: f32, n: f32, first: f32, side: vec2<f32>, slant: f32) -> f32 {
    let up = sqrt(1.0 - slant * slant);
    let half_ = sqrt(max(0.25 - across * across, 0.0));
    if (half_ <= 0.0) { return 0.0; }
    let a = max(0.0 - half_ / up, (foot - 1.45) / slant);
    let b = min(half_ / up, foot / slant);
    if (b <= a) { return 0.0; }
    let step_ = (b - a) / n;
    var much = 0.0;
    for (var i = 0; i < 16; i++) {
        if (f32(i) >= n) { break; }
        let p = ray_at(across, foot, a + (f32(i) + first) * step_, side, slant, up);
        let r = length(p.xy);
        let ring = 1.0 - abs(r - 0.32 + 0.05 * p.z) / 0.13;
        if (ring <= 0.0) { continue; }
        let torn = drift(vec3<f32>(p.xy * 1.1 + seed, p.z * 0.55 - clock * 0.95));
        much += smoothstep(0.50, 0.85, torn + 0.26 * ring - 0.34 * p.z + 0.06) * ring * step_ * 3.2;
    }
    return much;
}
