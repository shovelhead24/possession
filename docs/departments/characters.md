# Characters and animation

Rigs, retargeting, held-object contact, locomotion, attack poses, ragdolls and creature audio.

## Current evidence

The predator schedules poses according to screen size or distance. Its grounding code exposes feet, targets, head and mouth. The reptile scale correction was written for one rig.

**Read first** — [lizard_actor](../../game/world/aliens/lizard_actor.gd) · [lizard_ragdoll](../../game/world/aliens/lizard_ragdoll.gd) · [rig_scale_bake](../../game/world/aliens/rig_scale_bake.gd) · [trex_grounding](../../game/world/aliens/trex_grounding.gd) · [trex](../../game/world/aliens/trex.gd)

[Background and prior work](../../REX-BITE-FIX.md)

## Interfaces

Intelligence owns target choice. Characters owns pose and attachment. Combat owns hit timing. Physics supplies world movement. Review the shared predator script together.

## Maintenance

Keep grounding and bite corrections tied to their specific rig. Record the pose, contact points, frame rate and failing interval in a movement sequence. Recheck attachment and release if Combat changes the timing or Physics changes the support surface.

[Resume and record work](../engineering/departments.md) · `python -B tools/departments.py start characters`

## Next acceptance check

Capture a complete slope, turn, bite, release and recovery from two views. Measure stance drift and victim-to-mouth offset. Repeat at low and high frame rates in Wilderness.

**Candidate scripts** — [diagnose_rex_world_bite](../../game/benchmarks/diagnose_rex_world_bite.gd) · [check_performance_rex](../../game/benchmarks/check_performance_rex.gd) · [check_rex_hit_regions](../../game/benchmarks/check_rex_hit_regions.gd)

Inspect the target scene and side effects before running. [Test isolation](../engineering/validation.md) · [Ownership index](README.md)
