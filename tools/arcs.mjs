// Cuts the half circle's three drawings out of the sheets Lightsworn's tools/arcs.mjs draws, and mirrors them.
//
//   node tools/arcs.mjs <Lightsworn's folder>        (needs ImageMagick 7's `magick` on the PATH)

import { execFileSync } from "node:child_process";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";

const [lightsworn] = process.argv.slice(2);
if (!lightsworn) throw new Error("give Lightsworn's folder");
const art = join(dirname(fileURLToPath(import.meta.url)), "..", "Art");
const CELL = 128;
// The sheet and the column of each.
const PARTS = { fill: ["tracker-arcs-calm", 0], back: ["tracker-arcs-calm", 7], rim: ["tracker-arcs-fill-calm", 0] };

for (const [part, [sheet, column]] of Object.entries(PARTS)) {
    for (const side of ["right", "left"]) {
        execFileSync("magick", [
            join(lightsworn, "Art", `${sheet}.tga`), "-crop", `${CELL}x512+${column * CELL}+0`, "+repage",
            ...(side === "left" ? ["-flop"] : []), "-type", "TrueColorAlpha", "-depth", "8",
            "-compress", "RLE", join(art, `arc-${part}-${side}.tga`),
        ]);
    }
}
