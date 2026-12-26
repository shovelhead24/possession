# Real rock bumps, varied mountain shades, clouds part round the spires

Lead rendering
Base ba25921b408c0b0db90109e00041ddcedb416af3

## Scope

Branch terrain-generation. The player asked for bump textures on the ground's rock, for less even shades and proportions of white, grey and dark on the mountains (slight, they thought), and for clouds that do not pass through the spires.

## Findings

- The rock colour picture came with its own bump and roughness pictures, unused. They are packed into [one picture](../../game/assets/terrain/rock/bump-and-roughness.png), red and green slope, blue roughness, and read at 4 m near the player and 53 to 71 m on walls out to 1800 m by [the ground shader](../../game/world/showcase_terrain.gdshader).
- Close rock already had dark dashes and smears. Slopes were differences between neighbouring pixels, and the coordinates bend in half-metre steps. Bumps now come straight from the picture's slope with unbent coordinates.
- Rock shade ran evenly between two colours everywhere. Whole faces now lean paler or darker, some streaked and some nearly plain, slightly warmer or cooler. Same palette.
- [The low cloud cards](../../game/world/performance_cloud_cards.gdshader) go round each tower and close behind it. A card keeps its own side, so none jumps. Its centre stays at least the tower's half width plus .45 of the card away. The high deck, at 6000 m, is above every tower.
- The corridor and the regions build their ground from the same shader by replacing text, so a reused name turns mountains white. [A new check](../../game/benchmarks/check_ground_shaders.gd) compiles all six versions in seconds. It needs a window.

## Evidence

Godot 4.5.1, Intel UHD, 1366x768, one full scene at a time, copied profile, player files unchanged. Bumps on against off: 0.3 to 2.9 ms in wide views (of 21 to 33), 3.5 to 4.3 ms where a rock wall fills the screen (of 23 to 27). Ground shader, both valleys, corridor, tower site, cloud, billboard, weather, grass support and menu checks pass.

## Status

- Implemented — All of the above.
- Tested — As above.
- Visual — Still pictures only: the player's mountain, close rock, and four cloud times at the spire. Cloud motion was not watched.
- Player approval — Pending.

## Next

Play it. If rock is too costly, lower the reach of the wall bumps (1800 m) first. Rollback: revert this commit.

## Departments

- rendering | checked | Bumps, shades and clouds.
- world | checked | Towers tell the clouds where they stand.
- environment | checked | Shared ground materials get the bump picture.
- art | checked | Packed bump picture from the existing rock set.
- qa | checked | Compile check for every ground version.
- ui | checked | Briefing text only.
- tools | checked | No tool changed; new benchmark script only.
