# UI and player interaction

Player controls, remapping design, controller focus, device recovery, HUD, reticles, menus, briefings, map interaction and accessible feedback.

## Current evidence

The player learns through equipment, voices, objects and behaviour. Keep ordinary HUD information restrained. Pair essential visual and sound cues with accessible equivalents. A physical map is planned. The field hologram and companion powers remain experiments.

**Read first** — [rebuild_controller](../../game/world/rebuild_controller.gd) · [rebuild_devices](../../game/world/rebuild_devices.gd) · [weapon_reticle](../../game/world/weapon_reticle.gd) · [workshop_loading](../../game/world/workshop_loading.gd) · [vehicle_menu](../../game/world/vehicle_menu.gd) · [wilderness_graphics](../../game/world/wilderness_graphics.gd)

[Background and prior work](../../docs/information-and-companion.md)

The [menu](../../game/world/game_menu.gd) opens with Esc or Start and holds every option except the world editor (F1) and vehicle setup (F5). See the [rule](../../.decisions/ui.md) and the [inventory](../handovers/2026-12-24-one-menu.md). Haze, clouds, wind and the fixed sun are on Sky + weather. The player wants [no control dropped](../../.decisions/ui.md) when options are regrouped.

## Interfaces

For a relay, Operations supplies link and support state. UI owns the words, symbols, prompts, audio acknowledgement and interaction. Art supplies the moving antenna. Rendering ensures legibility. Tools owns editor commands and QA owns diagnostic capture. Combat owns aim behaviour.

[rocket_warning](../../game/world/rocket_warning.gd) labels a charging or approaching enemy rocket, or points to the side it comes from. It repeats the glow and tone for players who cannot see or hear them. TAB hides it with the rest of the HUD.

## Observed issue

At 1366×768 in the restored development build, squad status labels near the left edge cover the vehicle and controls text on foot. Recheck with the diagnostics enabled at the saved starting point. Keep the controls legible when several units overlap the HUD. Since 24 December the default readout is one line, so this applies to the full test readout.

## Maintenance

Track the input device, resolution, focus owner and visible prompts for each interaction problem. Recheck readability with several unit labels visible. Keep essential information available with audio muted and without reliance on colour alone.

[Resume and record work](../engineering/departments.md) · `python -B tools/departments.py start ui`

## Next acceptance check

At 1366×768 test keyboard, mouse and controller through briefing, menu, vehicle and return to walking. Check focus after disconnect, no input leaking through menus, immediate ammo updates and readable prompts. Test link lost versus asset unavailable with sound muted and without colour cues.

**Candidate scripts** — [check_game_menu](../../game/benchmarks/check_game_menu.gd) · [check_rebuild_devices](../../game/benchmarks/check_rebuild_devices.gd) · [check_rebuild_controller](../../game/benchmarks/check_rebuild_controller.gd) · [check_cloud_review_ui](../../game/benchmarks/check_cloud_review_ui.gd)

Inspect the target scene and side effects before running. [Test isolation](../engineering/validation.md) · [Ownership index](README.md)
