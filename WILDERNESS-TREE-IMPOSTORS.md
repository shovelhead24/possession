# Matching distant pine trees — December 9, 2026

The seven pine accents use generated distant views of their exact normalized
LOD2 meshes. The three established firs and all close pine meshes stay as
authored. This pipeline replaces the denser, shaded source billboard images.

The recipe lives in `wilderness_tree_impostor_settings.gd` and
`benchmarks/bake_wilderness_tree_impostors.gd`. Each pine has eight azimuths
at three elevations: 0, 35 and 70 degrees. Captures share the canonical trunk
root and a fixed orthographic frame. Each 256 px tile has an 8 px gutter and
is captured at four times that resolution before downsampling.
The generated coverage uses a 0.45 cutout threshold calibrated against the
mesh at the handoff size.

Three neutral passes capture colour/coverage, object-space normals and
bark/foliage identity. The final colour atlas includes the foliage tint once;
the normal atlas keeps normals in RGB and the surface identity in alpha.
Lighting is evaluated in the game, so a sunset is not baked into the texture.
Foliage retains the established wrapped-light equation. Bark uses the matching
Lambert energy convention; the surface-identity channel keeps these responses
separate. Godot's custom-light convention is documented in
[Spatial shaders](https://docs.godotengine.org/en/4.5/tutorials/shaders/shader_reference/spatial_shader.html#light-built-ins).
Coverage-weighted colour/normal filtering and colour edge bleed avoid dark
fringes. Each usable mip takes its visibility mask from a native-resolution
render of the source LOD2, retaining the branch gaps and density that the real
mesh has at that size. Supersample captures use the corresponding source
texture mip bias; they do not introduce extra needle detail into a distant view.

`assets/wilderness_impostors/` contains the generated `.res` resources,
PNG atlases and JSON manifests. Manifests retain source asset hashes, exact
mesh/material signatures, view coordinates, frame size and capture settings.
The shared signature includes the source GLB, source preparation, definitions,
bake code/shaders, recipe and engine version. An unchanged recipe reuses its
existing resources. During Wilderness loading, a missing or stale resource
is rebuilt into `user://wilderness-impostors`; normal starts reuse valid bakes.
Headless runs cannot bake and never publish blank replacement textures.

Run the offline rebuild from the repository directory in PowerShell:

```powershell
& 'C:\Godot\Godot_v4.5.1-stable_win64_console.exe' --path game --script res://benchmarks/bake_wilderness_tree_impostors.gd
```

Arguments after `--`:

- `--only-id=wilderness_pine_umbrella` limits the bake to one model.
- `--force` regenerates matching resources as well as stale ones.
- `--impostor-output=<directory>` selects a separate output for experiments.

The runtime selects a view in each tree's local frame, preserving random yaw
and the ring's changing up direction. A camera-facing card replaces overlapping
full-crown planes. Each view is cropped to its visible area with a filtering
margin, reducing empty-fragment work without adding batches. The selected
image's projected trunk root is anchored to the
original instance root. Zero-scale trees hidden by terrain edits stay hidden.
The seven colour/normal atlas pairs occupy approximately 112 MiB in RGBA8 GPU
texture memory including mips. The higher resolution retains fine needles in
supersampled and close diagnostic views.

A combined transition mesh contains the near surfaces and distant card with
complementary dither masks. It uses the existing MultiMesh and collision links.
Landscape trees transition over 220–260 m where their patch contains that range.
Painted trees follow their existing height/density detail budget, with a short
fade on either side of the selected handoff. Forced detail comparisons bypass
the fade. Far patches return to the single distant surface.

For a developer baseline, `--authored-pine-billboards` selects the original
pine billboards and skips automatic baking. Tree weights, roots, saved species,
terrain journals and source landscape scenes are independent of these assets.

## Validation and measured cost

The final comparison passes 168 cases: seven models, 64/128 px tree heights,
two azimuths, two elevations, and daylight/sunset/overcast lighting. Median
brightness error per model is 2.3–4.6%; median coverage error is 4.0–6.5%.
Silhouette error falls 47.7–67.7% relative to the old source billboards.

Transparent Compatibility MSAA readback was independently calibrated: RGB is
premultiplied in encoded colour space. The comparison unassociates RGB before
linear luminance measurement and composites preview strips correctly. Visible
root-mask support permits the rounded 3% raster allowance on each axis (2 px
at 64 px height, 4 px at 128 px); independent authored-root markers verify the
actual geometric anchor, including yaw and rotated ring up directions.

The fixed 400-tree sample uses a 1024 × 640 offscreen view, 20 warm-up draws
and 60 measured draws on Intel UHD / Godot 4.5.1 Compatibility. Each draw ends
with GPU synchronization; display swapping and idle-window time are excluded.

| Representation | Median draw ms | p95 ms | Draw calls | Primitives |
| --- | ---: | ---: | ---: | ---: |
| Source LOD2 | 8.322 | 9.442 | 2 | 556,400 |
| Previous billboard | 3.909 | 4.354 | 1 | 6,400 |
| Matched, cropped impostor | 3.967 | 4.641 | 1 | 800 |

This sample shows comparable distant-tree cost. World frame rate also includes
terrain, weather, shadows and gameplay. The 112 MiB atlas set trades texture
memory for the improved fine-branch representation.

Rendered regressions pass camera/yaw/elevation/ring selection, anchored wind,
zero-scale terrain masks, bark/foliage lighting, complementary transition
coverage and painted-tree density-budget fades. Repeated forced bakes produce
identical PNG bytes; matching caches are reused and stale signatures rebuild
to identical images. The actual Wilderness test passes all seven pines,
11,978 trees in 363 batches, and crater visual/collision removal plus undo.
Its visible briefing and 80/240/380 m captures were reviewed.

View selection uses eight fixed azimuth bins and three elevation bins. Change
the baker recipe and runtime shader together when expanding this layout.
For procedural source models, preserve generator code and seed/settings files
in the signature dependencies and feed normalized LOD2 meshes to the baker.
