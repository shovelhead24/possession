# Enemy Ghosts and vehicles that can be destroyed

Lead combat
Base 38b9e65c546ca96fe7524929b08e83d378fe4c04

## Scope

Branch terrain-generation, not merged. The player asked for enemy vehicles. They chose a Ghost first, beaten by shooting the rider off or by destroying it, and chose that their own vehicles can be destroyed. They also reported that leaving the gun threw the Warthog across the map, that the driver's hands were skewed, and asked for hands on the wheel in first person.

## Findings

- Leaving a vehicle: the player's body was moved from where it last stood, through the Warthog, and the physics engine treated that as a shove. It launched the Warthog to 28 m/s and 31 m. The body now jumps instead of sweeping.
- Skewed hands: the arms were posed before the driver was put in the seat.
- A normal reptile on a Ghost cannot be seen behind the bodywork, so riders are elite sized and posed for the seat.
- Predators eat anything with `take_hit`, so vehicles use `vehicle_hit`.

## Evidence

Godot 4.5.1, i5-10210U, Intel UHD, 1366x768, one full scene at a time, copied profile, player files unchanged.

- check_enemy_ghosts.gd (new) passes on the final code. In 15 s, two unopposed Ghosts reached 19 to 20 m/s, fired 36 rounds and took the Warthog to 72%.
- Leaving the gun moves the Warthog at most 0.11 m. A scratch script gave 0.07 m or less from all five approaches.
- Slowest frames: 51 ms in the Ghost fight, 68 ms once at an explosion. The cab view with hands takes 22 to 27 ms a frame, like the view from behind.
- check_friendly_soldiers, check_warthog_gun and check_game_menu pass. So do the small checks for walking, impact settings, weapons, aim, reptiles, both tanks, rockets, controller and bolt lights. Ghost gun damage went from 6 to 8 after the soldiers check; the Ghost check ran with 8.

## Status

- Implemented — Enemy Ghosts, vehicle health for all, smoke, fire, explosions, wrecks, replacement Warthog, two gully buttons, the exit fix, hands on the wheel.
- Tested — As above. Not tested: a physical controller, sound by ear, steep or wooded ground, a T. rex meeting a Ghost.
- Visual — Rider, fall, fire, wreck and both driving views, from pictures.
- Player approval — Pending.

Limits:

- Ghosts appear only from the two gully buttons. They are not placed in the world or the editor, and are not saved.
- Hands follow the steering, but the wheel model itself does not turn.
- The T. rex does not hunt Ghosts.

## Next

The player's verdict on the fight and its difficulty. Then place Ghosts with squads in the world. Rollback: revert this commit.

## Departments

- architecture | checked | Two decisions recorded, status updated.
- art | checked | Driver grip and a riding pose from existing models.
- combat | updated | Vehicle health, explosions and enemy fire on vehicles.
- intelligence | updated | The Ghost rider.
- operations | checked | Two gully fights, and leaving a vehicle no longer sweeps the body.
- physics | checked | Vehicles gain a damage hook. Handling unchanged.
- qa | checked | One new full scene check.
- ui | checked | Vehicle health, fire warning, menu buttons, briefing.
