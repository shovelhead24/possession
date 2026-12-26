extends "res://world/sky_demo.gd"
var startup_columns: RefCounted
var performance_clock := 0.0
var cloud_review: Node
var ring_landing: Node
var floating_origin: Node
var regional_satellite: Node
var painted_grass: Node3D
var showcases: Node
var showcase_edits: Node
var corridor: Node
var valley: Node
var dolomites: Node
var flyover: Node
var landscape_boulders: Node
var game_menu: Node
var friendlies: Node3D
var vehicle_damage: Node3D
var creatures: Node
var patrol_view: Node3D
## True while the menu is up. Fights, weapons and vehicles wait for it.
var menu_open: bool:
	get: return game_menu!=null and (cloud_review.dialog.visible or game_menu.adjust.active)
func ring_position_data() -> Dictionary:
	var mode="view" if cloud_review and cloud_review.viewpoints.active else ("vehicle" if vehicle_kit.driving else ("player" if on_foot.active else "camera"))
	var point: Vector3=camera.global_position
	if mode=="vehicle":point=vehicle_kit.car.global_position
	elif mode=="player":point=on_foot.global_position
	var coord=Ring.coordinates(point)
	return {"arc_m":coord.x,"lateral_m":coord.z,"height_m":coord.y,"mode":mode,"origin_offset":[Ring.origin_x,Ring.origin_y,Ring.origin_z],"elapsed_ms":Time.get_ticks_msec(),"utc":Time.get_datetime_string_from_system(true),"fps":Engine.get_frames_per_second()}
func ring_position_text() -> String:
	var data=ring_position_data()
	var text="%s | arc %.1f m | lateral %.1f m" % [data.mode,data.arc_m,data.lateral_m]
	if cloud_review and not cloud_review.viewpoints.player_start.operation.is_empty():text+=" | Click ground; Esc cancels"
	return text
func _input(event: InputEvent) -> void:
	if game_menu and game_menu.handle_input(event):
		get_viewport().set_input_as_handled();return
	if ready_to_play and loading.dismissed and cloud_review and cloud_review.viewpoints:
		if cloud_review.viewpoints.handle_input(event):
			get_viewport().set_input_as_handled();return
		if cloud_review.viewpoints.active:return
		if creatures and creatures.handle_input(event):
			get_viewport().set_input_as_handled();return
	super._input(event)
func _ready() -> void:
	Ring.reset_origin()
	RenderingServer.global_shader_parameter_set("ring_origin_offset",Vector3.ZERO)
	super._ready()
	loading.free();loading=Loading.new()
	loading.brief_path="res://world/wilderness_demo_brief.json"
	add_child(loading)
## Half a metre keeps the far side of the ring in front of the sky, but it also
## slices the cab, the wheel and any wall beside the player. The far side is
## straight overhead, so the short cutoff is safe until the view tilts up to it.
func near_cutoff() -> float:
	if not (on_foot.active or vehicle_kit.driving or (creatures and creatures.active)) or cloud_review.viewpoints.active or editor.opened: return .5
	var lift := asin(clampf((-camera.global_basis.z).dot(Ring.up_at(camera.global_position)),-1,1))
	return .2 if rad_to_deg(lift)+camera.fov*.5<64.0 else .5
func _process(delta: float) -> void:
	# Steering a creature is not free flight, nor is waiting for a place to load:
	# held keys used to carry the camera away from the ground it was waiting for.
	var flying := diagnostic
	if (creatures and creatures.active) or (cloud_review and cloud_review.viewpoints and cloud_review.viewpoints.player_start.restoring): diagnostic=true
	super._process(delta);diagnostic=flying
	if ready_to_play: camera.near=near_cutoff()
	if ready_to_play and hud_refresh_due:
		hud.text=hud.text.replace("SKY DEMO /","POSSESSION /")
		var lines=hud.text.split("\n")
		if lines.size()>1:lines[1]=lines[1].replace(" FPS |", " FPS | "+ring_position_text()+"\n")
		hud.text="\n".join(lines)
		if game_menu and not game_menu.full_hud: hud.text=game_menu.short_hud()
	performance_clock-=delta
	if ready_to_play and performance_clock<=0:
		performance_clock=.5
		for rex in get_tree().get_nodes_in_group("tyrants"):
			if rex.has_meta("damage_regions"): continue
			var regions=preload("res://world/performance_rex_regions.gd").new();rex.add_child(regions);regions.setup(rex)
			rex.screen_size_animation=true
func performance_features() -> bool: return true
func wilderness_tree_variation() -> bool:return true
func prepare_tree_assets() -> void:
	if "--original-trees" in OS.get_cmdline_user_args() or "--authored-pine-billboards" in OS.get_cmdline_user_args():return
	var settings=preload("res://world/wilderness_tree_impostor_settings.gd")
	var signature=settings.source_signature()
	var missing: Array[String]=[]
	for definition in preload("res://world/wilderness_tree_catalog.gd").DEFINITIONS:
		if definition.profile.pack!="fir" and not settings.load_valid(definition.id,signature):missing.append(definition.id)
	if missing.is_empty():return
	loading.log_event("Rebuilding matching pine impostors from the source models; later starts reuse this cache")
	var source_trees=preload("res://world/wilderness_tree_assets.gd").new().load_source_meshes()
	for id in missing:
		await preload("res://benchmarks/bake_wilderness_tree_impostors.gd").build(source_trees,settings.CACHE_DIRECTORY,id)
func create_source() -> RefCounted:
	return preload("res://world/wilderness_source.gd").new()

## The distant ground follows the corridor, the valley and the landscapes.
func distant_ground_later() -> void: pass

func ground_material(key: Vector2i) -> Material:
	if corridor and corridor.slopes and corridor.slopes.owns(key):return corridor.tile_material(key.x*200.0)
	if corridor and corridor.terrain and corridor.terrain.owns(key):return corridor.material
	if valley and valley.terrain and valley.terrain.owns(key):return valley.material
	if dolomites and dolomites.terrain and dolomites.terrain.owns(key):return dolomites.material
	return super.ground_material(key)

func prepare_source() -> void:
	super.prepare_source()
	if not destruction.cuts.is_empty():
		startup_columns=preload("res://world/wilderness_edit_columns.gd").new()

func build_tile(key: Vector2i) -> Dictionary:
	if not startup_columns:return super.build_tile(key)
	return destruction.edit_cache.build(source,key,destruction.cuts,source.build_tile(key),startup_columns)

func prepare_content() -> void:
	if startup_columns:
		print("EDIT_COLUMNS hits=",startup_columns.hits," written=",startup_columns.written)
		startup_columns=null
	await super.prepare_content()
	weapons.select_weapon(4) # Halo CE Plasma Rifle, the blue/silver second rifle.
	# Only the original 3.2 km local terrain square gets the grass study.
	material.shader=preload("res://world/performance_grass.gdshader")
	for item in [["grass","grass.png"],["grass_height","grass-height.png"],["biome_mask","biome-mask.png"]]:
		var image=Image.load_from_file("res://assets/terrain/grass-study/"+item[1])
		image.generate_mipmaps()
		material.set_shader_parameter(item[0],ImageTexture.create_from_image(image))
	var rock_image=Image.load_from_file("res://world/materials/nature/rock_boulder_dry_diffuse.jpg")
	rock_image.generate_mipmaps()
	material.set_shader_parameter("rock",ImageTexture.create_from_image(rock_image))
	daylight.balanced_shadow_map_size=2048 if "--high-resolution-shadows" in OS.get_cmdline_user_args() else 1024
	daylight.apply()
	hud_refresh_interval=.1
	hud_skip_when_hidden=true
	jitter_trace.passive_sample_interval=.1
	jitter_trace.status="F8: capture diagnostics (10 Hz pre-roll, full-rate recording)"
	cloud_review=preload("res://world/performance_cloud_review.gd").new();add_child(cloud_review);cloud_review.setup(self)
	regional_satellite=preload("res://world/performance_satellite.gd").new();add_child(regional_satellite);regional_satellite.setup(self)
	ring_landing=preload("res://world/performance_ring_landing.gd").new();add_child(ring_landing);ring_landing.setup(self)
	floating_origin=preload("res://world/performance_floating_origin.gd").new();add_child(floating_origin);floating_origin.setup(self)
	floating_origin.enabled=not "--no-floating-origin" in OS.get_cmdline_user_args()
	showcases=preload("res://world/performance_showcases.gd").new();add_child(showcases);showcases.setup(self)
	showcase_edits=preload("res://world/showcase_sdf_edits.gd").new();add_child(showcase_edits);showcase_edits.setup(self)
	landscape_boulders=preload("res://world/landscape_boulders.gd").new();add_child(landscape_boulders);landscape_boulders.setup(self)
	corridor=preload("res://world/wilderness_corridor.gd").new();add_child(corridor);corridor.setup(self)
	valley=preload("res://world/wilderness_valley.gd").new();add_child(valley);valley.setup(self)
	dolomites=preload("res://world/wilderness_dolomites.gd").new();add_child(dolomites);dolomites.setup(self)
	if backdrop:
		backdrop._build_arena_band()
		flyover=preload("res://world/flyover_ground.gd").new();flyover.name="FlyoverGround";add_child(flyover);flyover.setup(self)
	if aliens:
		aliens.cover.gather()
		vehicle_damage=preload("res://world/vehicle_damage.gd").new();vehicle_damage.name="VehicleDamage";add_child(vehicle_damage);vehicle_damage.setup(self)
		friendlies=preload("res://world/friendly_squad.gd").new();friendlies.name="Friendlies";add_child(friendlies);await friendlies.setup(self)
		creatures=preload("res://world/creature_control.gd").new();creatures.name="Creatures";add_child(creatures);creatures.setup(self)
		patrol_view=preload("res://world/patrol_view.gd").new();patrol_view.name="PatrolView";add_child(patrol_view);patrol_view.setup(self)
		var warning=preload("res://world/rocket_warning.gd").new();warning.name="RocketWarning";add_child(warning);warning.setup(self)
		if corridor.terrain:
			var gully=preload("res://world/gully_fight.gd").new();gully.name="GullyFight";add_child(gully);gully.setup(self)
	var bolt_lights=preload("res://world/bolt_lights.gd").new();bolt_lights.name="BoltLights";add_child(bolt_lights);bolt_lights.setup(self)
	var phases=[Vector2(.13,.27),Vector2(.41,.08),Vector2(.68,.39),Vector2(.23,.74)]
	for index in mini(showcases.instances.size(),phases.size()):
		for child in showcases.instances[index].get_children():
			if child is MeshInstance3D and not child.material_override and child.mesh:
				var ground_material=child.mesh.surface_get_material(0)
				if ground_material is ShaderMaterial:ground_material.set_shader_parameter("regional_phase",phases[index])
	var visual_settings=preload("res://world/wilderness_graphics.gd").new();visual_settings.name="WildernessGraphics";add_child(visual_settings);visual_settings.setup(self)
	var landmarks=preload("res://world/wilderness_landmarks.gd").new();landmarks.name="WildernessLandmarks";add_child(landmarks);landmarks.setup(self)
	painted_grass=preload("res://world/grass_paint.gd").new();add_child(painted_grass);painted_grass.setup(self)
	editor.add_grass_tools()
	game_menu=preload("res://world/game_menu.gd").new();game_menu.name="GameMenu";add_child(game_menu);game_menu.setup(self)
	await preload("res://world/wilderness_shader_warmup.gd").new().run(self)

func is_showcase_footprint(point: Vector3) -> bool:
	if not showcases:return false
	var c=Ring.coordinates(point)
	for site in showcases.sites:
		if absf(c.x-float(site.arc))<2400 and absf(c.z-float(site.lateral))<2400:return true
	return false
func request_crater(point: Vector3, radius: float) -> bool:
	if is_showcase_footprint(point):
		return showcase_edits.request_crater(point,radius) if showcase_edits else false
	return super.request_crater(point,radius)
