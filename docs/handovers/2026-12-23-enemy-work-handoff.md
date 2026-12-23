# Enemy work handoff: weapons, tactics, vehicles

Lead intelligence
Base cc5ddc39548a08e974a59a43aa592b8253529860

## Scope

Closes the terrain work on branch terrain-generation, which is pushed and not merged, and sets up the next focus. The player asked for enemies with new weapons, new tactics, and enemies in vehicles. Documents only. The findings come from reading the code, not from new tests.

## Findings

### Where the terrain work stands

- Corridor, boulders, enemy cover and the weathered Tatra valley with river, lakes and grass are playable. The valley look is approved.
- The heavy Warthog ride is accepted for now, "not all the way there".
- The freeze beside enemies is "mostly gone but not completely". The player's last session of about 34 minutes had no script errors. The worst delay between position samples was about 0.4 s. Each re-centring of the world, every 2 km, still took 130 to 190 ms.
- No verdict yet on the headlights. Tree sway is set aside.
- Before merging: compare frame rate with main.

### Weapons

- All soldiers share one plasma bolt. Damage, cadence and colour are constants in `attack()` in squad_enemy.gd, bolt speed is in bolts.gd, and both choose by captain or grunt. The rifle model is part of the rig.
- Already in the project: six player weapons in rebuild_weapons.gd, rockets with blast and crater in explosive_rocket.gd, and a frag grenade that captains dive away from. Only the player uses them.
- The ammunition rule in .decisions/combat.md applies: separate weapons by scarcity and behaviour, not damage. Enemy weapons have no magazine or reload.
- Known fault: a bolt damages only the predator held in one manager reference. With two predators, hits on the other do nothing.

### Tactics

- Present: patrol, hunt, hold, paired advance, leaning from cover, captain dive, and rout when the captain falls. One target, one last known position per squad, no sharing between squads.
- Missing: grenades to flush the player out, suppression, flanking by intent, retreat to a second position, a response to vehicles, and callouts the player can read.
- Limits: two squads, ten soldiers, at once. Cover is sparse outside the corridor and the authored squads.
- A re-centring clears the soldiers' route maps. Each takes at least 91 steps to rebuild, and until then that soldier has no route.

### Vehicles

- Placed Warthogs, Mongooses, Ghosts, Scorpions and tanks can drive a route now, set to Patrol in the actor editor. There is no driver, no crew and no reaction to the player.
- Vehicle weapons accept only the player: the Ghost guns and Scorpion cannon check that the player is driving that vehicle.
- The Warthog turret exists in warthog_turret.gd but is connected only in the older arena, and reads the mouse. It is not in Wilderness.
- No vehicle in Wilderness has health or `take_hit`. A crewed vehicle could not be stopped by shooting it.
- The reptile rig has 14 clips, none seated. A seated human driver model exists.

## Evidence

| Check | Result |
| --- | --- |
| Player session log, build cc5ddc39 | 361 position samples, 0 script errors, re-centring 45, 132, 143 and 192 ms |
| Record and ownership checks | Pass |

Earlier evidence: [hitches and headlights](2026-12-23-hitches-headlights.md), [cover](2026-12-23-corridor-cover.md), [valley](2026-12-23-valley-water-heavy-warthog.md).

Checks that protect this area: check_dynamic_tactics, check_patrol_replan, check_origin_teleport, test_floating_origin and check_rocket_blasts run headless. check_rebuild_aliens, check_ai_crates and check_rebuild_rex_impacts need a window and save pictures to fixed folders in Documents, so redirect their output path first. For a fight in the full scene use fight_corridor.gd, and for freezes measure_hitches.gd.

## Status

- Implemented — Documents only.
- Tested — No new tests.
- Visual — No new pictures.
- Player approval — Heavy ride accepted for now. Freeze mostly gone, not completely. Next focus chosen by the player.

## Next

Ask the first question above, then do step 1. Rollback: revert this commit, no game code changed.

### Suggested order

1. Weapon definitions. Move the bolt constants into data, keep today's rifle identical, then add one clearly different weapon. A slow, visible rocket or grenade is the best first test because it forces the player to move and the parts exist. Fix the two predator fault here.
2. Tactics that use it. Flush with the explosive, then advance. Give each action a readable warning first, as docs/design/current.md asks.
3. Vehicle damage and crew exit. Do this before armed crews, or the player has no counter.
4. Enemy crews. Start with one Ghost, which needs no turret and one rider. Split "is allowed to fire" from "the player is driving". Then a Warthog with driver and gunner, porting the turret with an aim target in place of the mouse.
5. The rest of the freeze: spread the re-centring over more ticks and keep the route maps, shifting their points instead of clearing them.

Show each step in the corridor gully first. It has cover and an approved fight to compare with.

### Questions for the player

- Which enemy weapons first: rocket, grenade, long range, or something new?
- When a crewed vehicle is beaten, does it explode, or stop so that it can be taken?
- Can the player take a vehicle from its crew?

## Departments

- architecture | checked | Status and roadmap point here.
- combat | updated | One enemy weapon and undamageable vehicles recorded.
- intelligence | updated | Next focus linked.
- physics | updated | Driverless routes and player-only weapons recorded.
