# No more leopard print, and clouds that climb the ring

Lead rendering
Base deb40f1c460033d6783ff3c75be4772a9bd79e1d

## Scope

Branch terrain-generation. After driving the Dolomites the player still saw repeating patterns on the ground. Flying to the next spire they noticed that the clouds do not bend with the ring, and looking up that cloud cards spin as they pass overhead.

## Findings

- The visible repeat was dapple on meadows, one blob size with hard edges, everywhere. [The ground shader](../../game/world/showcase_terrain.gdshader) now mixes sizes from 2 to 300 m, and whole areas are plain or strongly mottled. Rock stains lie wider than tall, and single stones give way to large tones with distance. This covers the four landscapes, the corridor and both valleys.
- The clouds did follow the curve. From about 60 to 250 km they vanished into haze and blur, leaving a flat ceiling that stopped while the ring went on. The [high deck](../../game/world/performance_cloud_upper.gdshader) keeps its detail at a slant, both decks show through more haze than the ground, and [low clouds](../../game/world/sky_cached_billboards.gd) reach 300 km, was 125.
- The high deck repeated every 62 km. A slow field now pushes the pattern about. It still meets itself round the ring.
- A card facing the camera has no upright direction straight overhead. There [each card](../../game/world/performance_cloud_cards.gdshader) now keeps a direction of its own, and its upright picture fades out before it can turn.

## Evidence

Godot 4.5.1, Intel UHD, 1366x768, one full scene at a time, copied profile, player files unchanged.

- Ground against the original shader: no clear change along the Dolomites road, 1 to 3 ms more where rock fills the view.
- Clouds against the old ones: 1.3 ms more looking straight up. Looking along the ring, 0.3 ms in one run.
- Six pictures of the same clouds, the camera sliding 600 m beneath them: cards keep their direction.
- Cloud orientation, cache, depth, weather, ring lighting, region, corridor and game menu checks pass.

## Status

- Implemented — All of the above.
- Tested — As above.
- Visual — Still pictures from the road, the flight to the next spire, straight up and the four landscapes. Not judged in motion.
- Player approval — Pending.

## Next

Play it. Ground at the next spire is still the blurred distant picture. Rollback: revert this commit.

## Departments

- rendering | checked | Ground patterns and both cloud decks.
- environment | checked | Same meadow colours, softer dapple.
- world | checked | Briefing only.
- ui | checked | Briefing text only.
