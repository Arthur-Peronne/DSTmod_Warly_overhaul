# Alternative Warly

<img src="workshop/alternative_warly_workshop.png" alt="Alternative Warly" width="260" align="right">

A gameplay mod for the multiplayer survival game [Don't Starve Together](https://store.steampowered.com/app/322330/Dont_Starve_Together/). It redesigns Warly, the chef character, to make him more varied, more accessible, and more viable in solo play.

**Status:** feature-complete, in final playtesting before its public release on the Steam Workshop.

## What it does

- **New food memory:** Warly gets less from the last dishes he ate, which are displayed live on screen.
- **15 special dishes**, new or rebalanced, replace the original spice system.
- **Cooking experience:** the more Warly cooks a dish, the better his chances of getting extra portions.
- **Configurable:** difficulty, bonuses and display can be adjusted from the game menu.

## From idea to product

1. **Design:** identify what makes the original character frustrating, then write the specifications.
2. **Development:** about 1,800 lines of Lua, plus Python tools that generate the game's texture and animation files.
3. **Testing:** in-game tests, code review, and simulations of the cooking recipes.
4. **Delivery:** user documentation, visuals, and Steam Workshop page.

The mod extends the game without modifying its original files, and synchronizes its data between server and players.

## Documentation

- [Cooking book](documentation/cooking_book.png): the 15 dishes at a glance
- [Full documentation](documentation/exhaustive_documentation.pdf): every change and option

## Repository

| Path | Content |
|---|---|
| `modinfo.lua`, `modmain.lua` | Mod options and entry point |
| `main/` | Game changes by topic: character, items, display, dish duplication, dishes, texts |
| `scripts/` | New components, dish and effect objects, and configuration |
| `tools/` | Python tools for textures and animations |
| `documentation/` | User documentation |
| `ai_agent/` | Specifications, technical notes, and task list (in French) |

## Credits

- **Concept design and documentation:** Arthur P.
- **Coding:** Claude Code (Anthropic) and Arthur P.
- **Visuals:** Klei Entertainment and Claude Code (Anthropic)

Unofficial fan project, not affiliated with Klei Entertainment.
