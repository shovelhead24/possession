> **Wilderness scope.** Consult the [decision guide](../docs/design/decisions.md) before applying historical rules. Keep the decisions below as evidence of their original context.

# Decision Index

One line per area file — decisions are the source of truth, this is just a map. Load this, then open only the file(s) you need. Don't grep the whole directory.

- design-laws.md — cross-system laws: six ratified principles; chosen commitments (supersedes no-missions), local agency and continuous reflection, scale with intimacy; authored campaign routes now allowed (campaign.md); older content-pool rules amended in scope; consumer audit (every simulated quantity names a player consumer, or is coarsened/cut); intensity not valence; observation never rerolls; world never reads knowledge; decomplect; layer-backpropagation; diegetic tools not HUD; interaction-fidelity tiers 0-4 (Fern Rule)
- civilization.md — ordinary building interiors are real/continuous (window combat, fire spread); dungeons keep pocket-reality
- combat.md — ammunition scarcity is the balance lever, not damage numbers: tune mag/reload/supply, reach for the damage field last; `--range` prints rd/kill + kill/mag; squads hold working cover and advance between it in turns; a squad's rocket answers staying put and gives warning; friendly soldiers crew vehicles and the player always gets the seat they want; vehicles have health and ours burn before exploding; enemy Ghosts, whose riders can be shot off
- coop.md — drop-in co-op possesses an existing NPC (proximity-weighted), not a new spawn
- dialogue.md — LLM dialogue is bake-time only, zero runtime LLM
- factions.md — living instrumental faction woke the relay; human-survivor faction exists as its own class (with an anti-"default good guys" guard); chain topology stays linear with rare/expensive sea crossings; THE city and the enclave are distinct classes; player is known, never enrolled
- ending.md — portal and vignette ending; neutral Stay/Leave costs; legible shared agency (unilateral is a candidate to test); presentation timing serves player experience
- engine.md — Godot-level gotchas: reload via quit(), not reload_current_scene()
- knowledge.md — imperfect knowledge retained; FOB maps allowed by campaign.md; stationary local hologram proposed
- progression.md — recovery-not-invention; acquisition not research; shallow crafting; knowledge leads capability; real local power and familiar places remain meaningful across tiers
- meta.md — the project as a product: renamed Possession → **Shortcut** (names the replay loop, the Ren/film-edit ending, the Displacement, and the irony); "the Cut" kept as a location archetype
- lore.md — the Displacement (rogue AI, ring-scale portal, explains degradation + the shootdown); two signals (pre-game beacon vs the survivors' relay — the armada answers THEM); reactivatable ancients; Earth zoo
- rendering.md — E3 2000 purple/sky direction and preservation of current haze; texture fidelity baseline: deliberately ~2001/Halo-CE; modern budget spent on scale/lighting, never texels
- terrain.md — SDF recipe authoring with persistent generated-mesh disk caches by default (explicit housekeeping purges only), including bridge tools; older layered bake policy scoped separately; render-authoritative placement; CDLOD + object LOD; DEM ring splices; real elevation for large shapes with procedural weathering for detail; region water levels come from the bake; fly-over ground in baked pages under the driving tiles
- ui.md — one menu on Esc or Start; new options join a page, tests go under Developer; old controls are repaired, never quietly dropped
- world.md — ring scale: 3,000 km circumference × 50 km width (2,000 km superseded by the vibe-check mock); day length stays a design value; deep-cross-section surface-concentrated atmosphere

- campaign.md — current 2026-09-12 baseline: authored theatre, simple mission planning/run-and-gun, relay/FOB support routes, physical maps and companion; supersession scopes; prototype before catalogue
