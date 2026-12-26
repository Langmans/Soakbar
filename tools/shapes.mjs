// Draws docs/shapes.png: the half circle and the bar after the addon's own measures, in the looks it starts out with.
//
//   node tools/shapes.mjs <a folder with the game's icons>        (needs ImageMagick 7's `magick` on the PATH)

import { execFileSync } from "node:child_process";
import { mkdtempSync, rmSync } from "node:fs";
import { tmpdir } from "node:os";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";

const [icons] = process.argv.slice(2);
if (!icons) throw new Error("give a folder with the game's icons");
const root = join(dirname(fileURLToPath(import.meta.url)), "..");
const work = mkdtempSync(join(tmpdir(), "shapes-"));
const temp = (name) => join(work, `${name}.png`);
const art = (name) => join(root, "Art", `${name}.tga`);
const magick = (...args) => execFileSync("magick", args.map(String));

const SCALE = 2; // drawn twice as large as in the game, then made smaller
const RADIUS = 185 * SCALE; // the default of Core/Addon.lua
const BOX = { left: 0.55, right: 1.15, half: 0.9 }; // these and the reaches as in Core/Arc.lua
const FILL_REACH = 0.744, RIM_REACH = 0.752;
const INSET = { x: 0.07, y: 0.11 };
const WIDTH = 360, ROW = 40, BAR = 32, STEP = 48;
const MIDDLE = { x: 300, y: 370 }; // of the character
const SHIELDS = [
    { name: "Power Word: Shield", icon: "Spell_Holy_PowerWordShield", texture: "Bubble", color: "#ffe699", left: 0.6, time: 18 },
    { name: "Ice Barrier", icon: "Spell_Ice_Lament", texture: "Frost", color: "#80ccff", left: 0.75, time: 41 },
];
const AMOUNT = "1240", LEVEL = 0.68, TIME = 0.42; // what is on the bar, and how full it and the line are

/** A texture in a colour, as wide as `share` of the bar shows. */
function strip(name, { texture, color }, width, height, share) {
    magick(art(texture), "+level-colors", `black,${color}`, "-resize", `${width}x${height}!`, "-crop", `${Math.round(width * share)}x${height}+0+0`, "+repage", temp(name));
    return temp(name);
}

/** The half circle to the right of the character. */
function arc({ texture, color }) {
    const width = Math.round((BOX.right - BOX.left) * RADIUS), height = Math.round(2 * BOX.half * RADIUS), size = `${width}x${height}`;
    /** The outline of a part, as far up as `share` of its reach. */
    const shape = (part, reach, share) => {
        const low = height / 2 + reach * RADIUS;
        magick("-size", size, "xc:black", "-fill", "white", "-draw", `rectangle 0,${low - 2 * reach * RADIUS * share} ${width},${low}`, temp("level"));
        magick(art(`arc-${part}-right`), "-alpha", "extract", "-resize", `${size}!`, temp("level"), "-compose", "Multiply", "-composite", temp(part));
        return temp(part);
    };
    const cut = (source, mask, to) => {
        magick(...source, mask, "-alpha", "off", "-compose", "CopyOpacity", "-composite", "-type", "TrueColorAlpha", `PNG32:${temp(to)}`);
        return temp(to);
    };
    magick(art("arc-back-right"), "-alpha", "extract", "-resize", `${size}!`, "-evaluate", "multiply", 0.6, temp("back"));
    const back = cut(["-size", size, "xc:black"], temp("back"), "cutBack");
    const paint = [art(texture), "-rotate", -90, "-flop", "-resize", `${size}!`, "+level-colors", `black,${color}`];
    const fill = cut(paint, shape("fill", FILL_REACH, LEVEL), "cutFill");
    const rim = cut(["-size", size, "xc:white"], shape("rim", RIM_REACH, TIME), "cutRim");
    return [back, fill, rim].flatMap((layer) => image(layer, MIDDLE.x + BOX.left * RADIUS, MIDDLE.y - height / 2));
}

const image = (file, x, y) => [file, "-geometry", `+${Math.round(x)}+${Math.round(y)}`, "-composite"];
const box = (x, y, height) => ["-fill", "#141414", "-stroke", "black", "-strokewidth", 1, "-draw", `rectangle ${x},${y} ${x + WIDTH},${y + height}`];

/** White with a black outline, the addon's default. */
function text(x, y, size, content) {
    const at = ["-annotate", `+${Math.round(x)}+${Math.round(y)}`, content];
    return ["-pointsize", size, "-fill", "black", "-stroke", "black", "-strokewidth", 4, ...at, "-fill", "white", "-stroke", "none", ...at];
}

const rows = (x, top) =>
    SHIELDS.flatMap(({ name, time }, index) => {
        const y = Math.round(top) + index * STEP;
        return [
            ...box(x, y, ROW),
            ...image(temp(`icon${index}`), x + 2, y + 2),
            ...image(temp(`row${index}`), x + ROW, y + 2),
            ...text(x + ROW + 10, y + 29, 24, name),
            ...text(x + WIDTH - 38, y + 29, 24, time),
        ];
    });

SHIELDS.forEach((shield, index) => {
    strip(`row${index}`, shield, WIDTH - ROW - 1, ROW - 3, shield.left);
    // Without the edge the game's icons have.
    magick(join(icons, `${shield.icon}.tga`), "-gravity", "center", "-crop", "86%x86%+0+0", "+repage", "-resize", "36x36!", temp(`icon${index}`));
});
const bar = strip("bar", SHIELDS[0], WIDTH - 1, BAR - 1, LEVEL);
const inner = Math.round(MIDDLE.x + (BOX.left + INSET.x) * RADIUS);
const BESIDE = { x: 760, y: 420 }; // the straight bar

magick(
    "-size", "1240x960", "gradient:#4b5a4a-#2c3329", "-font", "Arial",
    ...arc(SHIELDS[0]),
    "-fill", "#ffffff30", "-draw", `roundrectangle ${MIDDLE.x - 45},${MIDDLE.y - 110} ${MIDDLE.x + 45},${MIDDLE.y + 130} 40,40`,
    ...text(inner, MIDDLE.y - (BOX.half - INSET.y) * RADIUS - 8, 26, AMOUNT),
    ...rows(inner, MIDDLE.y + (BOX.half - INSET.y) * RADIUS + 8),
    ...box(BESIDE.x, BESIDE.y, BAR), ...image(bar, BESIDE.x + 1, BESIDE.y + 1),
    ...text(BESIDE.x + 152, BESIDE.y + 26, 26, AMOUNT),
    ...rows(BESIDE.x, BESIDE.y + 40),
    "-resize", "60%", "-strip", join(root, "docs", "shapes.png"),
);
rmSync(work, { recursive: true });
