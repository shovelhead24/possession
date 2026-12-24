# Warthog gunner seat

Lead combat
Base f6693b73b9dfde6df18fe03d1054d8d2b0d6a5c4

## Scope

Branch terrain-generation, not merged. After the [menu inventory](2026-12-24-one-menu.md) the player chose the gunner seat as the first lost feature to bring back. They also reported that scrolling the menu moved its sliders.

## Findings

- wilderness_turret.gd extends the arena's gun script, so its spin-up, rate, spread, sounds and gunner figure are the originals. New parts: ring gravity, the smooth vehicle camera, shared hit rules, and enemies that hear it.
- E behind a Warthog takes the gun, E beside it the wheel, G swaps. Any Warthog has a working gun. Other vehicles do not.
- The Warthog brakes while you are on the gun. Nobody else drives.
- Enemies aim at the Warthog and their hits cost the player's health, as when driving.
- Each round does 14 damage against a soldier's 50, up to 15 rounds a second.
- The menu's wheel fault came from Godot sliders taking wheel events. The wheel now only scrolls the page. The false note about unsaved landscapes after loading is also gone.

## Evidence

Godot 4.5.1, i5-10210U, Intel UHD, 1366x768, one full scene at a time, copied profile, player files unchanged.

- check_warthog_gun.gd passes: seats, aiming, spin-up, two soldiers of a live squad down in 9 to 16 rounds, menu, simulated controller, a second Warthog.
- Slowest wait while firing: 41, 38 and 45 ms in three runs. Fitting a second Warthog's gun took 7 ms. In a small test scene the figure and sounds took about 1.2 s to load, which now happens behind the loading screen.
- check_menu_scroll.gd passes.
- These also pass: check_game_menu, check_rebuild_controller, check_rebuild_weapons, check_weapon_aim, check_tree_on_foot, check_rebuild_aliens, check_rebuild_tank, check_impact_sliders, check_rocket_blasts and check_camera_forest_recovery.

## Status

- Implemented — Gun, seats, gully button, HUD line, controls list, briefing, menu scrolling.
- Tested — The checks above. Not tested: a physical controller, sound by ear, firing while the Warthog rolls or lies on its side.
- Visual — Both views, up, down, behind and firing reviewed.
- Player approval — Pending.

Limits:

- No driver while you fire, and no gunner while you drive.
- The Warthog cannot be damaged or destroyed.
- The gun has unlimited ammunition and does not overheat.

## Next

The player's verdict on the gun, then agree on enemy vehicles. Rollback: revert this commit.

## Departments

- architecture | checked | Status and controller guide updated.
- combat | updated | Gun rules and source files.
- operations | checked | Gully fight gained a button that starts on the gun.
- physics | checked | Warthog brakes while its gun is manned. Handling unchanged.
- qa | checked | Two checks listed in the validation guide.
- ui | checked | Menu scrolling, controls list, HUD line, briefing.
