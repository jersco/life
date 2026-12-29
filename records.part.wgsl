// Made from records.blood, where it is said what each is: change it there.
struct Flame {
    @location(0) at: vec4<f32>, // where in the world, how far lifted, how high its flames are in points
    @location(1) how: vec4<f32>, // which it is, how broad for its height, how much smoke, how strong it burns
    @location(2) part: f32, // 0 to 2: its back, its middle, its front; from 3 on a spark
    @location(3) share: f32, // under 1 where so many burn that each has to be cheaper
    @location(4) run: vec2<f32>, // how far it goes to both sides along a line, over the flat ground
};
struct Flare {
    @location(0) at: vec4<f32>, // where in the world, how far lifted; what it is: 0 a bolt, 1 a dome, 2 a circle, 3 wisps, 5 a sweep, 6 a shock, 7 a spray, 8 fury, 9 embers, 10 an arrow, 11 a pool, 12 a puff, 13 a drop
    @location(1) to: vec4<f32>, // where a bolt strikes or a spray goes, how far lifted (a sweep: the angle it begins at, how far round it goes, how much of the depth of its plane is seen); how large it is in points
    @location(2) when: vec4<f32>, // from when on, after how long again (0: never), how long it lasts, which it is
    @location(3) tint: vec4<f32>, // its colour; how far off a bolt may strike (a sweep: how its plane is rolled)
};
struct Plate {
    @location(0) at: vec4<f32>, // fog: which part of the screen, 0 to 1, and how high it lies; others: where, and how far lifted; what it is: 0 fog, 1 bloom, 2 a shaft, 3 where it ends, 4 the dark edge
    @location(1) size: vec4<f32>, // fog: how much of the screen; others: how far to each side, how tall, how strong, which it is
};
struct Shade {
    @location(0) at: vec2<f32>, // the corner nearest 0, 0, in meters
    @location(1) dark: vec4<f32>, // unorm8: at that corner, the next along x, the next along y, and across from it
};
