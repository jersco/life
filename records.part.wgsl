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
struct Fore {
    @location(0) near: vec4<f32>, // two corners on the ground, from its place
    @location(1) far: vec4<f32>, // two more; of an upright side the same two
    @location(2) lifts: vec4<f32>, // how high each of the four is
    @location(3) place: vec4<f32>, // the picture's place on the ground, and where that is in the sheet, in its pixels
    @location(4) tint: vec4<f32>, // unorm8
};
struct Chunk {
    @location(0) at: vec4<f32>, // where on the ground it is, how far that is lifted, and how high over it its middle is
    @location(1) turn: vec4<f32>, // a quaternion: x and y along the tiles, z up
    @location(2) half: vec4<f32>, // half its size along its own axes, in points of ground that lies across; how much of it is there
    @location(3) what: vec2<f32>, // of what it is: 0 stone, 1 timber, 2 earth, 3 flesh, 4 ice; and which one it is
    @location(4) tint: vec4<f32>, // unorm8
};
struct Roamer {
    @location(0) place: vec4<f32>, // the middle of its home on the ground, how far that is lifted, points to a metre
    @location(1) home: vec4<f32>, // how far from its herd it keeps, across and down; which herd, 0 to 1; how far the herd roams
    @location(2) more: vec4<f32>, // which of many it is, 0 to 1; how the ground rises across and down; how high it flies, or 0
    @location(3) tint: vec4<f32>, // unorm8, over 2
    @location(4) own: vec4<f32>, // unorm8: how high the sun must stand to be seen from there; how fast it is, over 4 metres a second, or 40 in the air; its stride, over 4 metres; spare
};
struct Solid {
    @location(0) at: vec4<f32>, // its middle, in meters, z up; and which one it is, so that no two look alike
    @location(1) turn: vec4<f32>,
    @location(2) size: vec3<f32>, // half of it, along its own axes
    @location(3) shape: u32, // 0 a block, 1 a ball, 2 dust
    @location(4) tint: vec4<f32>, // unorm8
};
struct Standing {
    @location(0) place: vec4<f32>, // where on the ground its foot is, how far it is lifted, how large it is
    @location(1) when: vec4<f32>, // on the door's clock when it begins to move, seconds from its first piece to its last, which way (1 comes together, 2 comes apart, 3 sinks), how much nearer it counts
    @location(2) tint: vec4<f32>, // unorm8, over 2
    @location(3) own: vec4<f32>, // unorm8: its town's colour; the last how high the sun must stand to be seen from there
    @location(4) more: vec4<f32>, // 1 in red stone, 2 to 4 it grows (leaves.part.wgsl), and 8 for each quarter it is turned; how it answers: 1 gives, 2 pops up, 3 shakes, 4 comes from as far off as the last two say, 5 falls that way, from when it began, 6 breaks (`undone`)
};
struct Sprite {
    @location(0) place: vec4<f32>, // where on the ground it stands, how far it is lifted, and how much nearer it counts
    @location(1) rect: vec4<f32>, // from there, in points: to its left and top, and how large it is
    @location(2) uv: vec4<u32>, // u16: from and to, in the sheet's pixels
    @location(3) tint: vec4<f32>, // unorm8
    @location(4) flags: u32, // 1 gives its own light, 2 is a mark (`marked`; which one is in the upper half), 4 sways in the wind, 8 turns about its middle, 16 is a cloud of dust, 32 is a shadow, 64 shines by night alone, 128 lies on the ground; bits 8 to 15: how high the sun must stand to be seen from there; the upper half: how far it is turned (65535: the one tree of a far wood; 65534: a small thing beside it)
};
struct Piece {
    @location(0) at: vec4<f32>, // where its points count from in the world, their step, the step of their texture places
    @location(1) first: vec4<f32>, // where in the texture its places count from; how coarse it is
};
struct Cover {
    @location(0) x: u32, // u16: the quad's place across the grid
    @location(1) y: u32, // u16: its place down it
    @location(2) c00: vec4<f32>, // unorm8: how known the corner is, how watched, and which way it is pushed, 0.5 for none
    @location(3) c10: vec4<f32>, // unorm8: the corner one across
    @location(4) c01: vec4<f32>, // unorm8: the corner one down
    @location(5) c11: vec4<f32>, // unorm8: the corner across and down
};
struct Figure {
    @location(0) at: vec4<f32>, // the foot's place, points to a metre, which way it looks (0 to the viewer, turning to the right)
    @location(1) how: vec4<f32>, // what it does, how far through it is, how much its cloth streams, which of many
    @location(2) tint: vec4<f32>, // unorm8: multiplied into it, and how much of it is there; with 0 it is its own shadow
    @location(7) from_: vec4<f32>, // what it did before: that, how far, how much; and how much of it is gone (over 1: also in the cloth)
    @location(8) lift: vec2<f32>, // how far above its place on the ground it stands
};
