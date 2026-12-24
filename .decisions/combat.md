# Combat

Planning surface (what exists, open questions) is `docs/combat.md`. This file holds the ratified rules.

### ammunition-is-the-balance-lever — Balance weapons on scarcity, not damage numbers
**Date:** 2026-08-17
**Status:** active
**Decision:** The lever that separates two weapons is what a kill **costs you in rounds** and how often the weapon runs you dry — not its per-hit damage. Two weapons with the same time-to-kill are not the same weapon if one empties in three kills and the other in thirty. Balance-tuning sessions read the ammo economy first (`--range` now prints `rd/kill` and `kill/mag` per weapon per range) and reach for the `damage` field last. Raising damage to make a weapon "better" is the move this rule forbids: it flattens the roster toward one shape (whoever has the biggest number wins), whereas moving `mag`, `reload_s` and the round's real supply keeps every weapon a distinct proposition about *how much fire you can bring before you can't*.
**Why:** The player arrives stripped and recovers capability under deprivation (`.decisions/progression.md#recovery-not-invention`); a world where you own your rifle but not a reliable belt of ammunition is exactly that theme at the scale of a single firefight, and it is free — the deprivation the story already asserts becomes the thing the combat math already turns on. It also satisfies `consumer-audit` (`.decisions/design-laws.md`): the scarcity quantity has two named player consumers — the shooter watching the magazine go dry (surfaced diegetically off the weapon per `diegetic-tools-not-hud`, never a free HUD counter) and, at design time, the balance table's ammo-economy columns. And it protects the tone guard ("mobile, not mighty"): a damage-number arms race is power fantasy; a supply problem is a survival one.
**Corollaries:**
- **`mag` and `reload_s` are first-class balance fields, not flavour.** They were defined on `weapon_def.gd` from the start and until now only fed the ttk math; they are now the primary dials, alongside the round's real scarcity.
- **Total carried rounds and resupply are deliberately NOT modelled yet.** Where ammunition *comes from* — found, salvaged, traded, taken — is the next queue item ("where weapons come from") and rides the same acquisition hook as vehicles (draws). Until that lands, `--range` measures the per-magazine economy; the campaign-scale supply economy is downstream of the acquisition work, not invented here.
- **The classes that have no magazine pay scarcity elsewhere.** A bow/launcher (`mag` 0) pays per shot and per draw/reload; energy pays in heat and charge; guided pays in `bulk`. `kill/mag` is left blank for them in the table rather than forced — scarcity is the lever for all of them, but its unit differs by class.

### rocket-answers-camping — A squad's rocket punishes staying put, and announces itself
**Date:** 2026-12-23
**Status:** active
**Decision:** One soldier in a squad may carry a slow rocket. The squad calls for it only when the target has stayed in one place for some seconds, seen or hidden, and only at its last known position. The soldier stands still, glows and sounds a rising tone before firing, and killing them stops it. When it lands, two riflemen rush from either side. The blast reaches behind rock at reduced strength, makes no crater and does not hurt other reptiles. Enemy weapons are data in `enemy_weapons.gd`. Timings and damage are tuning values there and in `flush_attack.gd`.
**Why:** The player chose a rocket as the first new enemy weapon. Rifles alone let a player hold one rock for the whole fight. A cause the player can learn, staying put, makes the rocket a decision rather than bad luck. No crater, because enemies would otherwise change terrain that the player may later save.

### squads-hold-working-cover — Squads keep cover that works and advance between it in turns
**Date:** 2026-12-23
**Status:** active
**Decision:** A soldier keeps a position while it blocks the target's line and lies within firing range. From it they lean out to fire, then duck back. In a pair, one runs to nearer cover while the other fires, then they swap. Cover out of firing range does not count, a route past the target to reach cover is refused, and with no cover in reach they advance in the open. A rock with no shot from either side is abandoned. Cover comes from constructed parts, corridor boulders and landscape rocks. Distances and timings are tuning values and live in `reptile_squad.gd` and `cover.gd`.
**Why:** Choosing the nearest cover on every order made soldiers run past rocks into the open. Accepting any cover made them hide where they could not see to shoot. The player approved the resulting gully fight on 2026-12-23. Tactics cannot replace terrain: a squad needs two or more usable pieces of cover in range, so level design must supply them.

### friendly-soldiers — Three soldiers crew the vehicles, and the player always comes first
**Date:** 2026-12-24
**Status:** active
**Decision:** Up to three friendly soldiers follow the player. The horn calls them into the free seats of the vehicle the player is in. The player always gets the seat they ask for: its soldier moves to a free one or gets out. On the gun, a soldier drives: he circles enemies, waits when there are none, and goes where the player looks when given a movement key. E beside an occupied seat only gets that soldier out. Enemies may attack soldiers and the vehicles they hold. A soldier who falls is replaced later, out of view. The Warthog is 5.4 m long, sized from a 1.75 m soldier. All its seat, gun and collision positions scale from `LENGTH` in `terrain_drive_vehicle.gd`. Ranges, damage and timings are tuning values in the scripts.
**Why:** The gunner seat stopped the Warthog, because nobody else could drive. The player asked for a soldier who drives while they shoot, for soldiers to fill seats when beeped, and to be able to eject them with E. They also thought the Warthog looked the wrong size beside the men, and side-by-side pictures agreed.

### vehicles-can-be-destroyed — Every vehicle has health, and ours burn before they blow up
**Date:** 2026-12-24
**Status:** active
**Decision:** All vehicles take damage from enemy fire and explosions. They smoke when badly hurt and slowly mend after ten seconds without a hit. An enemy's vehicle explodes as soon as its health is gone. Any other vehicle burns for five seconds first, with an alarm and a message, and the player may get out at any speed. Soldiers aboard get out by themselves. A vehicle takes half of each shot that would have hit the player inside. The player's hand weapons, rockets, grenades and tank gun hurt any vehicle, their own included. Rounds from the Warthog's gun and from soldiers only hurt enemy ones. A destroyed main Warthog is replaced after 20 seconds, out of view, once the player is on foot. Vehicles use `vehicle_hit`, not `take_hit`: predators and aim assist treat anything with `take_hit` as a living thing. Health, times and blast are tuning values in `vehicle_damage.gd`.
**Why:** The player chose destroyable vehicles for both sides and asked that they and the soldiers "have to bail out in time". The replacement keeps one lost fight from leaving the player without a vehicle.

### enemy-ghosts — The first enemy vehicle is a Ghost whose rider can be shot off
**Date:** 2026-12-24
**Status:** active
**Decision:** A reptile on a Ghost circles its target while firing in bursts, then charges past and comes round again. Its guns light up before each burst. The rider is a separate target from the Ghost. Shoot the rider off and the Ghost coasts to a stop, ready to take. Damage the Ghost enough and it explodes with the rider. Riders are large reptiles, because a normal one is hidden by the bodywork. Speeds, distances and timings are tuning values in `ghost_rider.gd`, and the gun is data in `enemy_weapons.gd`.
**Why:** The player chose the Ghost as the first enemy vehicle, and chose both ways to beat it. One rewards aim with a vehicle. The other rewards firepower.
