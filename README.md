# Life

A game engine for apps made with [Vein](https://github.com/jersco/vein), in [Blood](https://blood-lang.org): sprites by
the thousand, smooth ground, a camera under the fingers, light, and people who walk.

It is young. Today it has these things:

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

A Vein with `View.door`, which is not in a release yet. Until it is released, keep a checkout of this repository beside
your app and add the folder:

```sh
vein add ../life
```

## Where it stands

- **Seen working** in the browser, and the siege in a Mac app and on an iPhone simulator. Not yet on a phone, nor on
  Android, where the pixels of Vein's door are right on Google's emulator.
- **Walkers** are sorted and written again on the processor each frame: `life.frame` does that.
- **A rounded corner** of something that stands outside a turned part of the page cuts a surface or a world square.
- **Vein 0.4 still has `View.sprites` of its own**, beside this package, until apps have moved.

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

`example/` is a small land with a lake, trees and people, and `siege/` a wall that a boulder breaks, for which Osmosis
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
- **`light`** multiplies everything that does not glow: dusk without a second set of pictures.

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

## Coming from `View.sprites` of Vein 0.4

The types have the same names and fields. In your app:

1. `vein add ../life`, and write `life.World`, `life.Sprite`, `life.Walk`, `life.Cut`, `life.Sheet`, `life.Bend` and
   `life.Tap` where you wrote `ui.…`.
2. `v.sprites(…)` becomes `life.sprites(mut v, …)`.
3. Add `fn frame(mut s: Self, mut f: ui.Frame) { life.frame(mut f) }`: one line for all your worlds. Without it nobody
   who walks is shown, and a test says so.

## Shaders

`sprites.wgsl`, `surface.wgsl`, `solids.wgsl` and `shade.wgsl` are the shaders; `shaders.gen.blood` is what they translate to, and is committed, so
that nobody who uses Life needs a tool. After a change, with `bnaga` (the shader compiler of bgpu, MIT):

```sh
BNAGA=path/to/bnaga node path/to/vein/scripts/shaders.mjs . --namespace life
```

MIT licence.
