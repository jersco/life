# Life

Paints a land seen from above, with its light, crowds, fire and weather, in Blood, for any game on [Vein](https://github.com/jersco/vein) or Blood's `ui`. It knows nothing of a particular game.

- [README.md](README.md) says what each part does and how to use it. Change it with the code.
- `example/`, `siege/`, `ways/` and `wilds/` are small worlds that show and test one part each.

```sh
../vein/vein check          # mistakes, in seconds
blood lint life             # none of its warnings may be left
blood test --release life   # the tests
../vein/vein dev web        # an example in a browser
```

## What must stay true

- **What a shader is given is declared once, in Blood** (`numbers.blood`, `records.blood`), and its WGSL is made from that. Never write such a struct in WGSL by hand, never fill numbers by position.
- **Nothing is made anew for a picture that did not change.** Time runs in the shader; the app hands over a world only when something begins or ends.
- **Every painter gives the same picture:** Metal, WebGPU, WebGL2 and Vulkan. An addition works on all, or says where it does not.
- Measure before making anything faster, and say the number in the commit.
- `priv` for what one file uses, `pub` with a doc comment for what a game may.
