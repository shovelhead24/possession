> **Earlier operation backlog.** Current sequencing lives in [ROADMAP.md](ROADMAP.md). Check the actual prototype before acting on the list below.

# Active queue — first operation

2026-09-12. The previous catalogue queue is archived at docs/archive/TASKS-before-first-operation.md. The Windows model worker is disabled and paused; it is not executing this list. See docs/brief.md and docs/first-operation.md.

- [ ] Capture current in-game haze as the scale reference; assemble annotated E3 2000 references and an outdoor sky/world look-development scene with purple accents. Test a mostly static painterly sky with subtle motion and spatially correct ring landmarks before production art.
- [ ] Audit and calibrate the common material/export/review-render pipeline using fixed reference objects before any further autonomous art production. Separate technical failures, art revisions and reviewer disagreement; retain comparable evidence.
- [x] Build a standalone Godot FOB/map/relay greybox harness, using existing project conventions without depending on the terrain demo. See prototypes/first-operation/README.md; free-flight fixture, not a combat slice.
- [ ] Prototype a physical planning table/projector with two routes, relay coverage, selected-route feedback and legible unknown/offline states.
- [ ] Prototype a modular FOB layout with planning, rearm and deployment locations at player scale.
- [ ] Prototype relay/console states and communications-dependent support acknowledgement; avoid a circular support prerequisite.
- [ ] Define and test two enemy behaviour roles and the minimal player movement/weapon/defence set in a two-approach courtyard. Catalogue reach and combat values are provisional.
- [ ] Test one short authored aftermath and record the local changes it preserves; do not settle global campaign timing by accident.
- [ ] Test companion acknowledgements, bounded translation and an optional stop-to-view local hologram against FOB-only map access.
- [ ] Observe fresh-player readability, combat enjoyment, co-op use and target-hardware performance; record failures before expanding scope.
- [ ] Once interactions are stable, specify and create the production FOB, relay and projector meshes/materials with calibrated review criteria.
- [ ] Redesign the unattended queue for approved bounded work only; add phase-specific failures and an infrastructure-stop condition before considering re-enablement.

Existing exports remain in the isolated asset-production checkout. No assets are deleted or merged by this planning change. Holographic maps require runtime visuals and interaction; a GLB plus two screenshots cannot establish completion.

Prototype progress (2026-09-12): physical route selection, relay states, support acknowledgement, material swatches and a proposed moving sky are available in prototypes/first-operation. The remaining unchecked items include integration and readability work; the sky and Blender review pipeline are not approved. Fourth-failure global stop installed and tested; unattended production remains disabled pending diagnosis and approved job contracts.

Tactical fixture (2026-09-12): prototypes/first-operation/VALLEY.md now provides grounded walking, a ridge/gully route and enterable relay buildings. Collision and sightline checks pass. Existing asset integration, DEM/metadata integration and actual combat remain pending.

Arena kit (2026-09-12): automatic mouse look, existing arms, seven local weapons, two imported vehicles with provisional drive/exit controls, and range targets are integrated. See prototypes/first-operation/INTEGRATION.md for DEM composition and cloud continuity plans. Original vehicle handling, full weapon mechanics, animation calibration, terrain-data integration and the painterly cloud pass remain open.
