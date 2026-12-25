// Paints the bar textures with Z-Image Turbo on this computer, and makes what the addon shows from them.
//
//   node tools/textures.mjs <folder of sd-cli and its models> [--seed=1] [name ...]    paint into tools/textures/
//   node tools/textures.mjs --bend                                                     those into Art/
//
// tools/textures/README.md says where that folder comes from. Needs ImageMagick 7's `magick` on the PATH.

import { execFileSync } from "node:child_process";
import { readdirSync, rmSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";

const TEXTURES = {
    Bubble: "a smooth glassy soap-bubble membrane of holy light, soft flowing sheen, a few broad glowing curves",
    Frost: "large clear facets of cracked glacier ice, white frosted edges",
    Ember: "broad tongues of flame streaming sideways, soft bright cores",
    Void: "slow heavy smoke in large curling whirls, bright wisps against dark hollows",
    Rune: "thick even bands of flowing arcane energy with a few large glowing rune-like strokes",
    Stone: "rough hewn rock wall of large chiselled blocks with bevelled edges and clear cracks between them",
};

const tools = dirname(fileURLToPath(import.meta.url));
const paintings = join(tools, "textures");
const args = process.argv.slice(2);

if (args.includes("--bend")) {
    // Grey and light, so that the bar's own colour goes over it; the middle of the height, where it is even.
    for (const file of readdirSync(paintings).filter((name) => name.endsWith(".webp"))) {
        const name = file.replace(".webp", "");
        execFileSync("magick", [
            join(paintings, file), "-gravity", "center", "-crop", "1024x300+0+0", "+repage",
            "-colorspace", "Gray", "-contrast-stretch", "2%x2%", "+level", "45%,100%",
            "-resize", "256x32!", "-unsharp", "0x0.8", "-colorspace", "sRGB", "-type", "TrueColor",
            "-depth", "8", "-compress", "none", join(tools, "..", "Art", `${name}.tga`),
        ]);
    }
} else {
    const seed = args.find((arg) => arg.startsWith("--seed="))?.split("=")[1] ?? "1";
    const [home, ...names] = args.filter((arg) => !arg.startsWith("--"));
    if (!home) throw new Error("give the folder of sd-cli and its models, or --bend");
    for (const name of names.length ? names : Object.keys(TEXTURES)) {
        const painting = join(paintings, `${name}.png`);
        execFileSync(join(home, "bin", "sd-cli.exe"), [
            "--diffusion-model", join(home, "models", "z_image_turbo-Q4_K.gguf"),
            "--llm", join(home, "models", "Qwen3-4B-Q4_K_M.gguf"),
            "--vae", join(home, "models", "ae.safetensors"),
            "--cfg-scale", "1", "--steps", "8", "-W", "1024", "-H", "512",
            "--diffusion-fa", "--offload-to-cpu", "--circularx", "--seed", seed,
            "-p", `Abstract full-frame painted material texture in silver grey and white: ${TEXTURES[name]}. The material ` +
                "fills the whole image from edge to edge and flows horizontally from left to right. Hand-painted fantasy " +
                "game art, a few large bold shapes, clear contrast between light and mid grey, monochrome, evenly lit " +
                "from left to right. Flat, abstract, a pure surface pattern.",
            "-o", painting,
        ], { stdio: "ignore" });
        execFileSync("magick", [painting, "-strip", "-quality", "92", join(paintings, `${name}.webp`)]);
        rmSync(painting);
        console.log(name);
    }
}
