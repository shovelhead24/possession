# Ridge hitch and shader coverage

Lead rendering
Base 1281b51398a82b4913dedb4d52239714b3c63a6b

## Scope

On main, investigate the first outbound Warthog hitch in res://world/wilderness_demo.tscn at arc 9969 m, lateral 9149 m. Preserve controls, tuning, collision, trees, lighting and terrain streaming. Time the first draw with a previously unused forest transition shader as well as repeats.

## Findings

The long pause was inside drawing. The tree shader needed an instanced program for fog and the nearby fill light. The Scattered weather preset enables fog after the briefing. A sample rendered in the initial clear environment missed this program. Godot wrote the additional program to the private shader cache during the slow draw. The same kind of stall can occur earlier, while switching to the Warthog. The position at which it first becomes visible varies.

In the original ridge trial the Compatibility renderer drew two temporary instances of an existing transition mesh in separate batches 4 and 80 m ahead of the camera for one frame behind the opaque briefing. This covers both sides of the 28 m fill light range. That version restored the original fog flag and freed both nodes before the preview. The wider coverage pass below supersedes those two samples. The production shader is unchanged. The new ridge profiler inherits the play test and its isolation checks. It records frame boundaries, late script callbacks, draw signals, physics ticks, contact counts, origin shifts and recent streaming events in memory.

## Evidence

Godot 4.5.1 Compatibility, Intel UHD 31.0.101.2137, 1366×768 native, 2× MSAA, VSync off, uncapped, Scattered noon, seed 9102026. A separate game copy and Possession-QA-dddd35c-perf user profile used the December layout with 1,087 home edits, 44 showcase edits, 3,889 painted trees and 32 actors. Every launch used fresh copies under work/sky-test, all eight overrides, a separate review directory and a 600 second timeout. See [the reproduction protocol](../engineering/validation.md#repeating-the-ridge-hitch-investigation). Run Godot with `--path game --windowed --resolution 1366x768 --disable-vsync --script res://benchmarks/profile_wilderness_ridge.gd --` and the isolated overrides.

Seven launches produced 21 six-second drives and 4,997 timed intervals. All drove more than 100 m from rest with no recorded suspension or origin shift in the timed windows. This table gives the longest interval in milliseconds overlapping lateral 9143–9153 m. The fresh shader trials used a temporary light multiplier reduced by the stated parts per million in the disposable copy. This creates a new cache entry without clearing any driver or player cache. These are first-use experiments. A warmed installation may never show the long hitch.

| Run | Conditions | First | Repeat | Third |
| --- | --- | ---: | ---: | ---: |
| ridgeStock | Original, already cached | 30.7 | 32.4 | 34.2 |
| variant17 | 17 ppm, compiled while parking | 28.7 | 38.9 | 36.1 |
| variant23 | 23 ppm, no warmup | 448.1 | 42.6 | 43.6 |
| variant31 | 31 ppm, attempted warmup without fog | 494.7 | 33.9 | 39.8 |
| variant41 | 41 ppm, fog and both lighting conditions | 41.7 | 45.4 | 27.7 |
| variant53 | 53 ppm, final shared mesh implementation | 35.1 | 28.0 | 53.8 |
| ridgeFinal | Final implementation, unchanged cached shader | 31.4 | 28.5 | 39.4 |

In variant23 the draw ran from 63,616,264 to 64,015,312 µs. The shader file's last modification mapped to about 64,012,278 µs. The draw accounts for 399.05 ms of the 448.13 ms interval. The 3.73 ms collision update finished before drawing. The car had four contacts at both draw signals. Eight physics ticks followed the long draw, with contacts varying from two to four as it crossed the ridge. In variant31 the draw took 449.27 ms and the cache write again fell inside it. In variant17 the 310.4 ms draw occurred during parking. Screenshot waits outside the timed drives are excluded. The signal brackets measure wall time and include possible driver waits.

The private cache records in variant31 contained instanced flags 0x3940b9 and 0x3940bd before the fogged pair 0x394099 and 0x39409d. The last 50,335 bytes match the 50,319-byte program plus its 16-byte header. The successful fresh trials prepared the fogged pair during the covered loading frame. See the [Godot shader flags](https://github.com/godotengine/godot/blob/4.5.1-stable/drivers/gles3/shaders/scene.glsl#L7-L36), [fog selection](https://github.com/godotengine/godot/blob/4.5.1-stable/drivers/gles3/rasterizer_scene_gles3.cpp#L2365-L2379), [local lights](https://github.com/godotengine/godot/blob/4.5.1-stable/drivers/gles3/rasterizer_scene_gles3.cpp#L2979-L3000) and [cache format](https://github.com/godotengine/godot/blob/4.5.1-stable/drivers/gles3/shader_gles3.cpp#L596-L624). Use event times as approximate correlation. Only the final file timestamp was available for variant23 because an auxiliary polling thread failed. The independent before and after inventories and frame records survived.

The covered frame took 1.76 s in variant53 and 0.33 s in ridgeFinal. This includes other loading work and is not the marginal loading cost. Peak engine static allocations in the first drive were 1,055 MiB in ridgeStock, 1,044 MiB in variant53 and 1,038 MiB in ridgeFinal. No long-duration memory claim. The first drive of the final unchanged shader peaked at 39.9 ms across the entire route. Cached runs had similar performance before the change.

The third variant53 drive included a separate 90.4 ms interval at lateral 9132 m. The draw took 24.2 ms, with a tree refresh, one additional resident tile and five physics ticks. No shader write overlapped it. Keep this event for a separate investigation. Variant23 reported a leaked physics body, shape and resource on exit after its assertions passed. Both final runs exited cleanly aside from existing image and material warnings. The older rare-scene shutdown issue remains open.

### Shader coverage

The follow-up covers the current playable Wilderness scene. It includes generated materials, mesh and instanced programs, sky and canvas, plus the separate first-person viewport. The route covers entry into the saved start, Warthog, squad, six weapon switches and shots, a grenade, Forge previews, settings, six temporary actor types, all 43 viewpoints, four groves, ten weather presets, midnight and MSAA off, 4× and 2×. The final runs also requested the ten comparison skies and enabled experimental shafts. This samples their first frames. It does not establish that every optional effect became visible, every procedural combination was generated, or every historical prototype was covered.

The same hardware, window, isolated settings and December layout were used as above. Follow [Checking shader coverage](../engineering/validation.md#checking-shader-coverage). The reference includes the original ridge-only fix. New QA profiles started with no Godot shader files. Repeat runs reused the relevant QA profile and a fresh layout. The driver cache was left alone. All four runs used the external Windows memory sampler and program inventory. The final profiler also wrote matching inventories directly from Godot. Disk identities use the complete cache path, rendering mode and flags. Counting filename stems alone merged five programs across renderer families.

The Compatibility warmup uses the main viewport and the existing weapon viewport. It gathers materials from scene geometry, cached enemy meshes, landscape and tree variants, plus selected on-demand effects. The test pad reuses one lazily created grid material. The main viewport draws small boxes in groups of four materials, with and without fog, inside and outside the 28 m light. Existing dependencies provide the textures. Each group is freed before the next one. Weapon visibility, viewport update mode, cloud mode and fog are restored before the preview. The code skips headless runs, disabled render loops and other renderers. Only the profiler reads shader cache files.

An initial diagnostic run failed to register synthetic actors in the telemetry dictionary. It was excluded. The first broad implementation drew a single large group before the local light reached its starting position. It missed 35 reference programs. Waiting for the light, including already packed enemy meshes and breaking work into groups left two additions after entry. The final pass covered HUD primitives and local tree materials that are normally batched only when play begins.

The expanded run prepared 498 programs, including all 389 from the reference and 109 additional combinations. The final cache occupied 14.91 MiB. No new programs appeared after the briefing on the expanded empty-cache route. Time to briefing increased by 49.6 seconds on the first launch. The repeat took 49.5 seconds compared with 46.4 seconds before the change. The warmup itself took 62.9 seconds on an empty cache and 1.8 seconds on repeat. Time to briefing includes other startup work.

| QA run | To briefing (s) | Reference ready | Added in play | Disk (MiB) | Peak working set (MiB) | Peak private (MiB) | Min available (MiB) |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Ridge only, empty | 78.94 | 219/389 | 170 | 11.51 | 3441 | 5361 | 177 |
| Ridge only, repeat | 46.36 | 389/389 | 0 | 11.51 | 3514 | 5245 | 15 |
| Expanded, empty | 128.58 | 389/389 | 0 | 14.91 | 3498 | 5329 | 14 |
| Expanded, repeat | 49.50 | 389/389 | 0 | 14.91 | 3487 | 5278 | 18 |

Longest measured draw in each section, in milliseconds. These are single-run maxima between Godot's pre-draw and post-draw signals, including driver waits. The Warthog section includes parking and acceleration.

| Section | Ridge only, empty | Ridge only, repeat | Expanded, empty | Expanded, repeat |
| --- | ---: | ---: | ---: | ---: |
| Entry | 9362.1 | 119.3 | 25.7 | 48.7 |
| Warthog | 1962.4 | 54.5 | 24.5 | 46.6 |
| Squad | 1187.4 | 25.5 | 40.8 | 25.2 |
| Weapons | 2256.7 | 51.6 | 22.8 | 20.4 |
| Grenade | 317.1 | 28.1 | 23.6 | 24.2 |
| Models | 822.9 | 30.2 | 29.2 | 33.0 |
| Viewpoints | 841.9 | 94.4 | 38.6 | 93.1 |
| Test pad | 1000.9 | 22.5 | 7.1 | 9.0 |
| Weather | 3339.7 | 512.0 | 651.4 | 627.6 |
| Graphics | 31.3 | 61.5 | 306.9 | 298.5 |
| Optional skies | n/a | n/a | 37.5 | 36.8 |

On the expanded empty-cache run the Warthog section's longest complete frame interval was 52.4 ms. Weather still reached 651.4 ms inside drawing and an MSAA switch reached 306.9 ms with no shader file updates. The expanded repeat also showed a 628 ms weather draw and a 299 ms graphics draw. The graphics maximum rose from 62 ms on the reference repeat. Investigate this regression with fixed memory headroom. The automatic test forces rapid switches after 43 viewpoint visits. Time spent on teleports, resource creation and the briefing screenshot also affects full intervals. No general frame-rate or hitch-free guarantee follows from these results.

This PC has 7.64 GiB of usable RAM and Intel integrated graphics. Sampled private commit and peak resident working set are different measurements. Godot reported peaks of 1655 MiB of static allocations and 2073 MiB for rendering resources, including a texture peak of 1914 MiB. These estimates overlap process and system memory. Do not add them. The shader file footprint grew by 3.40 MiB. The expanded empty-cache run had at least 512 MiB available during loading and fell to 14 MiB during the weather sequence. The repeat reference also dropped to 15 MiB. Capture paging, texture residency and driver timing across the same route before attributing these stalls to a particular cause.

All four runs met the scenario assertions. The empty reference reported a physics body, shape and resource leak on shutdown. The other three runs had no shutdown leaks. Existing image-loading and imported-material warnings remain. No long-duration soak, other hardware, packaged export or player approval.

## Status

- Implemented — Startup warmup, shared test pad material, updated briefing, ridge and shader profilers and documentation in the local development checkout.
- Tested — Private rendered trials above. Player input hashes for 19 original files matched. No packaged export or different driver tested.
- Visual — Reviewed the ridge frame and the updated briefing. No temporary samples or stacked weapon models were visible in the preview. Existing diagnostic text overlaps the view. No continuous visual playback assessment.
- Player approval — Pending. No build promotion.

## Next

Repeat the first drive after graphics changes and inspect the parking interval. Separate short streaming publication, script and physics costs on repeated passes near lateral 9132 m. Profile repeat weather changes with memory and driver counters. To remove the warmup, restore wilderness_demo.gd, performance_ring_landing.gd and the briefing from the base, then remove wilderness_shader_warmup.gd and its file register entry. The profiling tools can remain. No save conversion or cache deletion is needed.

## Departments

- rendering | updated | Retain the fog and local light combination and repeat first-use testing after material or lighting changes.
- qa | updated | Added ridge event boundaries, fresh shader controls, program inventories and memory comparisons.
- architecture | checked | The default scene and launch identity stand. The covered draw runs before preview capture.
- physics | checked | No tuning or suspension logic changed. The contact variation followed the measured long draw.
- environment | checked | Temporary samples reuse materials and leave placement unchanged. The probe checks the initial cloud mode and fog before entering play.
- ui | checked | Updated and reviewed the briefing with existing controls.
- world | checked | The test pad shares a lazily created grid material with warmup. Its geometry, collision and streaming policy are unchanged.
- intelligence | checked | The warmup reads packed enemy mesh materials without spawning squads or changing simulation.
