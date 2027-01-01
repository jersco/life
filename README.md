# Life

A game engine for apps made with [Vein](https://github.com/jersco/vein), in [Blood](https://blood-lang.org): sprites by
the thousand, smooth ground, a camera under the fingers, light, and people who walk.

It is young. Today it has these things:

- `life.land`: a land and all that is on it in one box, seen at a tilt and turned by the fingers: ground, what lies and
  stands on it, buildings, who walks there. What is nearer hides what is farther, down to the pixel.
- `life.Sky`: the light of an hour, for all of it at once: sun or moon, the open sky, haze, snow, lit windows, lamps, and how
  bleak the land is (what `how[3]` has over 1): greens and seas turn to ash and lead, red and strong blue stay.
- `life.Shapes`: buildings in three dimensions in place of their pictures. They can be put together piece by piece, come
  apart, sink or break.
- `life.Crowd` and `life.Figure`: people, herds and heroes, bent by shaders of your own. Life says where they are, how
  far through a step, and which are in view.
- `life.Gait`: a game may decide what happens ten or twenty times a second; this makes smooth steps, blows and turns of it.
- `life.Relief`: how a land lies that your rules know as square tiles: low shores, rolling meadows, mountains with ridges and
  gullies; and with it what the sun and the sky reach.
- `life.Ground`: ground too large to make at once, in pieces made where the eye goes and let go behind it, coarser from afar.
- `life.clouds`: clouds over what nobody has seen, a few that drift over the rest, and mist.
- `life.veil`: a veil over a land that is lifted where it is told, over time: a drifting sea of mist where nothing is known, which tears into wisps where it gives way and is pushed aside ahead of those who walk (`Veil.part`), a cold dim wash where it is known but not watched now, and clear where it is watched.
- `life.Flame`: fires, from a torch to a burning roof: each fills its space, so that it is another from every side and logs
  and people stand in it, with smoke that the fire lights from below and sparks that fly (`Show.flames`; `life.fires` over a
  picture).
- `life.Flare`: what is thrown, laid and raised, once or again and again by the clock: fire, arrows, blood and dust, spells
  and life bars (`Show.flares`; `life.flares` over a picture).
- `life.Chunk`: broken pieces of stone, timber, earth, flesh and ice that tumble and lie there, as solid blocks (`Live.chunks`).
- `life.Roamer`: herds that graze and go on, birds that circle, moved by the graphics chip alone.
- `life.ways`: the easiest way round water, cliffs and buildings, in few straight legs: a package of its own that needs
  neither Vein nor a screen, so that a server may have it too.
- `life.Near`: who is near whom: places by the square of ground they lie on, gathered anew in one pass whenever they
  have moved (`Near.gathers`) and asked as often as one likes (`Near.about`, which goes through those that may be
  within reach of a point), with no list made for each question.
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

This is Life 0.8, which needs [Vein](https://github.com/jersco/vein) as its `main` is now, newer than 0.5.23. Clone both beside your
app, and in your app's folder:

```sh
../vein/vein add ../life
```

With a released Vein, `vein add github.com/jersco/life` brings the newest Life that has a version tag, which that Vein can build.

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

`example/` is a small land with a lake, huts, trees, people, flocks and a hero who goes where you tap, round what is in his
way, by day and by night, and `siege/` a wall that a boulder breaks, for which Osmosis reckons how it falls. `wilds/` is an island of 128 tiles a side with woods and mountains, under clouds that part where you
tap. `vein dev`, `vein dev siege` and `vein dev wilds` in this folder run them.

- **A sheet** is one picture with all the pieces in it. A **cut** names a piece by its pixels, and the point of the piece
  that stands where the sprite is put (a tree's foot). Pieces need two clear pixels between them. A cut with `grow: 2` is
  drawn twice as large as the sheet keeps it; a `mirrored` cut is turned left to right about its foot.
- **A sprite** is a cut at a place in the world, with a tint. A flat one lies on the ground and is under all that stands;
  the others are painted from the top of the world down. A **lift** draws it that far above where it stands.
- **A walk** is a sprite on its way, flipping through cuts. With `back` it goes to and fro. A way that bends names its
  `bends` in `World.bends`, each with the cuts for the leg that begins there. A frame costs what the walks in view cost:
  the others are not even read, however many walk the land.
- **A tap** gives the point of the world and the frontmost sprite or walk there.
- **`world.within(x0, y0, x1, y1)`** gives the sprites and walks that stand in a rectangle of the world, numbered as a
  tap numbers them: for picking many at once. Give it the engine's clock and the seconds since your last draw, and it
  has everybody where they are by now.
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
  land, order its sprites by their square (`life.square`) and give each with `Packed.grown`: a change then sends one square.
  A square is packed when it comes into view, so nothing stands there before `face` was called.
- **From afar** a wood need not have all its trees: `Sprite.afar` says of each that it stays, goes, or grows in place of
  those that go. `Show.ahead` makes all that a land may paint with ready in the first seconds, or the first zoom or fight waits for it. `Show.far`, `Show.dots` and `Show.smooth` say how finely a land is drawn, for a weak machine, and `Show.holds`
  lets it stand still while a list scrolls over it.
- **Light that goes on.** Give `Show.next`, and the last word of `life.clouds`, the light a second from now, and it changes in
  every picture and not in steps from draw to draw. `Sky.toward` is the light between two others.
- **Layers** are what changes: the first is who walks there, by the sheet of the land; others are marks, fires, what is
  shown over their heads (`over`), what is not touched by the light (`lit: false`).
- **Snow** lies on whatever looks up of the shapes, by how much lies on the plain (`Sky.how`): roofs, walls and trees. A shader of your own
  for shapes calls `snowed` (`shader/leaves.blood`).
- **Shadows.** `Show.casts: 2048` gives every shape of the land a shadow with its own outline, on the ground, on the other shapes and on itself, whichever way the land
  is turned and the sun stands. The number is how many pixels a side the picture has that they are read from: 1024 is enough for a phone's browser,
  and 0 is none. That picture is painted anew only when something is built or falls, when the eye goes some way, and as the sun goes on, so it
  costs next to nothing between. `Shapes.casts_none(file)` leaves out what is low and there by the thousand, like grass. Crowds and herds throw their own shadow as
  before, and walk through those of the shapes.
- **`Show.clock`** is a clock of your own for all that the shaders do by it, for a world that is slowed or wound back; `Show.others` are fires and
  flares that shaders of your own paint (`life.Effects`).
- **`Show.spots`** are those whom nothing may hide: what stands before them is seen through. A crowd is one spot that is `wide`: woods and
  houses open as wide before it.
- **`Show.chosen`** is a place: what stands there has a thin warm rim, which does not stir. `life.mark` makes the ring under somebody, the edge of a lot, the place
  they are bound for, an arrow over it, what a mouse is over, or a wave from what was put down, as a sprite that moves by itself.
  With the time of the tap that it answers, it springs in.

## Ground from tiles

Rules like square tiles, and a picture that follows them looks like a chessboard. Three things stand between the two, and
`wilds/land.blood` puts them together in some 100 lines:

```blood
// Once, when the land is opened: how it lies. Water, rock, or so many steps high.
let lies = life.Relief.of(SIZE, { x, y => life.Tile { high: 3.0, water: is_sea(x, y), rock: is_rock(x, y) } })

// Whatever is laid out as on flat ground is stood on it; and what a finger sees is found.
let world = lies.stand(tiles, move world)
let (x, y) = lies.under(tiles, tap.x, tap.y, tap.turn)

// The ground: Life says which pieces, you say what is on them.
let g = life.Ground.new(SIZE, tiles, move mesh)
for a in g.beneath() { g.put(a, piece(a)) }
// In draw, `life.Show { from: g.from(), coarse: g.coarse(camera.scale.x), … }`, and:
if seen.view is .Some(view) && g.lacks(view) { v.answer(.Viewed(view)) }
// In your `on`:
.Viewed(view) => for a in g.wants(view) { g.put(a, piece(a)) }
```

`a.net(wide)` lays an uneven net of triangles over an area: `wide` says for every point of the finest grid how many tiles wide
the triangles may be there, so a meadow has few large ones and a cliff many small ones. Areas side by side share the points of
their borders. `life.Mixed` takes such a net as it is.

- **`life.Tiles`** says where the tiles lie in the world. A tile is a diamond, 48 points wide and 24 high if you say nothing.
- **Heights** are in steps. Water lies at 1, open land at about 2, hills go to 6 or so. How high rock stands is found: the
  deeper in its range, the higher, and never so that it hides ground one could walk on. `life.Rock` has the numbers of it.
- **Bridges**: `lies.deck(tx, ty, high)` lays a deck over a tile. Whoever crosses is lifted onto it and tapped on it, and the
  ground under it stays as it is. `lies.undeck()` takes them all away.
- **An area** (`life.Area`) is a piece to be made: `a.points()` of them, `a.place(i)` in tiles. `a.patches` makes the patches of
  what each layer does at each point, and leaves out what lies hidden under another.
- **Edges**: `life.Kinds.cover` says how far ground of one kind covers an area, with an edge that curves between the tiles, and
  still says in the middle of every tile what the rules say of it. Read it at a `life.warped` place, and so all else that must
  meet it.
- **What changes**, give a number: `g.put(a, patches, number)`; `g.held()` has the pieces with theirs, so that only those are
  made anew whose number is another now.
- **`life.wavy` and `life.chance`** are the same chance on every machine, from a place and a seed.

Clouds go over the box of the land, with its camera: `life.clouds(mut v, "clouds", ui.Box.fill(), "asset:clouds.png", sky, wide,
high, camera, light)`. `life.Clouds.of` takes how closed they are at the crossings of a grid, one every four tiles or so. They are
painted with a picture of chance of yours; `blood run --release life.draw.main -- wilds` makes one. `life.Drift` says how those that pass over the open land
look: how few, how large, how thick.

A veil lies over the land and all that stands on it, under your controls, and is lifted a tile at a time where your game tells
it. Keep a `life.Veil` in your state, made on a tile grid: `life.Veil.of(tiles, x0, y0, across, down)` covers `across` by
`down` quads from tile corner `(x0, y0)`, each two tiles wide. Tell it tiles as they become known, watched or no longer watched:
`veil.know(tx, ty)` for one known at once, `veil.lift(tx, ty, at)` for one that starts lifting at the second `at` of your
clock, and `veil.watch(tx, ty, on)` as it is watched now; one no longer watched falls back over some seconds. Each frame, say
who walks: `veil.part(walkers, clock)` takes a `life.Parting` for each, with a key that stays theirs, where they are in tiles
and how far they see, and clears the mist about those who move, continuously and not from tile to tile, and pushes it aside
ahead of them. Draw it once over the land's box, after the land and before your controls, with
`life.veil(mut v, "veil", ui.Box.fill(), veil, wide, high, camera, light)`; it takes the same noise picture and `light` as
`life.clouds`, and reads the picture three times a pixel: for what bends the mist, its billows and its wisps. Then, from your
app's `fn frame`, call `life.veil_frame(mut f, "veil", veil, clock)`: it eases only the tiles that are changing, and sends
only the rows of the field that changed. The veil's shader keeps all its look in named constants at the top of `shader/veil.blood`.

## Ways round what stands in the way

`life.ways` lies in `ways/` and has no dependencies. In the `deps` of the package that has your rules:

```blood
Dep { name: "life.ways", source: .Git { url: "https://github.com/jersco/life", tag: "v0.7.0", path: "ways" } }
```

and then `vein update life.ways`. Write the address as `vein add` writes that of Life, without `.git`: the two must be the same.

It has one function. You say what a step from a square to one next to it costs over the usual 10, or 14 across a corner:

```blood
let way = life.ways.find(SIZE, SIZE, walls, from, to, { a, b =>
    if is_sea(b) || is_cliff(a, b) { .None } else if is_bog(b) { .Some(18u64) } else { .Some(0u64) }
})
```

What comes back are the squares where the way turns, with both ends, or nothing where no way leads. `walls` are squares nobody
enters but whoever starts or ends there. All is whole numbers: every machine finds the same way. A straight leg may cost a
tenth more than the steps it stands for, so a way goes round a bog but not round every bush.

## The light

A `life.Sky` has amounts of light, not colours of a screen: 1 lights a white thing white. The example has a noon and a night;
mix the numbers of two for what lies between. Under a sky

- pictures are lit as if they had been painted at noon, lit from the left;
- a point of the ground has four shares in place of a colour, and may lean (`life.Point`), and a layer may be water, rock or
  a meadow (`life.Paint`). What lies over grass with an edge of its own, a path or a field, says so with `tufts`, and the
  blades reach into it;

## Parts for your shaders

Shaders are written in Blood, with [bgpu](https://github.com/jersco/bgpu): files in a folder `shader/` of your package, which
`vein shaders` translates. What yours share with Life's they call by its name, and nothing has to be said beside it:

```blood
namespace my.app.shader.tent

/// @fragment
pub fn fs(v: Varying, @bgpu.group(0) @bgpu.binding(3) numbers: life.LandNumbers, @bgpu.group(0) @bgpu.binding(0) door: bgpu.Door) -> simd<f32, 4> {
    let sun = v.n.dot(life.shader.to_sun(numbers.hour)).max(0.0)
    life.shader.as_seen(v.c.scale(sun), numbers.hour).to4(1.0) * bgpu.door_cover(door, v.at)
}
```

What a function needs of the numbers and of the door it takes as arguments. The files of `shader/` are

| File | Gives you |
| --- | --- |
| `numbers` | what each shader is told, as a struct (they are `life.LandNumbers` for crowds and for shapes, `life.ShineNumbers` for figures): the app fills the same struct that the shader reads |
| `light` | `as_seen`: what the screen shows of an amount of light; `on_screen`: where a place of the land is; `how_deep`: its depth; `to_sun`, `to_eye` |
| `cast` | `past`: how much of the sun gets by what stands there, with a soft edge; `past_corner`: the same with one look, for the corner of somebody who walks |
| `lamps` | `lamplight`: what they throw at a place; under a `Sky.mood`, `lamps_on`: what falls on a side that faces somewhere, and its glint; `lamps_from`: which way somebody's shadow falls. They take how dark it is and how many are lit |
| `herd` | `roamed`, `circled`: where one is by now, how it looks, how far its legs have gone; `herd_place`: where a point of its body is |
| `hooves` | four legs: `footfall`, where a foot is in its round and that it stays where it was set down; `leg_to`, the leg that takes it there |
| `bones` | `Body`: a skeleton and how it is bent; `limb`, `tread` bend it, `moment` and `between` lead over from what it did before; `carried`: where a point of the mesh has come to; `stood`: where that is on the screen |
| `shape` | what a shader for `Shapes.shader` or `Shapes.cut` begins with: its records, `vs`, and `painted`: the look of a point |
| `leaves` | how what grows is turned, leans with the wind and falls: `turned_by`, `in_wind`, `toppled`, `grown_to`, `leaf_tone`; and `snowed` |
| `crops` | rows of stalks: `is_crop`, `crop_sways`: how far the wind takes them, `crop_tone`: ripe ears and green leaves, each a little different |
| `noise` | `dice`, `grain`: chance, rough and smooth; `lit`: a colour of the screen as an amount of light |
| `records` | what comes with each thing drawn |

`example/shader/hero.blood` and `example/shader/sheep.blood` use the first five, `shader/shapes.blood` the next three.

## Fires

```blood
show.flames = [life.Flame { x, y, lift, high: 23.0, smoke: 0.4 }]                                  // a hearth
show.flames.push(life.Flame { x, y, lift: ridge, high: 34.0, smoke: 2.5, run_x: 30.0, run_y: 15.0 }) // a roof, all along its ridge
```

- `high` is how high the flames are, `broad` how broad for that, `strong` how well it burns. With `run_x` and `run_y` it burns
  along a line, as far to both sides: one such fire is far cheaper than a row of them, and gives one column of smoke. A
  `smoke` over 1 goes up that many times as high.
- Put it where it is: the depth of the land hides it, and it is right from every side.
- A `life.Lamp` at the same place, or a little before it, flickers with it: both ask `flicker` (`shader/light.blood`).
- The eye's ray is followed through each (`shader/flames.blood`, `shader/blaze.blood`) in 6 to 18 steps, the fewer the smaller it is seen;
  under 34 pixels it is one plate and has no sparks. Over 24 fires, those that are not close get cheaper still. What it is
  torn by is a block of soft noise, `assets/drift.png`, made by `blood run --release life.draw.main -- drift`; `shader/drift.blood` reads it.

## Flares

A `life.Flare` is one thing at a place for a while, and `life.Glare` says of what. `from` is when it begins by the door's clock,
`every` how often it comes again, `secs` how long it lasts; `size`, `tint` and `spread` say how large, what colour, and one thing
that differs from kind to kind (`flares.blood` has all of them).

```blood
show.flares = [life.Flare { glare: .Blaze, x, y, size: 90.0, from: now, secs: 2.9, seed: 3.0 }]
```

- **Light:** `Bolt`, `Dome`, `Circle`, `Wisps`, `Sweep` (the way of an edge), `Shock`, `Fury`, `Orb`, `Stroke` (lightning), `Flash`.
- **Fire:** `Blaze`, a burst that climbs into black smoke; `Burn`, a fire that is left behind, burns for `secs` and goes out;
  `Embers`; `Comet`, something on fire that comes from its other place.
- **What flies and falls:** `Arrow`, which flies high and sticks; `Shaft`, one whose head is where you say; `Spray` and `Drop`,
  drops and splinters; `Puff`, dust or smoke; `Pool`, which spreads on the ground.
- **Spells:** `Wraith`, a spirit that goes to its other place; `Mark`, frost or a burn that grows on the ground; `Ice`, spikes that
  shoot up.
- **`Gauge`:** how much is left of somebody, as a bar. Keep a `life.Bar` for each: `bar.goes(left, clock, secs)` lets it sink and what
  a blow took run after it, and `bar.flare(…)` is the `Gauge`.

Some belong together and are told in one go: `life.lightning(mut flares, places, at, …)` strikes the first of the places and leaps
on to the others; `life.ice_runs` breaks out of the ground along a way and says when it is there, `life.ice` all about a place;
`life.dust_ring` rolls out from under what came down. A function of yours says how high the ground is (`relief.lift`).

A `Shaft`, a `Comet` and a `Drop` are said anew for each picture (`life.Live`), for whoever throws them knows where they are.

They are bodies in space, as fires are (`shader/spells.blood`): smoke and flames are followed along the eye's ray, ice is cut out of
it facet by facet, lightning strays to two sides of its line. So they turn with the land. Only what lies on the ground, the
circles, frost and burns, is a picture, `assets/signs.webp`, drawn with [Bloodshot](https://github.com/jersco/bloodshot) by
`draw/signs.blood` (its first lines say how).

What breaks off is a `life.Chunk`: a block with real sides, turned as you say and lit by the hour, with a soft shadow. No two are
alike, for the `seed` knocks in their corners; what they are `of` says how they break and take the light. Whoever moves them says
where they are for each picture, so they too go into `life.Live`:

```blood
live.chunks.push(life.Chunk { x, y, lift: ground, high: 9.0, turn: (q.x, q.y, q.z, q.w), half: (4.0, 3.0, 2.0), of: .Stone, seed: 0.37 })
```

`turn` is a quaternion whose x and y lie along the tiles and whose z is up, `half` is in points of ground that lies across the picture,
and `high` is how far over the ground its middle is seen. All of them are one draw and their shadows another, so hundreds are cheap.

## What breaks

A sprite with a shape whose `answers` is `.Breaks(was, is, high)` is broken: `was` of it was gone and `is` is gone `spread` seconds
after `begun`, `high` tiles tall. From 0 to 1 it loses single blocks out of its face, with cracks between them, and then the more
from the top down, and one looks into its insides. If `is` is 2 it comes down: in `spread` seconds it goes course by course from its
top to the ground, and the blocks are yours to throw from where they were (`life.Chunk`). With `glows` what is of wood smoulders
along its edges.

```blood
s.world.sprites[i].answers = .Breaks(0.3, 0.6, 2.0)
s.world.sprites[i].begun = (now % 3600.0).to_f32()
shapes.blocks = [3u32, 4u32]   // which of the stuffs are laid of stone: those break in blocks, the others splinter
show.dents = [life.Dent { x, y, high: 0.6, wide: 0.34 }]   // a hole knocked out of whatever shape stands there, of whole blocks, chipped pale about it (16 at once)
shapes.worn = 0.8              // what is built has stood in the weather: patches wider than a square of its stuff, damp at its foot
```

A wall of stone, under 2.2 tiles high, is masonry all through: its parapets go first, then its faces, while its heart bears whoever
stands on it until it comes down, and what is of wood and under 1.3 is a fence, which goes stake by stake. What has rooms says so with
`rooms: true`, however low it is: its walls are broken through in holes, and what grows in it is trodden down or stripped to its
twigs. A roof loses its tiles in holes, and through them one sees laths, rafters and the room. Give `high`
as the shape has it: a wall said to be higher than it is never looks broken at its top.

## A shape's file

`shapes.shape(cut, "hut")` draws `assets/hut.0.v` and `hut.0.i` from near, and `hut.1.v`, `hut.1.i` from far, wherever a
sprite has that cut. `blood run --release life.draw.main -- hut` makes the example's, and is short. A corner is 20 bytes, little-endian:

| Bytes | |
| --- | --- |
| 3 × i16 | x (down to the right of the picture), y (up) and z (down to the left), in tiles of `Shapes.tile` points, times 4096 |
| u16 | which piece it is of, for a shape put together or taken apart: 128 × how high the piece lies (0 to 255) + any number under 128 |
| 4 × i8 | the way it faces, times 127, and how open the sky over it is, 0 to 127 |
| 2 × i16 | its place in its stuff, times 2048 |
| 4 × u8 | which stuff; how high the sun must stand to reach it, as a tangent times 102; 1 a window, 2 the owner's cloth, 10 what is sewn on that and waves with it, 4 fire, 8 metal, 16 a leaf, 24 a blade of grass; how bright that leaf is, 1 to 255, or, of what is built, how the sun reaches it turned one, two and three quarters: the first of the steps 0, 0.36, 0.65, 1.1, 1.8, 2.5 plus 6 times the second plus 36 times the third |

What walks is a shape too, when its cut has one: a boat, a banner that is carried. A walk of a cloth's cut that comes after it on the
same way gives it its colour. A walk whose sprite is `flat` or `dusty` stays a picture.

Of what there are thousands of, more files help: `shapes.levels("tree", [2.2, 1.1, 0.6])` draws `tree.0` seen as large as 2.2 or
larger, and `tree.3` under 0.6. `shapes.levels_all([0.95, 0.42])` says it for all given so far.

Nobody should see one file take the place of another: each thing goes over at a size of its own, up to 15 % about the number, so
that a town changes piece by piece while the eye comes nearer, and goes back only when the eye has gone back some 12 %. A land is laid anew only now and then while one zooms; it is laid a few times more then,
until all have gone over. Make the
files so that they look alike at that size: one between near and far for all that has fine parts.

The `.i` file is its triangles, three u16 each, anticlockwise from outside. The stuffs are squares of one picture, with how high
each place is in the alpha.

**Low poly, and without a picture:** `life.Shapes.hewn(stuffs, red)` instead of `Shapes.new` paints every triangle flat and in one colour. A stuff is
then a `life.Made { laid, light }`: its colour as light, and how it is laid, a `life.Laid`: `.Plain`, `.Courses`, `.Stones`, `.Boards`, `.Beam`, `.Tiles`,
`.Straw` or `.Daub`. Each stone, board or tile is a face with a tone, a lean and a bevel of its own, and its joints fade with distance.

`Sprite.turn` turns what is built by whole quarters: 0.25 has it look to the right of where it looked.

What a shape does is a matter of its sprite: `moves` takes its pieces together or apart, and `answers` is for a hand. It
`.Gives` when it is touched, `.Pops` when it is done, `.Shakes` for no, `.Comes(x, y)` from there while it is carried, `.Falls(x, y)` that way when it is felled, and `.Breaks(…)`
(below):

```blood
.Tapped(tap) => if tap.sprite is .Some(i) { s.world.sprites[i].begun = (tap.time % 3600.0).to_f32(); s.world.sprites[i].answers = .Gives }
```

Set it back to `.Still` when you like: while one answers, the land is painted 60 times a second.

**Trees.** A sprite that `sways` and has a shape is one that grows: each is turned its own way by where it stands, all of it leans
with the wind, and its leaves take the sprite's `tint` as their own colour, while trunk and boughs stay as they are. So ten
shapes and a colour for the season make a wood that is a wood from every side. From afar `Sprite.afar` thins it, as it does pictures.
Grass is the same with 24 for 16: its blades bow far lower than a tree, to gusts that run over the land. The back is not drawn: give a
blade both sides.

**Crops.** A corner with 32 (ripe), 64 or 128 (green) among its marks is of a field: it sways, has a colour of its own, and a slow
wave of light runs over all fields along the wind. With 16 it is a stalk, whose `v` is how high up it is; without, the dark inside of a row.

If your shapes need more than Life's shaders have, water or glass, give `Shapes.shader` and `Shapes.cut` your own.
Begin with copies of `shader/shapes.blood` and `shader/shapes_cut.blood`; who is drawn when, and with what, stays Life's.

## People, herds and heroes

Each is a shape bent by a shader of yours. `life.land_with` and `life.frame_with` take what an app does for its people:

- **A person** is a sprite or a walk whose cut is `life.person(kind, heading, step)`. They turn as their way turns, and their
  legs go as far as they do: `Sheet.strides` says how far one round of steps takes each kind. For each in view your function
  is called with the piles of records, one for each of `Packed.walkers`: it adds one record, laid out as your shader has it.
- **A herd** is given as records once, with its square (`Packed.grown`), for one of `Packed.herds`. Each is a
  `life.Roamer`: where its home is, how far it roams, how fast it goes. By that the land leaves out whoever is too far
  off to be seen. Its shader moves it by the clock, with the part `The herd`:
  a thousand cost no more than one, and nothing is sent for them. They keep away from the land's `spots`.
- **A crowd that throws its own outline.** Let the shadow's shader hang a corner on its pose as the body's does, then lay it on the ground:
  `life.shader.shade_of(at, up, shone, numbers, door)` says where a point `up` over the ground falls, away from the sun or from the lamp beside them,
  and how dark; `life.shader.shade_deep(g, high, layer, door)` how deep it lies. `life.craft.layered(places, tris)` gives each corner its layer and the
  triangles in the order to paint them in, so that an arm before a chest darkens the ground once. With `laid: true` the crowd's own triangles are
  used; a `file.s.i` may hold fewer.
- **A crowd's shadow** may have a shader of its own: `life.Crowd { shader, shadow: .Some(…), file }`, whose triangles are in
  `file.s.i`. Then the land draws the crowd before its ground, and the ground under it is not painted at all. `shader` must
  then paint no shadow and `discard` nothing; whoever's `tint` lets something through is drawn after the ground.
- **A figure** (`life.Figure`, for `life.land` or alone with `life.figures`) goes from where it was to where it is and from
  what it did to what it does, between two draws. Its shader has the part `The bones`, which reads its record.
- **A gait** makes figures of beats. Keep a `life.Gait` for each, and tell it each beat what your rules say:

```blood
// Twenty times a second: he runs, and has come so many rounds of his steps farther.
s.gait.beat(RUNS, .On(metres / 2.5), life.way(dx, dy), 0.05)
// Or he strikes, and so much of the blow is done.
s.gait.beat(STRIKES, .To(done), life.way(dx, dy), 0.05)

// In draw, on his way from where he was at the last beat to where he is:
s.gait.figure(0u32, SIZE, (was_x, was_y, 0.0), (x, y, 0.0))
```

  Between two beats he goes on without a jump; one act passes into the next; whoever starts to run from walking keeps step.

- **Whoever goes by what happens** and not by a way known beforehand, as in a fight, is put there picture by picture. Show the
  land with `Show.live`, and in `fn frame` call `life.frame_live(mut f, put, more)` (or `life.frame_said(mut f, packed, put, more)` if `fn frame` also calls `Packed.says`: then nobody is missing for a moment who passes from one to the other): `more` is given a `life.Live` and adds
  records to `people`, flares to `flares`, broken pieces to `chunks`, and to `figures` where those of `Show.figures` with the same `tag` are now. What
  stands need not be drawn anew for it. `life.go_on(mut bodies, wants, secs, blocks)` moves such a crowd: each `life.Body`
  gathers pace toward where it wants to go, pushes past the others (the lighter by `weight` gives more) and slides along the
  squares of `life.Blocks` and round its `posts`, round things such as trunks.
- **The way round** for such a one: `blocks.toward` says where to head now, the first turn of the shortest way round squares and
  posts, each post as thick as it is. `blocks.ways(x, y)` says how far it is to as many places as one likes at once.

```blood
let ways = blocks.ways(x, y)
if ways.long(blocks, foe_x, foe_y) is .Some(far) { … }          // how far it is, or none when no way leads there
let (ax, ay) = blocks.toward(x, y, foe_x, foe_y, body.wide)    // where to head now: as far along as one can go straight
if blocks.clear(x, y, ax, ay, body.wide) { … }                 // whether somebody so wide can go straight
let (bx, by) = blocks.as_far(x, y, foe_x, foe_y, body.wide)    // as far straight that way as is open: a place on this side of a wall
```

- **How somebody of such a crowd wants to go:** `life.arrives(from, to, pace, stop)` slows them down at the end of their way, and
  `life.goes_past(bodies, i, want, but, side)` gives them a step to the side in time where another is in the way.

A crowd's shader has these numbers: the six of the light; wide and high of the sheet, how dark it is, how many lamps; 40
lamps (place, reach, strength); 24 bulks that hide them and 10 `vec4<f32>` that say which hide which lamp; 4 for lamps that are carried; 1 and 144 for which lamps reach which patch; how dark shadows are, how many spots, the place that is chosen; 8 spots (place, lift, 1 for a fire, less than 0 for how wide a crowd is), and after 4 more, when each spot began to open (`Spot.turns`); and 4 `vec4<f32>` that say how the picture of the shadows lies (`life.Cast`).

## Minds

Whoever does something by himself, a soldier, a wolf, a gate, a villager, is made of the same few parts. None of them knows
what it is used for; what makes a wolf a wolf stands in tables.

1. **What he is at:** a machine told as lines, `life.Shift { from, on, to }`. `life.shifted(table, now, happens)` says what he is at then.
   `life.Now` is one at work: `now.happens(table, on, clock)`, `now.hears(table, all, clock)` where several things are so at once, and
   `now.waits(table, lasts, clock)` for what time does by itself. It knows what it `was`, so `now.share(secs, clock)` takes whoever draws it from
   the one look to the other. `life.reached` tells what a table can come to, and `life.drawn` draws it for a page (Mermaid).
2. **Whom or what he goes for:** a `life.Taste`. Each thing to choose from is a `life.Choice`: how far it is, how far aside, how many are at it
   already, a rank that goes before all, and which of your own signs it shows. A `life.Like` says how much a sign is worth, and `life.Pick` keeps the best.
3. **How he gets there:** `life.Block`s and their ways, `life.arrives`, `life.goes_past`, and the ways and ranks below.

```blood
const HURT: u64 = 1u64
const HORNED: u64 = 2u64
let wolf = life.Taste { each: 0.5, likes: [life.Like { is: HURT, but: HORNED, adds: -3.0 }] }   // rather a hurt one, by three steps
let pick = life.Pick {}
for k in 0..flock.len() { pick.weighs(k, wolf.much(life.Choice { far: far_to(k), taken: after(k), signs: signs_of(k) })) }
if pick.who is .Some(k) { … }
```

A table is a value: print it, change it while the game runs, give another kind another one.

## What an eye would call wrong

`life.watch` is a package of its own that looks at bodies picture after picture and says who goes backwards, runs to and fro, spins, jumps,
snaps round, is gone for a moment, stands idle, is stuck, or stands in another. It knows places and times and nothing of what draws them,
so it judges a game that runs without a screen as well as one that is played. What counts as wrong are numbers (`Limits`).

```blood
let watch = life.watch.Watch {}
watch.sees(clock, all)      // each picture: `life.watch.Seen { who, x, y, way, gait, … }` of everybody
watch.ends()
for f in watch.faults { say("${f.who} ${f.wrong.says()} at ${f.from}") }
```

A movement can be judged by itself too, before anybody makes it in a game: `life.watch.judged(body, movement, seen)` is given where the points of
a body are at `life.watch.moments(secs)` moments of it, and finds feet that slide or sink, limbs longer than they are, points that jump, and a
round that does not close. In a model room, `room.faults` shows them beside the time, and pressing one shows the moment.

**People who move like people.** `life.watch.walking_legs()` and `running_legs()` are what hip, knee and ankle do in a round, as gait
laboratories measure it; `bent` says what the joints of your own leg are at, and `legs.off(u, bent)` how far that is from a human's, in
degrees squared. `life.watch.Climb` betters any row of numbers by trying, so that a gait finds its own numbers instead of being guessed:

```blood
let c = life.watch.Climb.new([0.60, 0.43], [0.02, 0.02], { at => score(at) })   // where to begin, how far a try goes, what is better: less
c.goes(20000, { at => score(at) })                                             // c.at, c.score
```

State machines that are told as tables (`life.Shift`) can be watched as well. `life.watch.Course` counts which way through its table everybody
goes, finds the ways nobody ever goes, those that are in no table, and who twitches: goes over to something and is back at once, which the eye
sees as a tremble and hardly ever finds.

```blood
let course = life.watch.Course.new([life.watch.Machine { name: "A door", start: "Shut", lines: [("Shut", "A friend comes", "Opens"), …] }])
course.sees(clock, all)            // each picture: `life.watch.Being { machine: 0, who, is: "Opens" }` of everybody
course.times(0, "Shut", "Opens")   // course.passages, course.twitches, course.there(0, "Opens"), course.trail(0, who)
```

`life.studio.machine_drawn` draws one of them live: all it can be, how many are at each, and its ways, bright as somebody goes them.

`life.watch.touching(all)` says who stand in each other at one moment. `life.studio.Above` is the ground of that moment from straight above, for a
page beside the game: everybody in the ink of their side and with the way they look, a line to whom they are at (`Seen.at`), a ring round who
stand in each other, and a press on one chooses them:

```blood
let from = life.studio.Above.fits(all, 296.0, 260.0)        // so that all are in it
from.everybody(mut v, e, "above", all, inks, s.chosen, { who => .Choose(who) })
```

## A room to look at models in

`life.studio` is a package of its own for the tool a game is made with: shelves of everything the game has, with a search, and one
thing at a time on a stand that turns, with metres on the ground, or the whole of a shelf beside each other. What it does can be stopped, slowed and wound back. A game gives a
list and draws what is on the stand, with `life.land`, with sprites or on a canvas; for `life.land` there is `Stand`.

```blood
s.room = life.studio.Room.new(things, ["Noon", "Night"], 11.16)     // each thing: name, shelf, what it does, how large
s.room.screen(mut v, e, facts, { mut v, all, camera => draw(all) })  // in `draw`; each of `all`: which, where, doing what, how far into it
s.room.goes(f.time)                                                  // in `frame`
s.room.take("hall.2", "half-gone")                                    // by words
```

A thing that has states instead of doings, a wall or a door, gives its table as `Thing.machine`. The room draws it, and the ways that lead out
of what it is at now stand over it as buttons: press one, and it goes there. `Machine.lasts` says which states end by themselves, after how
many seconds and in what. `Shown.walked` has every step so far, so your own code can play the thing up to any moment, wound back as well.
With `acts` beside it, those are what brings it about, and `Shown.act` says which is chosen. What does not go by the clock alone, a body that
physics lets fall, your code says itself once a frame: `room.tells("Lies dead")`. By words: `room.take("wall.5", "holed>falls")`, or
`room.take("Guard", "arrow>stands>falls")`.

One movement can be seen whole in one picture: by words, `?model=NAME:ACT:SIDE:MS:WHICH:LIGHT:8:120ms` puts eight moments of it beside each other.
`Act.pace` says how many points a second somebody goes by the ground while doing so: the ground then passes under them, and a foot that slides is seen.

`Shapes.listed` names all shapes a game has, `Shapes.only` shows them as one of their files has them, and `Shapes.given` puts one that was
made just now beside the one in the files.

**Changing a model and seeing it at once.** `life.studio.desk` is a program beside the window that has the machine: it reads the numbers of
your source for sliders, and whenever a file of the source changes it has the thing on the stand made again and sends it into the window,
where it stands beside the old one, with what is known of both in numbers: triangles, size, pieces that touch nothing, triangles that look
inward, slivers, textures out of scale. The game's files stay as they are until "Keep it". Your game says what makes its things:

```blood
life.studio.desk.lends(life.studio.desk.Desk {
    numbers: ["shader"]                       // folders whose source has numbers to try
    maker: .Some(life.studio.desk.Maker {
        source: ["art"], builds: ["blood", "build", "my.art.main", "-o", "build/art"], program: "build/art"
        words: { name => ["shape", "OUT/shapes", name.clone()] }     // OUT/shapes stands for assets/shapes
        measured: [("shapes", 1.0)]                                  // and is measured, a unit being a metre
    })
})?
```

**Stuffs and effects too.** `life.studio.sample(stuff, sort, dense)` is a slab and a ball of one of your stuffs, for `Shapes.given`; a picture of the stuffs made
anew is worn by all shapes of the stand. What a thing is tried with quickly may be put into the game in another way: `Maker.kept_by`. An effect is laid in
`Set.flames` and `Set.flares`, and in `flames_before` and `flares_before` to be painted by the shaders as they were when `Stand.remembers` was last called:
`Stand.repainted` says that they are others now, and `Room.repainted` puts the two beside each other.

**Several games and apps, and what they were like.** `life.studio.ProjectsRoom` is a room for the window that lists every game and app on this
machine that vein makes, each with the states kept of it: open it, keep how it is now, go back, send to GitHub. The desk does the work when it is lent
`projects: .Some(life.studio.desk.Projects { own: …, file: … })`; `file` is of this machine and says where the others lie. The same by words:

    desk projects FOLDER --app NAME                one more game or app
    desk open | keep NAME "what it shows" | restore NAME | push "what is new" [--all] | gather NAME      with --project P for another than its own

What a state is belongs to vein (`vein do keep`): `kept/APP/NAME.kept/` in the project with the state, a picture, and the commits of all code it was made
with. `push` sends what is kept and the commits that wait, with `--all` every changed file; nothing goes if a secret or a private address is in it.
`gather` on another machine fetches the code beside the project at the commits it was kept with, and leaves alone what is there.

In the window send what `Room.on` and `Room.asks` give you down a web socket to `life.studio.port_of(folder)`, with the folder that `application.about` names, give what comes back to `Room.hears`,
and the files that gives to `Stand.takes`: shapes, crowds and models find their place by their names, pictures come over the same port. `life.studio.desk.all_measured` has the numbers of all shapes of a folder without a window,
and `life.craft.Baked.measure` those of one. The line itself, web sockets and the files of a page on one port, is `life.line`.

## Ways, ranks and turns

What moves on a land is mostly one of a few things. They are small functions without a picture, which you may use anywhere:

- **A way** (`life.Path`) is told by how far one has come along it: `path.at(far)`, `path.heads(far)`, `path.long()`. Points of
  a land count twice down the picture; for tiles, metres and plans give it a `slant` of 1. `life.straightened(squares)` takes
  the staircase out of a way over squares, `life.rounded(way)` takes its corners in a curve.
- **Those who follow** somebody who sets out anew: `life.follow_on(way, tail, was, far)` puts so much before the new way as they
  are long, along the way they came, so that a column turns as a snake does.
- **Setting out:** `life.joins(lane, at, gone, pace, blocks)` is the way of somebody who stands anywhere when their column goes: they
  join their lane ahead of them, at a brisk or an easy step, and never go back to where it begins.
- **Ranks:** `life.rows` puts people into rows of `life.Place`s, `life.beside(at, looks, 0.0 - place.back, place.aside)` says where that is
  on the land; `life.in_rings` stands them all round something, `life.strewn` strews anything over a round place.
  `life.nearest_places(from, to, kinds)` says who goes to which place, so that nobody crosses another.
- **Easing:** `life.eased(a, b, x)` is a share that begins and ends softly; `life.follows` comes after something, `life.trailed` does so with a
  weight of its own and is right there at an even pace, `life.heaved` heavily, `life.turned` turns the shorter way round, and `life.left_over` lets one movement flow into another.

```blood
let road = life.follow_on(life.rounded(life.straightened(squares)), LONG, was, far)
let (x, y) = life.beside(road.at(LONG + gone), road.heads(LONG + gone, 12.0), 0.0 - place.back, place.aside)
```

## Under a roof

`life.party` shows who is in some rooms. The rooms are shapes like the houses of a land, in `life.Shapes` of their own so that
they are only read when somebody looks in; a `life.Setting` says where each stands (sprites whose cuts name them), which flames
burn there and what light there is. With them come figures and people of your crowds (`life.Guest`: where from and to, what
they do and did before). All of it shares one depth, so people pass behind a table and sit at it. Seen from close by, say how
large all is (`life.Lamps.size`) and how high each lamp hangs (`life.Lamp.hangs`), and its light falls as in the land. `life.frame_with` moves everybody between two draws: say every quarter of a second where each
of them will be a little later.

## What is drawn first

A graphics chip skips what is hidden by something it has drawn already, if the shader leaves nothing out. So a land draws its
shapes and crowds first, then the ground that hides all under it, from the nearest piece to the farthest, and then what is
seen through: water and soft edges, shadows, whatever is faded, pictures. You need do nothing for it but three things:

- Set the paints of a `life.Ground` before the first piece is put.
- Give a crowd's shadow its own shader, as above.
- Give a model whose figures fade, or throw shadows of their own, a second shader, `Model.faded`; `shader` then need not
  `discard` for it.

A `life.Mesh` whose pieces you number yourself is painted in the order of their numbers, as it always was.

## A mood

`Sky.mood` turns the light of an hour into that of a dark tale: every lamp stands somewhere, so that stones and walls are lit from its
side and glint where they are wet, houses (`Lamps.bulks`) throw shadows, fog lies in the hollows, thins out up the slopes and glows about the lamps,
shafts (`Show.shafts`) come down, and the picture runs from teal darks to orange lights. `Paint.gleams` says what gleams, and
the alpha of a texture how high each place of it is. The first eight lamps may be carried (`Lamp.goes_x`), and their light goes along; one that is `thrown` flares up where it lands.
Its last number is 1 for lamps in every pixel and 0 for a weaker machine, where the corners of the ground ask them.

## Shadows were pictures

A land's shapes throw real shadows with `Show.casts` ([above](#a-land)); sprites with `shadow: true` under them are no longer needed. A crowd's shader stands in them with
`life.shader.past_corner(place, lift, numbers.cast, cast, nearest)` times its sun, and two more arguments of `vs`:

```blood
@bgpu.group(0) @bgpu.binding(11) cast: bgpu.DepthTex2D, @bgpu.group(0) @bgpu.binding(12) nearest: bgpu.DepthSampler
```

A fragment shader calls `past`, whose edges are soft.

## Shaders were WGSL

Life's shaders are Blood now, and the parts `life/NAME.part.wgsl` are gone. A shader of yours that took one with `#include` is
written in Blood too: a file in `shader/`, that calls `life.shader.…` ([above](#parts-for-your-shaders)).

## Coming from 0.7

- Shaders of your own that take `light` have one number more after `how`: `mood: vec4<f32>`; those that take `lamps` have
  `stands: array<vec4<f32>, 24>`, `hides: array<vec4<f32>, 10>`, `carried: array<vec4<f32>, 8>`, `grid: vec4<f32>` and
  `near: array<vec4<f32>, 144>` (which lamps reach which patch of the land) after `lamps`.
- `grain.png` comes with the package: take your copy out of your `assets/`.
- `Ground.jumped` is new: say it when the eye goes to another place at once.
- `life.Tap.mods` are the keys held with a tap.
- `Show.holds` is new, for a land with lists over it. Clouds hold without being asked.
- A shader has no numbers of its own any more: take `life.LandNumbers` or `life.ShineNumbers`.
  The six of the light are in `numbers.hour`, the lamps and what stands in their light in `numbers.lit`.

## Coming from 0.6

- `drift` of `life.clouds` is a `life.Drift`: how much, how few, how large and how thick. Without it they are smaller, fewer and
  thinner than they were; as before is `life.Drift { few: 0.5, large: 2.82, thick: 0.92 }`.
- A shape's record is 56 bytes, not 44: after 1 for red stone come how it answers and two numbers for that.

## Coming from 0.3

- `Packed.grown` and `Packed.stood` take neither the sheet nor the side: `packed.grown(at, key, from, many, live)`,
  `packed.stood(world)`. Nothing stands on a land before `packed.face` was called for what is in view; `life.land` says what
  that is, and `packed.lacks` whether there is something left to do.
- A crowd's numbers have four more at their end. The first is from how far what stands grows and goes, 0 for never, and the
  others are spare. A shader that does not ask for them needs no change.

## Coming from 0.2

- A crowd's numbers have the place that is chosen after how many spots there are (`more.zw`), where two were spare.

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

The files of `shader/` with a `/// @fragment` in them are the shaders, the others what they share. `shaders.gen.blood` is what
they translate to, for the web, Apple's and Android's graphics, and is committed, so that nobody who uses Life needs a tool.
What they are told stands in `shader/numbers.blood`: the app fills the struct that the shader reads. The bytes given for each
thing drawn are declared in `records.blood`, filled by field name (`life.Record.put`) and measured by `life.record_size`; a test
holds them beside what the shaders read (`life.record_read`), so the two cannot come apart. After a change:

```sh
vein shaders "$PWD"
vein shaders "$PWD/example"
```

MIT licence.

## The workshop: `life.craft`

A package of its own, for tools and not for the running game: shapes and pictures made by code, in plain Blood. It needs
only Blood's own `image`.

    let m = life.craft.Shape {}
    m.lathe("planks", v(0.0, 0.0, 0.0), [(0.08, 0.0), (0.1, 0.05), (0.08, 0.18)], sides: 12)
    m.beam("iron", a, b, 0.02)
    m.merge(other, at, yaw: 0.4)

A `Shape` is a list of parts, one for each stuff. Boxes, beams, lathes, balls, limbs, rocks and cards are added to it;
What bends with bones is a `Form`: `life.craft.tube(rings, life.craft.Tube { cap: 0.5 })`, `egg` and `cloth` give its places and triangles, with how far
round and along each lies, so that the caller can say which bone holds it and what colour it has.
What is one closed body is carved: `life.craft.sculpted(clay, { p => (how_far, stuff) })` makes the skin of whatever solids are described, with its corners on
their edges and nothing hidden inside. `from_ball`, `from_egg`, `from_limb`, `from_box` and `from_outline` say how far a place is from a solid; `joined`,
`shared`, `without` and `shell` put them together; `openness` and `edged` tell where to paint it dark and where it is rubbed. `Way.through(keys)` looks
up what `along` works out. `fewer(…, room, rise)` then takes corners out until so many triangles are left.

`life.craft.dice([seed])` throws the same numbers for ever, so that a shape made again is the same shape.

Somebody seen up close is a `Figure`: pieces that are grids of places (`hooped`, `ring`, `spike`, `talon`, `grid`), each hung on bones and
painted by a `Coat` of your own. `figure.made(1000.0)` lays all pieces out on one picture, paints them with their hollows dark and their
worn edges bare, and gives corners, triangles and the picture. `grown_locks` and `grown_coat` grow the fur that a coat can look up.

A shape that is there already can be made into another. `skin.moved(places)` puts its corners elsewhere, to lean, stretch or twist it, and
turns the way each looks after its faces. `skin.met(from, way)` says where a line first meets it, so that a chimney can be set on a roof
or a lantern on a wall, and `skin.join(piece, at, yaw, size)` puts it there. `life.craft.covered(places, tris, 12)` measures how high it
stands square by square, for the `life.Outline` that fingers go by.

Pictures are painted point by point, as light, with a height for every point:

    let p = life.craft.Paint.each(1024, 7, { seed, u, v =>
        let c = life.craft.cloud(seed, u, v, 9, 9, 4)
        (c, life.craft.hue(0.4, 0.38, 0.35).mul(0.6 + 0.8 * c))
    })
    p.settled(1.0)                                  // hollows darker, worn edges paler
    picture.lay(p.shrunk(256), 0, 0, 1.0)     // height goes into the fourth number, around 128
    let bytes = picture.webp(WebpOptions { quality: 82.0, step: 12 })?

`cloud`, `chance` and `strewn` repeat over the square, so that what is made of them has no seam. `Picture.webp` writes colour the
lossy way, as small as the usual tools do at the same quality, and the fourth number exactly, in steps of `step`.

A shape that is baked can be photographed as it stands, in its own stuffs and with a sun that throws shadows, for a menu or a shop:
`baked.photo(stuffs, life.craft.PhotoOptions { side: 192 })`. What has no shape is cast in metal from a few strokes, which are text:
`life.craft.emblem("line 5 20,20 108,108\ngem 6 64,64", 0xc4a062, 128)`; `emblem.blood` tells all the strokes there are.

Signs, bars and spots that are meant to be flat are functions of the place, packed onto one picture: `page.piece(w, h, foot, { x, y =>
(colour, cover) })` tells where each came to lie, and `page.picture()` is the sheet. `life.craft.Face.read(font)` writes words on it.

What moves is told in keys, and `life.craft.along([(0.0, 0.1), (0.3, 0.9), (1.0, 0.1)], t)` goes through them without a stop at any and
never past one.

## Speed

What a step of bodies and a walk along a way cost is kept as a ledger in `bench/`: `bench/baseline.tsv` is the saved
run to compare against.

```sh
blood bench life.bench --compare bench/baseline.tsv
blood bench life.bench --save bench/baseline.tsv   # after a change you mean to keep
```
