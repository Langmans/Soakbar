# The bar textures

Painted with [Z-Image Turbo](https://huggingface.co/Tongyi-MAI/Z-Image-Turbo) (Apache 2.0) through
[stable-diffusion.cpp](https://github.com/leejet/stable-diffusion.cpp); no art from the game or from another addon went
in. The prompts are in [`../textures.mjs`](../textures.mjs), and
[Lightsworn's `tools/materials/`](https://github.com/Langmans/Lightsworn/tree/main/tools/materials) says what the folder
with the model holds.

```
node tools/textures.mjs <that folder>                  all of them
node tools/textures.mjs <that folder> --seed=2 Stone   another try at one
node tools/textures.mjs --bend                         into Art/, 256 by 32, grey and light
```

The half circle's drawings come from Lightsworn's, cut out by `tools/arcs.mjs`.

A new one also needs its name in `Core/Style.lua`. The left and right edges match, painted that way (`--circularx`).
