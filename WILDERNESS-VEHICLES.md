# Wilderness vehicles / 2026-11-01

Restart Wilderness Demo, open **F1 → Actors + patrol routes**, and choose
**Mongoose**, **Ghost**, **Scorpion** or **Plane**. Aim at loaded ground and click to place.
Ctrl+S saves the actor layout. F1 returns to play; approach a vehicle and press E
to enter. Slow below 3 m/s before pressing E to exit.

| Vehicle | Role | Behaviour |
| --- | --- | --- |
| Mongoose | Light unarmed quad | Four working suspension corners, steering, brakes and reverse. |
| Ghost | Hovercraft | Four lift probes follow terrain; twin plasma fire. |
| Scorpion | Heavy tank | Four track pods, eight suspension contacts, rolling wheels and an aimed cannon. |
| Plane | Strike plane | Flies towards where you look; two forward guns; lands on any ground. |

WASD drives; Space brakes. C changes between chase and driver view. Hold RMB to
look, Home centres look, and F5 opens the current vehicle's setup. Ghost and
Scorpion use LMB or controller RB to fire. The Scorpion turret follows look;
the Ghost weapons face forward. Controller driving uses the existing mapping.
The actor Behavior tab offers Parked / drivable and Patrol / drivable for each
type; routes, copying, moving, undo and save/reload use the existing actor tools.

## Plane

Added on 26 December 2026 on the `terrain-generation` branch. **Esc → Play → Fly
over the new land** starts in the air above the end of Cork. **Take off from
here** starts above your current position.

| Action | Keyboard and mouse | Controller |
| --- | --- | --- |
| Aim the flight | Mouse | Right stick |
| Throttle up / down | W / S | RT / LT |
| Bank | A / D | Left stick |
| Boost | Shift | LB |
| Air brake | Space | B |
| Guns | LMB | RB |

C changes view, R puts the plane back in level flight above the ground, and E
gets out once landed. To land, use about a third throttle, come in shallow and
cut the throttle at the ground. F5 sets speed, boost and turning, saved in
`wilderness_plane_tuning.cfg`. The plane does not wait for terrain tiles: it
uses the height map where no solid ground has loaded. Placing one from F1 has
not been tried in the game.

## Shared behaviour

These original procedural counterparts share the Warthog's olive paint, dark
rubber, steel finishes and angular forms. The Ghost uses muted purple armour
and cyan energy details. Geometry remains reproducible in
`wilderness_vehicle_models.gd`; no new external model downloads are required.

Each new type stores tuning separately in `wilderness_mongoose_tuning.cfg`,
`wilderness_ghost_tuning.cfg` or `wilderness_scorpion_tuning.cfg` in the project
user-data folder. Warthog and existing tank profiles keep their original files.
The actor layout still uses schema 1, preserving existing kinds and saves.

Vehicle physics follows ring gravity, suspends safely without loaded terrain,
and preserves occupied vehicles during actor streaming. Ghost lift uses four
ray probes; its weapons respect both nearby physics and authored construction.
Scorpion cannon traces begin at the breech to respect walls crossing the barrel.
The chassis and track pods have collision; rotating turret detail uses the
vehicle's main body collision envelope.

Validation includes flat and rotated-ring acceleration, braking, reverse,
steering, hover clearance, streaming freeze/resume, weapons and cooldowns,
procedural model pivots/materials, actor persistence and the rendered Wilderness
editor → enter → drive → exit workflow. Full-scene tests override all four world
saves plus `--vehicle-tuning-dir=<isolated folder>` so camera/setup checks do not
write the player's tuning files.
