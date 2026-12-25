# Arms, seats and the controls that were lost

Lead ui
Base 8376eacf98b48345728ca70f9cd0232510d3da0d

## Scope

Branch terrain-generation, not merged. After playing, the player reported odd arms on the driver, both bodies in one seat after taking it from a soldier, arms cut open in first person, no hands on the gun, and missing haze controls. They asked for nothing to be dropped, only fixed, and to check the results together one by one. Rearranging the build tools is a separate step that waits for their agreement.

## Findings

- Two bodies in one seat: a vehicle left more than 400 m behind is deleted, and its soldiers were deleted with it. Every later seat check then failed, so nobody made room. Their session log held about 17,000 of these errors. Soldiers and the horn now leave a vehicle before it goes.
- The driver's arms were never shortened. They were locked straight, and the upper arm of the model is short. He now leans in with bent elbows.
- Arms cut open: the camera cannot draw anything nearer than its near limit, and lowering that hides the far side of the ring. The player's own body now uses near_body.gdshader, which draws it just past the limit.
- Haze was not deleted. It sat under Developer, Sky layers. The fixed sun was overridden by the day cycle without saying so.
- Starting an on-foot gully fight after the gunner one left the player with a loose camera, because the Warthog was parked on the spot. Found by the new check and fixed.
- A steered creature that was deleted left the player without a body, because Godot treats a deleted object as null. Found by the new check and fixed.
- No patrol routes exist in the player's world, so the switch says so.

## Evidence

Godot 4.5.1, i5-10210U, Intel UHD, 1366x768, one full scene at a time, copied profile, player files unchanged.

- check_creatures.gd (new) passes: hands seen on gun and wheel, the driver makes room from either approach, sprint 14.0 against 9.0 m/s, a steered reptile runs and fires, dying or restarting every enemy gives the player their body back, the T. rex walks and bites a Warthog, routes are drawn and pause.
- check_friendly_soldiers and check_game_menu, both extended, pass. So do check_enemy_ghosts and check_warthog_gun, and the small checks for aim, reptiles, controller, walking, weapons and tank. These ran before the last two edits, to the reset and to ending a steered creature. The reptile check and the new check ran after them.
- check_enemy_ghosts failed once and passed when repeated: the falling rider sometimes comes to rest on the Ghost.
- Open: Godot crashes while closing, after check_creatures has finished and passed. It needs a steered reptile to die and every enemy to be restarted in the same session. Shorter combinations close cleanly. No error is logged and play is not affected.

## Status

- Implemented — The four body fixes, haze, cloud, wind and sun settings on Sky + weather, sprint, patrol routes and pausing, steering a reptile or the T. rex.
- Tested — As above. Not tested: a physical controller, sound by ear, the T. rex on steep or wooded ground.
- Visual — Both seats from inside and behind, both creatures, and patrol routes, from pictures.
- Player approval — Pending. They want to go through these one by one.

Limits:

- When no T. rex lives within 300 m, one appears ahead and leaves when the player is themself again.
- The player's soldiers do not know a steered creature is the player, and fight it.
- Taking the wheel from a soldier at speed leaves the Warthog rolling until the player brakes.

## Next

The player's verdict, item by item. Then the build tools: agree a simpler layout, and bring back the bridge tool, which the terrain still supports but the Wilderness edit rules refuse. Rollback: revert this commit.

## Departments

- architecture | checked | One decision recorded, status updated.
- art | checked | Seat poses and the near body shader.
- combat | updated | Steering creatures, sprint, gully start fix.
- environment | checked | Haze and cloud controls moved, their effect unchanged.
- intelligence | updated | Patrol routes shown and paused. Manual control of a reptile.
- operations | checked | Vehicle removal lets soldiers out first.
- physics | checked | Driver seat moved 4 cm. Handling unchanged.
- qa | checked | One new full scene check, two extended.
- rendering | checked | One small shader for the player's own body, prepared while loading.
- tools | checked | The controller guide.
- ui | updated | Menu pages regrouped, controls listed.
