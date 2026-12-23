# Possession | Playable milestones

Work from [Possession on main](STATUS.md). Each milestone ends with a demonstration and the evidence needed to decide the next change. These priorities carry no calendar estimate.

## 1. Measure the existing game

**Lead — QA.** [The December baseline](docs/handovers/2026-12-10-forest-performance.md) now covers the fixed view, both directions through the autumn grove, a ridge drive and two live engagements. The comparison separates rare trees. Keep the two Millstreet crossings as regression cases. [Measurement protocol](docs/engineering/validation.md)

Repeat loads reuse edited terrain columns. Tree updates avoid unrelated groups. The [first-use shader tests](docs/handovers/2026-12-10-ridge-hitch.md#shader-coverage) now span driving, combat, viewpoints and weather. Repeat on a new shader cache after lighting or material changes. Next, separate memory pressure and driver waits on weather changes from shorter CPU spikes during driving and combat. Exit when the slowest frames can be associated with actual work and replayed within documented variation. The baseline is available for travel and combat work.

## 2. Make continuous travel convincing

**Lead — World.** The [two tested Millstreet crossings](docs/handovers/2026-12-10-regional-terrain-crossings.md) are solved for now. Use the 1.2 km autumn–alpine gap as a study in adding authored-quality landforms to coarse data. Drive both ways, deform the ground, leave and return. Verify saved edits and bounded memory. Check the ring wrap separately.

**Progress, on `terrain-generation`.** The [corridor](docs/handovers/2026-12-23-corridor.md) crosses the gap by ridge or gully, and scripted drives pass both ways. A crater and its undo work there in memory. Still open: sculpt and save in the corridor, leave and return, and measure memory over a long session. Its [frame rate cost](docs/handovers/2026-12-23-corridor-scenery.md) needs a decision before merging. The [Tatra valley](docs/handovers/2026-12-23-tatra-valley.md) tries the next step: dramatic real elevation for the large shapes, procedural weathering for the detail, on unused ground.

## 3. Prove a readable fight

**Lead — Combat.** Start on an existing landscape. A squad, vehicle and intervening cover are sufficient. Add one predator, then two. Check who can see and damage whom, navigation after a crater, driver control and contact across a whole animation. Preserve a minimal failing fixture and retest the real encounter. This can proceed alongside the corridor once baseline capture works.

**Progress, on `terrain-generation`.** Squads [use the corridor boulders as cover](docs/handovers/2026-12-23-corridor-cover.md), and the player approved the gully fight. Still open: a measured fight against a moving, shooting player, two squads at once, vehicles and predators. [Landscape rocks](docs/handovers/2026-12-23-landscape-cover.md) work as cover but are sparse, so [boulder groups](docs/handovers/2026-12-23-landscape-boulders.md) now supply the 13 authored squads.

**Next, chosen by the player on 23 December 2026.** Give enemies new weapons, new tactics and vehicles. The first weapon and tactic, a [rocket squad](docs/handovers/2026-12-23-enemy-rocket-squad.md), are built and await a play test. The [handoff](docs/handovers/2026-12-23-enemy-work-handoff.md) lists what exists, what blocks each part and a suggested order.

Exit when a player can predict a response, exploit it and enjoy repeating the fight with another approach. A technical pass cannot establish enjoyment.

## 4. Connect one operation

**Lead — Operations.** Assemble the [frontier relay](docs/first-operation.md). Plan at a physical map, choose transport and ridge or gully, improvise in combat, activate the relay, observe a support opportunity and reopen the captured site as a forward base. Demonstrate the difference between no link and no available support. Preserve local consequences after departure and reload. Keep story development parked.

## 5. Expand only what has earned repetition

**Leads — Environment and Art production**, each for its own deliverable. Compare one generated region against a detailed landscape. Test a single rigged relay family in play before expanding production. Measure download size, first-use generation time, persistent data, cache growth and runtime cost separately. Keep the catalogue worker paused.

Open issues and evidence belong in the [department briefs](docs/departments/README.md). Historical task lists are source material for triage.
