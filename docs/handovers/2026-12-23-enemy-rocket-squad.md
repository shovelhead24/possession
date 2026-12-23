# Enemy rocket squad

Lead combat
Base 0dc903f247893b38fd79dd92f6980a102963a01e

## Scope

Branch terrain-generation, not merged. Steps 1 and 2 of the [enemy work handoff](2026-12-23-enemy-work-handoff.md): weapon definitions, one new enemy weapon, the two predator fault, and a tactic that uses the weapon. The player chose the rocket.

To play: Ctrl+F4, Viewpoints, Gully: fight rocket squad. A second button starts the old rifle squad there. In the actor editor a squad has a new option, One soldier carries a rocket. It is off for every existing squad.

## Findings

- Weapon values are data in enemy_weapons.gd. Both rifles keep their old values.
- A bolt compared its hit with one stored predator. It now damages the predator it hit. The check fails with the old line and passes with the new one, in both spawn orders.
- The rocket comes when the target has stayed within 4.5 m for 5 s, seen or hidden. The squad aims at its last known position, so moving away works.
- Warning: the soldier stands still, glows and sounds a rising tone for 1.7 s, then the rocket flies at 21 m/s. A label marks it or points to its side. Killing the soldier stops it.
- Damage is 70 for a direct hit, falling to nothing at 7 m, and half behind a rock. Health is 100 and does not recover, so a direct hit plus rifle fire usually kills.
- After the blast two riflemen run up to 16 m closer, one from each side, while the others cover.
- The rocket makes no crater. Enemy craters would end up in terrain that the player may save.
- The rocket soldier first jammed after one shot. They stopped 0.3 m short of the stepping-out point, so their own rock blocked the shot. They now step further out, and close in if that fails.
- Dying far from home left the player waiting for ground that never loads, from reading the code. They now restart at the gully fight or where they fell.
- The squad's aim point did not move with a re-centring of the world. It does now.

## Evidence

Godot 4.5.1, i5-10210U, Intel UHD, one Godot process, copied profile. Player files unchanged in every full run.

fight_corridor.gd --rocket, final code, one run. Health is topped up and the player does not shoot.

| Situation | Result |
| --- | --- |
| Standing in the open, 75 s | 4 rockets, 4 rushes, each a 70 damage hit |
| Warning, then flight | 1.6 to 1.7 s, then 1.7 to 1.8 s |
| Rush | Riflemen 3 to 14 m closer, nearest 7.9 m. An earlier run had 5.8 m |
| Strafing over 21 m, 20 s | No rocket |
| Starting behind a rock, 45 s | 2 rockets, both direct hits because the squad had walked round to a clear view |
| Whole fight | 37 fps, worst manager tick 4.8 ms, 5.7 ms in an earlier run |

The rifle squad in the same place, three runs of the new code against the earlier record:

| Measure | Recorded | Now |
| --- | --- | --- |
| Hidden from the player | 30% | 30 to 31% |
| Beside a rock | 41% | 41 to 43% |
| Moves in and out | 25 | 24 to 25 |
| Shots | 30 | 29 to 31 |
| Worst repeating order round | 2.0 to 3.5 ms | 3.4 to 4.1 ms |

One of the three rifle runs failed the 4.0 ms order limit with 4.09 ms. The middle value stayed at 0.95 to 0.99 ms. The limit is unchanged.

These pass: check_enemy_weapons, check_dynamic_tactics, check_patrol_replan, check_rocket_blasts, check_origin_teleport, test_floating_origin, and check_rebuild_aliens, check_rebuild_rex_impacts and check_ai_crates with their pictures redirected.

## Status

- Implemented — Weapon data, rocket, warning, flush and rush, predator fix, gully buttons, editor option, restart near a distant fight.
- Tested — Scripted fights and the checks above. Not tested: a player who shoots back, the rocket against a vehicle, two rocket squads at once, reduced blast behind a rock in the full scene, and how the sounds are heard.
- Visual — Charge, flight, blast, rush, briefing, menu and editor pictures reviewed. The blast light was dimmed after its picture. The launcher is a plain tube.
- Player approval — Pending.

## Next

Play both gully fights. If the rocket is unfair, change windup, damage or cover_share in enemy_weapons.gd, or PATIENCE and REST in flush_attack.gd. Then discuss steps 3 and 4 before starting: does a beaten vehicle explode or stop, and can the player take one from its crew? Rollback: revert this commit. A saved layout with the rocket option still loads without it.

## Departments

- architecture | checked | Scene adds the warning label and gully buttons. Status and roadmap updated.
- combat | updated | Weapon data, rocket rules and the closed predator fault.
- intelligence | updated | Rocket and rush, and what triggers them.
- operations | updated | Session-only gully fight and restart rule.
- qa | checked | New headless check and full scene mode listed in the validation guide.
- rendering | checked | One new glow material, prepared before the briefing with the others.
- tools | checked | Optional rocket choice in the actor editor. Older layouts load unchanged.
- ui | updated | Rocket warning label.
