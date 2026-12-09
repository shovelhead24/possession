# Ten weighted evergreen shapes / 2026-11-02

Wilderness keeps the three current dense fir models and adds seven structurally
different pine meshes from the existing source assets. Each has authored mesh
LODs; the pines use matching generated distant views. These are different branching and crown
shapes, rather than copies distinguished only by scale or rotation.

The landscape bake already gives each tree random yaw. Existing roots,
orientation, height, trunk collision and terrain edit history are retained.
Source showcase scenes and their save identities are not rebaked.

Open **Ctrl+F4 → Trees** to edit relative model weights. **Apply weights** previews
the mix; **Save weights** persists it in a separate sidecar beside the tree
layout; **Reset defaults** restores the table below. Zero excludes a model.
At least one weight must remain positive. The weights describe the chance that
a model dominates a cluster; individual-tree frequencies can differ slightly.

| Shape | Default cluster weight |
| --- | ---: |
| Full fir | 38 |
| Needle fir | 24 |
| Broad fir | 13 |
| Umbrella pine | 6 |
| Sparse tiered pine | 5 |
| Irregular pine | 4 |
| Open crown pine | 3 |
| Young cone pine | 3 |
| Low branched pine | 2 |
| Bushy young pine | 2 |

Each original 300 m landscape patch gets a weighted dominant model. Optional
**Mix a second shape within each grove** adds a weighted secondary model for
about 12% of its trees, at higher rendering cost. This defaults off, retaining
one model batch per original patch; enabling it uses at most two. Assignment uses
fixed ring coordinates and cached source roots, so travel, rebasing and reload
do not reshuffle the forest. Nearby LOD distance follows the actual patch
bounds instead of the landscape site's distant centre.

**F1 → Paint trees** offers the weighted mix and all ten explicit shapes.
Existing paint records retain their species IDs. New mixed strokes use the
same weighted policy. Saving weights changes the landscape mix and future
mixed strokes; it does not rewrite previously painted species.

When weights change, existing terrain vegetation masks are restored before
rebatching, then the saved edits are reapplied. Split visual batches share the
original trunk body and its full patch bounds, so craters still clear matching
tree collision. Wind bending and the far static impostor tier remain supported.

Pine accents use a darker tint to sit beside the current firs. Their distant
views are baked from the matching mesh, with colour, coverage and normal data
for runtime lighting. A dithered handoff follows the existing detail budget.
Missing or stale bakes rebuild during loading and are cached for later starts.
WILDERNESS-TREE-IMPOSTORS.md documents the reproducible recipe and offline tool.

The twelve-form rare-tree layer is now implemented at the user's requested
4–5% combined rate (default 4.5%), with local model/family spacing. It uses a
separate quota and preserves the ten regular weights above. See
WILDERNESS-RARE-TREES.md for recipes, painting and controls.
