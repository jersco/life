# Life

A game engine for apps made with [Vein](https://github.com/jersco/vein), in [Blood](https://blood-lang.org): sprites by
the thousand, smooth ground, a camera under the fingers, light, and people who walk.

It is young. Today it has these things:

- `life.land`: a land and all that is on it in one box, seen at a tilt and turned by the fingers: ground, what lies and
  stands on it, buildings, who walks there. What is nearer hides what is farther, down to the pixel.
- `life.Sky`: the light of an hour, for all of it at once: sun or moon, the open sky, haze, snow, lit windows, lamps.
- `life.Shapes`: buildings in three dimensions in place of their pictures. They can be put together piece by piece, come
  apart or sink.
- `life.Crowd` and `life.Figure`: people, herds and heroes, bent by shaders of your own. Life says where they are, how
  far through a step, and which are in view.
- `life.sprites`: small pictures cut from one sheet, stood in a world. They lie flat or stand, cover each other by where
  they stand, take a tint and the world's light, walk along ways that bend, and can be tapped and picked by rectangle.
- `life.mesh`: a textured surface of triangles under the same camera: ground, a relief, a floor plan. Layers meet with
  soft or ragged edges, and water drifts.
- `life.solids`: blocks, round stones and dust, turned any way, with their shadow on the ground. Something else says each
  frame where they are: a physics package, say.
- `life.camera`: one camera for them all, under the fingers, the wheel and the keys.

Life stands on Vein and uses only what is public there, as any package does: its pictures are painted by shaders of its
own through Vein's door (`View.door`). It knows nothing of physics. That is
[Osmosis](https://github.com/jersco/osmosis), and a game puts the two together.

## What it needs

[Vein](https://github.com/jersco/vein) 0.5.17 or later. In your app's folder:

```sh
vein add github.com/jersco/life
```

## Where it stands

- **Seen working** in the browser, and the siege in a Mac app and on an iPhone simulator. Not yet on a phone, nor on
  Android, where the pixels of Vein's door are right on Google's emulator.
- **Walkers** are sorted and written again on the processor each frame: `life.frame` does that. A herd is not: its shader
  moves it by the clock.
- **A rounded corner** of something that stands outside a turned part of the page cuts a surface or a world square.

## Use

```blood
// In your state:
world: life.World = my_world()
moves: life.Moves = life.Moves {}

// In draw:
v.stack("map", ui.Box.fill()) { mut v =>
    let camera = life.camera(mut v, life.Camera { wide: s.world.wide, high: s.world.high }, s.moves) { by => .Moved(by) }
    let sheet = life.Sheet { source: "asset:sheet.png", wide: 2048u32, high: 742u32, px: 0.375 }
    if life.sprites(mut v, "world", ui.Box.fill(), sheet, s.world, camera) is .Some(tap) { v.answer(.Tapped(tap)) }
}

// In your `on`:
.Moved(by) => s.moves.take(by)

// In your `impl ui.App`, for worlds with walks: they move by this, and `draw` does not run for them.
fn frame(mut s: Self, mut f: ui.Frame) { life.frame(mut f) }
```

`example/` is a small land with a lake, huts, trees and people, by day and by night, and `siege/` a wall that a boulder breaks, for which Osmosis
reckons how it falls; `vein dev` in this folder runs them.

- **A sheet** is one picture with all the pieces in it. A **cut** names a piece by its pixels, and the point of the piece
  that stands where the sprite is put (a tree's foot). Pieces need two clear pixels between them. A cut with `grow: 2` is
  drawn twice as large as the sheet keeps it; a `mirrored` cut is turned left to right about its foot.
- **A sprite** is a cut at a place in the world, with a tint. A flat one lies on the ground and is under all that stands;
  the others are painted from the top of the world down. A **lift** draws it that far above where it stands.
- **A walk** is a sprite on its way, flipping through cuts. With `back` it goes to and fro. A way that bends names its
  `bends` in `World.bends`, each with the cuts for the leg that begins there.
- **A tap** gives the point of the world and the frontmost sprite or walk there.
- **`world.within(x0, y0, x1, y1)`** gives the sprites and walks that stand in a rectangle of the world, numbered as a
  tap numbers them: for picking many at once.
- **The camera** goes by the arrow keys, `+` and `-` as well as by fingers. `v.zoom_by_fingers` gives the same camera
  without the keys, and `v.slide_to(camera.x, …)` sends either of them somewhere.
- **`light`** is a `life.Sky`, and `lamps` are the lights on the ground: dusk without a second set of pictures. Without a
  sky everything is shown as it was painted.

A surface is a `life.Mesh`: `put` pieces of `life.Patch` into it and show it with `life.mesh`, under the sprites, with
the same camera. The graphics chip keeps each piece until it changes. `life.mesh` says what is in view, so that a land
too large to keep is made piece by piece.

Solid things are measured in meters, with x and y along the ground and z up, and seen at a slant: a square of ground is
twice as wide as high. A `life.Stage` says where in the world the meters lie.

```blood
// In draw, over the ground, with its camera:
if life.solids(mut v, "wall", ui.Box.fill(), stage, camera, s.solids.view_of()) is .Some((x, y)) { v.answer(.Tapped((x, y))) }

// In your `impl ui.App`, each frame: where everything is now, and whether it has come to rest.
fn frame(mut s: Self, mut f: ui.Frame) {
    let _ = s.physics.advance(seconds)
    siege.solids_of(s.physics, mut s.solids)
    life.show(mut f, "wall", s.solids.view_of(), s.physics.settled())
}
```

- They are painted from the far to the near. What lies before what is worked out for each pair that meets on the picture,
  so blocks laid over each other's joints come out right; two that run into each other are painted one over the other.
- Their stone is made by the shader, from each thing's `number`: keep it while the thing lives.
- Their shadow falls on level ground at height 0, not on one another.

## A land

`life.land` shows one world with everything in it. Its box has a depth buffer, so a man walks behind a house and in front of
the next, from whichever side they are seen.

```blood
// In your state: what always stands there, and the same as the screen keeps it.
world: life.World = standing()
packed: life.Packed = kept()   // life.Packed.new(shapes()), then packed.stood(sheet(), world)

// In draw:
let camera = life.eye(mut v, 4.0, 0.5, WIDE, HIGH)
let show = life.Show { layers: [life.Layer { sheet: sheet(), world: people }], light: noon(), lamps }
let seen = life.land(mut v, "land", ui.Box.fill(), s.ground, sheet(), s.world, s.packed, camera, show)
if seen.view is .Some(view) && s.packed.lacks(s.world, view) { v.answer(.Viewed(view)) }
if seen.tap is .Some(tap) { v.answer(.Tapped(tap)) }

// In your `on`: turned far enough, what stands is put in order for the side it is seen from.
.Viewed(view) => s.packed.face(sheet(), s.world, view)
```

- **The numbers of a land are those of a picture** seen from 60 degrees off straight down: a point down is as long on the
  ground as two across. A `lift` is as it is seen. A tile is a diamond twice as wide as high.
- **What stands still** is cut into 64 squares, and the screen keeps each. Put it all in with `Packed.stood`. In a large
  land, order its sprites by their square (`life.square`) and pack each with `Packed.grown`: a change then sends one square.
- **Layers** are what changes: the first is who walks there, by the sheet of the land; others are marks, fires, what is
  shown over their heads (`over`), what is not touched by the light (`lit: false`).
- **`Show.spots`** are those whom nothing may hide: what stands before them is seen through.

## The light

A `life.Sky` has amounts of light, not colours of a screen: 1 lights a white thing white. The example has a noon and a night;
mix the numbers of two for what lies between. Under a sky

- pictures are lit as if they had been painted at noon, lit from the left;
- a point of the ground has four shares in place of a colour, and may lean (`life.Point`), and a layer may be water or
  rock (`life.Paint`);
- the shaders read a picture of chance: copy `grain.png` of this package into your app's `assets/`.

A shader of your own gets the same light: put the marks `// ---- The light:` and `// ---- End of the light.` into it, begin
its numbers with `sun, sky, ground, haze, how` (five `vec4<f32>`), and run `node path/to/life/scripts/light.mjs FOLDER`.
`as_seen(light)` is then what the screen shows, `on_screen(place)` where a place of the land is, and `how_deep(place, lift)`
its depth.

## A shape's file

`shapes.shape(cut, "hut")` draws `assets/hut.0.v` and `hut.0.i` from near, and `hut.1.v`, `hut.1.i` from far, wherever a
sprite has that cut. `scripts/hut.mjs` makes the example's, and is short. A corner is 20 bytes, little-endian:

| Bytes | |
| --- | --- |
| 3 × i16 | x (down to the right of the picture), y (up) and z (down to the left), in tiles of `Shapes.tile` points, times 4096 |
| u16 | which piece it is of, for a shape put together or taken apart: 128 × how high the piece lies (0 to 255) + any number under 128 |
| 4 × i8 | the way it faces, times 127, and how open the sky over it is, 0 to 127 |
| 2 × i16 | its place in its stuff, times 2048 |
| 4 × u8 | which stuff; how high the sun must stand to reach it, as a tangent times 102; 1 a window, 2 the owner's cloth, 4 fire, 8 metal; 0 |

The `.i` file is its triangles, three u16 each, anticlockwise from outside. The stuffs are squares of one picture, with how high
each place is in the alpha.

## People, herds and heroes

Each is a shape bent by a shader of yours. `life.land_with` and `life.frame_with` take what an app does for its people:

- **A person** is a sprite or a walk whose cut is `life.person(kind, heading, step)`. They turn as their way turns, and their
  legs go as far as they do: `Sheet.strides` says how far one round of steps takes each kind. For each in view your function
  is called with the piles of records, one for each of `Packed.walkers`: it adds one record, laid out as your shader has it.
- **A herd** is given as records once, with its square (`Packed.grown`), for one of `Packed.herds`. Its shader moves it by
  `door.time`: a thousand cost no more than one.
- **A figure** (`life.Figure`, for `life.land` or alone with `life.figures`) goes from where it was to where it is and from
  what it did to what it does, between two draws. Its record is 60 bytes: place and points to a metre and way (4 × f32); what
  it does, how far through, how much its cloth streams, which of many (4 × f32); the tint (4 × u8); the same of what it did
  before, and how much of that is gone (4 × f32); its lift and a spare (2 × f32).

A crowd's shader has these numbers: the five of the light; wide and high of the sheet, how dark it is, how many lamps; 40
lamps (place, reach, strength); how dark shadows are, how many spots, two spare; 8 spots (place, lift, 1 for a fire).

## Coming from 0.1

- `light` of `life.sprites` and `life.mesh` is a `life.Sky`, not a colour.
- A `life.Point`'s red, green and blue go up to 1, not 2. To brighten, give the paint a `tint` over 1.

## Coming from `View.sprites` of Vein 0.4

The types have the same names and fields. In your app:

1. `vein add github.com/jersco/life`, and write `life.World`, `life.Sprite`, `life.Walk`, `life.Cut`, `life.Sheet`, `life.Bend` and
   `life.Tap` where you wrote `ui.…`.
2. `v.sprites(…)` becomes `life.sprites(mut v, …)`.
3. Add `fn frame(mut s: Self, mut f: ui.Frame) { life.frame(mut f) }`: one line for all your worlds. Without it nobody
   who walks is shown, and a test says so.

## Shaders

`sprites.wgsl`, `surface.wgsl`, `shapes.wgsl`, `solids.wgsl` and `shade.wgsl` are the shaders; `shaders.gen.blood` is what they
translate to, and is committed, so that nobody who uses Life needs a tool. After a change:

```sh
node scripts/light.mjs     # after one of light.part.wgsl.txt
vein shaders "$PWD"
```

MIT licence.
