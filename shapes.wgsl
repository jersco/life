// Shapes that are whole. Nothing of them is left out here, so the graphics chip need not paint what another hides.

#include "light.part.wgsl"
#include "lamps.part.wgsl"
#include "leaves.part.wgsl"
#include "crops.part.wgsl"
#include "numbers.part.wgsl"
#include "records.part.wgsl"
#include "shapes.part.wgsl"

@fragment
fn fs(v: Varying) -> @location(0) vec4<f32> {
    return painted(v, dpdx(v.uv), dpdy(v.uv), dpdx(v.world), dpdy(v.world));
}
