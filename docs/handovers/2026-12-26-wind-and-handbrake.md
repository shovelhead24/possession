# Clouds flow round the mountains, and the Warthog holds itself

Lead rendering
Base 677a01b78117e2f7dceb4c6ed136c08fe219eabe

## Scope

Branch terrain-generation. The player liked clouds parting round the spires, asked for the same round mountains, and for an automatic handbrake when the Warthog has nearly stopped.

## Findings

- Mountains reach 1700 to 2170 m and low clouds sit at 850 to 1550 m. [A bake](../../tools/terrain-lab/cloud_flow.py) solves steady wind round all high ground, from heights written by [a dump script](../../game/benchmarks/dump_cloud_heights.gd). Clouds over ground above 1000 m fall from 1.80 to 0.11 per cent.
- [The cloud shader](../../game/world/performance_cloud_cards.gdshader) looks up how far each cloud's line is pushed aside, and lifts it over lower ground. The Dolomites tower is in the same map; the other three keep last change's rule.
- The map covers the four landscapes, the corridor, the Tatra valley and the Dolomites. Rerun both scripts after any mountain is baked again. Digging does not change it.
- The tyre model only resists sliding, so a fully braked car crept down any slope. [The Warthog](../../game/world/wishbone_vehicle.gd) now holds one spot once below 1.2 m/s with no throttle, with no more force than the tyres' grip. This also ends the parked Warthog sliding near the Tatra track.

## Evidence

Godot 4.5.1, Intel UHD, 1366x768, one full scene at a time, copied profile, player files unchanged. Three cloud views at three times, map on against off: no measurable cost. [The new brake check](../../game/benchmarks/check_auto_handbrake.gd) passes: parked, driven, released, knocked, coasting. The real Warthog moved 0.000 m in 4 s on a 22 degree slope in the Dolomites; dropped on 38 and 58 degrees it slid. Gun seat (32 of 32), setup, vehicle physics, cloud, billboard and tower checks pass. check_drive_ring_vehicle reports that the old driving scene has no daylight for the headlights; not from this change and not fixed.

## Status

- Implemented — All of the above.
- Tested — As above.
- Visual — Still pictures only; cloud motion was not watched.
- Player approval — Pending.

## Next

Play it. Rollback: revert this commit.

## Departments

- rendering | checked | Wind map for the low clouds.
- world | checked | Towers pass the map on.
- physics | checked | Automatic hold.
- tools | checked | New cloud flow bake.
- art | checked | One generated data file, no pictures.
- qa | checked | New brake check.
- ui | checked | Briefing text only.
- environment | checked | Clouds only; trees and ground untouched.
