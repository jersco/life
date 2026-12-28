// Shapes that are seen through: near somebody whom nothing may hide, faded, or coming apart.

#include "light.part.wgsl"
#include "lamps.part.wgsl"
#include "leaves.part.wgsl"
#include "crops.part.wgsl"
#include "shapes.part.wgsl"

// A pattern of the screen's pixels, 0 to 1: with it a thing is seen through by leaving some of them out.
fn sieve(p: vec2<f32>) -> f32 { return fract(52.9829189 * fract(dot(floor(p), vec2<f32>(0.06711056, 0.00583715)))); }

// How far a crowd's opening is open, 0 to 1: `turns` is when it began to open, less than 0 when it began to close.
fn opened(turns: f32) -> f32 {
    if (turns == 0.0) { return 1.0; }
    var since = door.time - abs(turns);
    if (since < -1800.0) { since += 3600.0; }
    let share = smoothstep(0.0, 0.6, since);
    return select(1.0 - share, share, turns > 0.0);
}

@fragment
fn fs(v: Varying) -> @location(0) vec4<f32> {
    let dx = dpdx(v.uv);
    let dy = dpdy(v.uv);
    let wx = dpdx(v.world);
    let wy = dpdy(v.world);
    // Whoever stands behind it is seen through a round opening in it.
    var left_ = v.at.w;
    let spots_ = i32(numbers.more.y + 0.5);
    for (var k = 0; k < 8; k++) {
        if (k >= spots_ || left_ <= 0.0) { break; }
        let who = numbers.spots[k];
        if (v.position.z >= how_deep(who.xy, who.z) - 0.0004) { continue; }
        let d = (v.at.xy - on_screen(who.xy)) / door.zoom + vec2<f32>(0.0, who.z + 9.0);
        // Round a crowd it is as wide as the crowd.
        let more_ = max(-who.w, 0.0);
        let out_ = smoothstep(17.0 + more_, 34.0 + more_ * 1.25, length(d * vec2<f32>(1.0, 1.0 + 0.35 * step(1.0, more_))));
        // Before one it goes on to be made out; before a crowd it is gone but for a low stub, and that softly.
        if (more_ < 1.0) { left_ = min(left_, 0.10 + 0.90 * out_); continue; }
        let stub = 1.0 - smoothstep(0.12, 0.20, v.at.z);
        left_ = min(left_, 1.0 - opened(numbers.turns[k / 4][k % 4]) * (1.0 - out_) * (1.0 - stub));
    }
    if (left_ < 0.995 && sieve(v.position.xy) >= left_) { discard; }
    return painted(v, dx, dy, wx, wy);
}
