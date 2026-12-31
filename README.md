# Soakbar

[![CI](https://github.com/Langmans/Soakbar/actions/workflows/ci.yml/badge.svg)](https://github.com/Langmans/Soakbar/actions/workflows/ci.yml)
![Coverage](https://img.shields.io/badge/coverage-100%25-brightgreen)
![WoW Forever](https://img.shields.io/badge/WoW-Forever%20(16001)-c79c6e)
[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](LICENSE)

How much your absorb shields still take, and how long they last. In combat too.

> [!NOTE]
> **Inspiration:** Wardglow, which draws your shield as arcs. I wanted to see how long a shield lasts too, and to
> pick the shape, the texture and the font myself.

![The half circle and the bar, each with two shields under it](docs/shapes.png)

*Drawn after the addon's own measures, not a screenshot. The six textures, in different colours:*

![Six bar textures in different colours](docs/textures.png)

- **The bar:** what all shields on you take together, yours and those of others, as an amount and as a share of your
  health. Full at 30% to begin with. Without a shield there is no bar, nor below 2%: the little shields of Seal of Fury
  would have it blink all the time.
- **The rows:** one for every shield on you, with its icon, its name and the seconds it still lasts. Or the icons alone.
- **Or a half circle:** left or right of your character, in the shape of Lightwork's Combat Tracker and round it. Its
  fill is what your shields take, the light line along its edge the time of the one that runs out first.
- **Each shield its own look:** ice for Ice Barrier, embers for Fire Ward, shadow for Shadow Ward, on its row and on the bar
  while you have it. With several on you the bar looks like the one highest in the list. Choose the texture and the colour per
  shield, or one for all.
- **The rest of the look:** ElvUI's own when you have it, plain otherwise, and a switch that leaves these shields out of
  ElvUI's aura bars. Textures and font from LibSharedMedia, and six painted textures of its own that other addons can use as
  well. They are grey: the colour you choose goes over them.
- **It lives:** the texture flows, with a light over it that suits it: embers glow, runes flicker, bubbles shimmer. The
  light flares up when a shield takes a hit, the bar glides to its new amount, and a new shield's row comes in with an
  animation of your choice. Each can be off. The game plays all of it by itself, so it costs next to nothing.
- **Your party:** an option, off at first. On the party frames of ElvUI, EllesmereUI or the game: the shield that runs out
  first, with its time, and what the member's shields still take together as a number. The absorb bar those frames may
  have shows neither. Left, right or in the middle, as far away as you want.

  ![Party frames with the icon and the amount on the left, in the middle and on the right](docs/party.svg)

- **The place:** with what you move the rest with: ElvUI's movers, EllesmereUI's Unlock Mode, BlizzMove, or the
  game's Edit Mode for each of its layouts. With an example to look at. It starts below your
  character, and below the rings of [Lightwork](https://github.com/Langmans/Lightwork)'s Combat Tracker.

## Options

![The options of Soakbar: Show an example; Shape; Width; Height; Full at % of health; Show above % of health; Each shield its own texture and colour; Amount; Seconds per shield; Font; Text size; and more](docs/options.svg)

![The page Shields: per shield whether it has a row, its texture and its colour](docs/options-shields.svg)

## The shields it knows

| From | |
|---|---|
| Priest | Power Word: Shield, Divine Aegis, Contingency Plan |
| Paladin | Seal of Fury, Templar's Bulwark |
| Mage | Ice Barrier, Mana Shield, Fire Ward, Frost Ward |
| Warlock | the Voidwalker's Sacrifice, Shadow Ward, the spellstones |
| Everyone | the protection potions, and what items and set bonuses give |

You choose which of them get a row; Seal of Fury's is off at first.

## What the game doesn't allow

- **An amount per shield:** in combat the game hides from addons which buffs you have. It draws the rows itself, and
  gives the bar only the total. With one shield on you that is its own amount.
- **Mana Shield** may not be part of that total. It does have its row.
- **Shields on somebody else** are shown for your party only.

| Command | |
|---|---|
| `/soak test` | shows an example, or stops it |
| `/soak options` | the options |

## Development

- `tools/shapes.mjs` draws the picture at the top of this page, with the game's icons.
- `tools/textures.mjs` painted the textures, on a computer at home: see
  [`tools/textures/`](tools/textures/README.md).
- `.lua\bin\lua.exe tests\check.lua`: StyLua, WoW Lua LS (type coverage must be 100%), then the
  specs with line coverage (must be 100%). `test --filter=x` for a partial run, `format` to
  format, `libs` to fetch `Libs\` from the `.pkgmeta` externals. Without `.lua\` yet, run
  `tests\setup-lua.ps1`.
- Every name the game sees is made from the folder name (`Addon.NAME`, `Addon.Global`);
  `tests/names_spec.lua` loads the addon as "Tester" to prove it.
- In a copy straight from the repository, General → Development switches on screenshots of
  the moments the in-game checks look at (`Core/Dev.lua`).

## License

MIT. The libraries it brings keep [their own](https://github.com/Langmans/Soakbar/blob/main/Licenses/README.md).
