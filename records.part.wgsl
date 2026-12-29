// Made from records.blood, where it is said what each is: change it there.
struct Flame {
    @location(0) at: vec4<f32>, // where in the world, how far lifted, how high its flames are in points
    @location(1) how: vec4<f32>, // which it is, how broad for its height, how much smoke, how strong it burns
    @location(2) part: f32, // 0 to 2: its back, its middle, its front; from 3 on a spark
    @location(3) share: f32, // under 1 where so many burn that each has to be cheaper
    @location(4) run: vec2<f32>, // how far it goes to both sides along a line, over the flat ground
};
