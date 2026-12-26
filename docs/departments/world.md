# World

Ring coordinates, data sources, surface queries, streamed ground, collision publication and persisted deformation.

## Current evidence

Home terrain streams 200 m tiles. The four detailed sites use a different edit path over baked surfaces. Their shared save checks every site hash. A scene change can reject edits for unaffected sites. Preserve safe rejection until migration is tested.

The [startup cache](../../game/world/wilderness_edit_columns.gd) stores only derived column meshes for edited tiles in the initial Wilderness square. It is separate from the terrain recipe and the live worker. Pure crater tiles still follow the cell path. A changed ordered local recipe, source identity, generator or payload forces a rebuild. Include any new geometry dependencies in the fingerprint. Keep column recipes available for live edits. Run [the cache regression](../../game/benchmarks/check_wilderness_edit_columns.gd) and compare cold and warm geometry before changing this path. [Results](../handovers/2026-12-10-forest-performance.md).

The [corridor](../../game/world/corridor_terrain.gd) supplies the ground between the autumn and alpine landscapes and a 1 km slope around both. [wilderness_source](../../game/world/wilderness_source.gd) hands it only the tiles it owns. Those tiles have their own cache identity. Every other tile, the save base and the landscape manifest stay as they were. Use `tile_identity(key)` for anything cached per tile. Run [the geometry check](../../game/benchmarks/check_corridor.gd) after any change. [Results](../handovers/2026-12-23-corridor.md).

[landform_detail](../../game/world/landform_detail.gd) adds seam-free erosion gullies to coarse elevation. The corridor uses it while running. The valley bake has a Python copy: change both together. Keep it off home tiles, where saved edits depend on the present base height. Flat regions need authored landforms first. [Results](../handovers/2026-12-23-landform-detail.md).

The [Tatra valley](../../game/world/valley_terrain.gd) is a stored 8 m height grid that owns its tiles in the same way, on an empty part of the ring (arc 33,600 to 42,400, lateral 3,800 to 15,200). [The bake](../../tools/terrain-lab/bake_valley.py) combines real elevation, the gully filter, a track and scenery places, and [wilderness_valley](../../game/world/wilderness_valley.gd) attaches it. A new bake changes the tile identity and moves ground under any edits saved there. Run [its check](../../game/benchmarks/check_valley.gd). [Results](../handovers/2026-12-23-tatra-valley.md).

The [fly-over ground](../../game/world/flyover_ground.gd) covers arcs 25,000 to 75,000 at full width from 12.5 km pages, and is the solid ground past home's last tile at arc 48,600. Home, region and landscape tiles draw on top of it. [The bake](../../tools/terrain-lab/bake_flyover.py) only reads the elevation folder. Run [its check](../../game/benchmarks/check_flyover.gd). [Results](../handovers/2026-12-26-flyover-and-plane.md).

The [Dolomites](../../game/world/wilderness_dolomites.gd) stand round the nearest great tower in the same way (arc 20,600 to 29,400, lateral -5,600 to 5,600). To add another region, add its place to `SITES` in the bake, bake it, then extend `wilderness_valley` with a `describe()`, as the Dolomites do. The far view, water, grass, scenery and viewpoints follow by themselves. Leave `valley_terrain.gd` alone: it is part of the Tatra tiles' identity. [Results](../handovers/2026-12-25-dolomites.md).

[One ground](../terrain/one-ground.md) lists every coordinate and mesh system in use and proposes one. Its first step is built: distant ground asks the drivable ground's source, and every height counts from the home start. New regions go through `attach` in [wilderness_source](../../game/world/wilderness_source.gd) before the distant ground is built. After any change to tiles, regions or distant ground run [the golden test](../../game/benchmarks/check_terrain_meshes.gd).

When the [floating origin](../../game/world/performance_floating_origin.gd) moves the world, bodies that walk must be teleported in the physics server. A plain position change makes Godot sweep them over the whole distance, and their next step is tested against every trunk on the way. Hidden landscapes far from the player follow over the next ticks. Work after a move belongs in later frames where it can wait.

**Read first** — [regional_join](../../game/world/regional_join.gd) · [ring_frame](../../game/world/ring_frame.gd) · [terrain_drive_ring](../../game/world/terrain_drive_ring.gd) · [terrain_drive_stream](../../game/world/terrain_drive_stream.gd) · [terrain_drive_backdrop](../../game/world/terrain_drive_backdrop.gd) · [performance_floating_origin](../../game/world/performance_floating_origin.gd) · [showcase_height_source](../../game/world/showcase_height_source.gd) · [showcase_sdf_edits](../../game/world/showcase_sdf_edits.gd) · [terrain_drive_destruction](../../game/world/terrain_drive_destruction.gd)

[Background and prior work](../../FLOATING-ORIGIN.md)

## Interfaces

Physics needs support under wheels. Intelligence needs ground-change bounds. Environment needs stable roots. Keep ring-space identity through rebasing. A visible surface alone cannot certify contact.

## Maintenance

Preserve ring-space identity, authored edits and procedural detail. Millstreet owns the last complete 200 m tiles at arcs −41,200 and +48,600 m. The regional mesh matches the final 8 m samples, blends outward over 4 km and supplies rolling exterior collision. Keep both providers ready across the wheel footprint. The two joins have [crossing evidence](../handovers/2026-12-10-regional-terrain-crossings.md). Authored site edges and the rest of the ring remain separate checks. Protect the original saves and compare edited and untouched ground.

[Resume and record work](../engineering/departments.md) · `python -B tools/departments.py start world`

## Next acceptance check

The player considers the two Millstreet seams solved for now. If a regression is reported or the handoff changes, repeat both crossings including oblique approaches and a sustained return. Compare rendered and collision heights after rebasing. Edit near the boundary, undo, reload from disk and verify the original save stays intact. Test an unrelated site change on copies.

**Candidate scripts** — [check_regional_join](../../game/benchmarks/check_regional_join.gd) · [drive_regional_join](../../game/benchmarks/drive_regional_join.gd) · [test_floating_origin](../../game/benchmarks/test_floating_origin.gd) · [check_stream_cache_revisit](../../game/benchmarks/check_stream_cache_revisit.gd) · [check_wilderness_sdf_integration](../../game/benchmarks/check_wilderness_sdf_integration.gd)

Inspect the target scene and side effects before running. [Test isolation](../engineering/validation.md) · [Ownership index](README.md)
