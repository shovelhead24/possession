# Friendly soldiers and a larger Warthog

Lead intelligence
Base db3b68d324e01ec78f1e3bfe171c8c313546fe61

## Scope

Branch terrain-generation, not merged. After trying the [gunner seat](2026-12-24-warthog-gun.md) the player asked for a soldier who drives while they shoot, soldiers who take and leave seats, a horn that calls them, E to eject them, correctly scaled figures, visible and lit gun rounds, no white pointer, and a check for clipping in first person. They then asked whether the Warthog was the wrong size.

## Findings

- The Warthog is now 5.4 m long, was 4.8. Soldiers are 1.75 m. Pictures compared 4.8, 5.4 and 6.0 m. At 4.8 the gunner stood from the waist up above the gun. Seats, gun, collision and balance point scale with it. Springs, weight, power and the player's tuning file do not.
- Up to three soldiers follow the player and shoot. X or L3 is the horn: they fill the free seats.
- On the gun, a soldier drives. He circles enemies, waits without them, goes where the player looks when given a movement key, and holds still on Space. E makes him stop and then lets the player out.
- E beside an occupied seat gets that soldier out. A second press gets in.
- Enemies attack soldiers and the vehicles they hold. A fallen soldier is replaced after 25 s, out of view. The player's shots pass through them.
- The first-person clipping came from the main camera's near limit of 0.5 m. It cut away the steering wheel and cab frame. It is now 0.2 m unless the view reaches the far side of the ring overhead, which needs 0.5 m to draw. The weapon picture also gained 6 spare pixels each side, so swaying cannot uncover its edge.
- The pointer is hidden whenever there is nothing to point at.

## Evidence

Godot 4.5.1, i5-10210U, Intel UHD, 1366x768, one full scene at a time, copied profile, player files unchanged.

- check_friendly_soldiers.gd passes, new: horn, seats filled in under a second from close by, seat swaps, a soldier on the gun hitting an enemy, 12 s of driving under fire, orders, stopping at 19 km/h to let the player out, eject from each seat, pointer, and the gun camera staying with the vehicle.
- In one 12 s run the driver got 66 m away, reached 42 km/h and did not tip.
- Slowest wait while driving and firing, one per run: 46, 44, 50 and 47 ms. The gun alone: 66 and 71 ms, against 38 to 45 ms in the previous handover. The cause was not investigated.
- check_warthog_gun.gd passes with friendly soldiers set to none.
- These also pass: check_game_menu, check_menu_scroll, check_headlights, check_warthog_setups, check_rebuild_controller, check_rebuild_weapons, check_weapon_aim, check_tree_on_foot, check_rebuild_aliens, check_rebuild_tank, check_performance_tank, check_impact_sliders, check_rocket_blasts, check_bolt_lights and check_camera_forest_recovery.
- Handling at 5.4 m was not compared with 4.8 m by measurement.

## Status

- Implemented — Everything in scope.
- Tested — The checks above. Not tested: a physical controller, sound by ear, long drives, steep or wooded ground with the soldier driving.
- Visual — Crew from the side and back, cab, gun view, all six weapons, tracers on the ground.
- Player approval — Pending.

Limits:

- The Warthog still cannot be destroyed.
- The T. rex ignores friendly soldiers.
- With the view tilted far up in the cab, the 0.5 m limit returns and can cut the frame nearest the eye.

## Next

The player's verdict on the driver and the new Warthog size, then agree on enemy vehicles. Rollback: revert this commit.

## Departments

- architecture | checked | Decision recorded, status and controller guide updated.
- art | checked | Soldier body and poses, from an existing model.
- combat | updated | Travelling gun rounds. Enemy shots hurt soldiers.
- intelligence | updated | Friendly soldiers, the driver, and enemies that target them.
- operations | checked | The gully fight brings the soldiers and starts with a driver.
- physics | checked | Warthog collision and balance point scaled. Tuning values unchanged.
- qa | checked | One new check, and the gun check runs without soldiers.
- rendering | checked | Gun rounds use the plasma bolts' ground light.
- ui | checked | Menu choice, prompts, horn, pointer, briefing.
