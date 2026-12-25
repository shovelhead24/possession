# The player's haze height is the default

Lead rendering
Base ca6d0aacdd0195eaea6d786d63959e0a2f90bc34

## Scope

Branch terrain-generation, not merged. The player tuned the haze from [one haze](2026-12-25-one-haze.md) in play and asked for their setting to become the default.

## Findings

- They left the height at 9,300 m, up from 1,000 m. Amount 1 and far side 0 were unchanged.
- At this height the far side of the ring is fainter in every weather: pale in Clear, barely there in Scattered, gone in Overcast. Per-weather visibility may need another look.
- In that session the game closed cleanly after 32 minutes of play, at 37 FPS on average while moving. It held about 4.3 GB throughout without growing. The earlier crash in mid-play did not return and is still unexplained.

## Evidence

- check_game_menu passes with the new default, on a copied profile, player files unchanged.
- Clear, Scattered, Overcast and sunset pictured from fixed views at the new height. A first set was thrown away: the test folder still held slider values from an earlier test. The picture scripts now start from the defaults.

## Status

- Implemented — Default height 9,300 m in sky_comparison.gd.
- Tested — As above.
- Visual — Still pictures.
- Player approval — Height chosen by the player. Other weathers pending.

## Next

Reduce the memory the game holds. Rollback: revert this commit.

## Departments

- rendering | checked | Default number and decision only.
- environment | checked | Weather visibilities unchanged.
- ui | checked | Same sliders, new starting value.
- architecture | checked | Decision updated with the number, no boundary changed.
- tools | checked | One default in shared review code.
