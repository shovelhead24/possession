# Physics and vehicles

Rigid bodies, suspension, steering, traction, impact response and reliable vehicle occupancy.

## Current evidence

Wheeled, tracked and hover vehicles have different support and tuning requirements. The vehicle menu can persist tuning separately for each type. Keep tuning isolated during tests.

**Read first** — [wishbone_vehicle](../../game/world/wishbone_vehicle.gd) · [tyre_dynamics](../../game/world/tyre_dynamics.gd) · [terrain_drive_vehicle](../../game/world/terrain_drive_vehicle.gd) · [wilderness_hover_vehicle](../../game/world/wilderness_hover_vehicle.gd) · [wilderness_scorpion](../../game/world/wilderness_scorpion.gd) · [vehicle_audio](../../game/world/vehicle_audio.gd)

[Background and prior work](../../WILDERNESS-VEHICLES.md)

## Interfaces

World publishes collision readiness. Combat handles weapon consequences. Characters own rider poses. UI owns controls and feedback. Operations retains occupied actors.

## Maintenance

The Warthog has two rides in [vehicle_menu](../../game/world/vehicle_menu.gd): the original light one and a heavy one, with three slots for the player's own setups. Engine, brake and tyre forces scale with weight through `reference_mass`. Old tuning files load unchanged. Compare setups with [measure_ride](../../game/benchmarks/measure_ride.gd) over several lines each, because one run on rough slopes is mostly chance.

[vehicle_headlights](../../game/world/vehicle_headlights.gd) gives each Warthog two shadowless beams from the lamps on its model. They come on by themselves in the dark for the car being driven, and H overrides that until the next dusk or dawn.

Placed vehicles can follow a route without a visible driver, through [actor_world](../../game/world/actor_world.gd). Enemy crews are planned next, and vehicle weapons still accept only the player. [Enemy work handoff](../handovers/2026-12-23-enemy-work-handoff.md)

Keep suspension, tyre contact and support measurements tied to a vehicle and its tuning. Record speed, direction, ground readiness and contact loss on the same timeline. Compare the original settings after every test involving copied tuning.

[Resume and record work](../engineering/departments.md) · `python -B tools/departments.py start physics`

## Next acceptance check

Check braking, steering and exit on rotated ground. Cross a seam at speed and after a crater. Record loss of support, body speed, contact normals and any freeze or unexpected impulse.

**Candidate scripts** — [check_wilderness_vehicle_physics](../../game/benchmarks/check_wilderness_vehicle_physics.gd) · [check_wilderness_vehicles](../../game/benchmarks/check_wilderness_vehicles.gd) · [check_wilderness_tree_exit](../../game/benchmarks/check_wilderness_tree_exit.gd)

Inspect the target scene and side effects before running. [Test isolation](../engineering/validation.md) · [Ownership index](README.md)
