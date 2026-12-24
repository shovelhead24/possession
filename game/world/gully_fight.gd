extends Node
## Starts the approved gully fight from the Ctrl+F4 window. The squad exists
## only in this session: the actor layout and its file are not touched.
const Ring=preload("res://world/terrain_drive_ring.gd")
const Terrain=preload("res://world/corridor_terrain.gd")
var arena: Node3D
var preparing := false

func setup(owner_arena: Node3D) -> void:
	arena=owner_arena
	var column: Node=arena.cloud_review.viewpoints.picker.get_parent()
	# Near the top: the list below is already taller than a small window.
	var row=HBoxContainer.new();row.name="GullyFights";column.add_child(row);column.move_child(row,2)
	for item in [["Gully: fight rocket squad",true],["Gully: fight rifle squad",false]]:
		var button=Button.new();button.text=item[0];button.tooltip_text="Puts you on foot 45 m from five enemies. Press again to restart."
		button.pressed.connect(start.bind(item[1]));row.add_child(button)

static func ground_height(land: Node3D,p: Vector2) -> Vector3:return Ring.point(p.x,land.source.surface_height(p),p.y)

func start(rocket: bool) -> void:
	if preparing:return
	preparing=true
	var tour: Node=arena.cloud_review.viewpoints;var ai: Node=arena.aliens
	if tour.active:tour.finish()
	if arena.editor.opened:arena.editor.toggle()
	tour.review.dialog.hide()
	clear()
	var stand=Terrain.route(.42,-1.0);var post=Terrain.route(.445,-1.0)
	# As for a saved start: no input or world shift until there is ground.
	tour.player_start.restoring=true
	arena.on_foot.deactivate();arena.vehicle_kit.driving=false
	arena.floating_origin.rebase(ground_height(arena,stand))
	var feet=ground_height(arena,stand);var target=ground_height(arena,post);var up=Ring.up_at(feet)
	arena.camera.global_position=feet+up*2;arena.camera.look_at(target+up,up)
	arena.on_foot.notice="Loading the gully...";arena.streamer.plan()
	var began=Time.get_ticks_msec()
	while Time.get_ticks_msec()-began<60000 and not (arena.streamer.ready_at(feet) and arena.streamer.ready_at(target)):await get_tree().physics_frame
	await get_tree().physics_frame
	var ground=arena.on_foot.find_ground(feet,20.0,40.0)
	tour.player_start.restoring=false;arena.on_foot.notice="";preparing=false
	if ground.is_empty():arena.on_foot.notice="The gully could not be loaded.";return
	tour.player_start.place_player(ground.feet,Ring.tangent_yaw(ground.feet,(target-ground.feet).slide(up).normalized()))
	ai.health=100.0;ai.defeated=false;ai.checkpoint=ground.feet
	ai.garrisons.append({"gully":true,"rocket":rocket,"home":target,"squad":null,"snapshot":{},"quiet":300.0,"last_known":ground.feet,"retired_at":0.0})
	print("GULLY_FIGHT rocket=",rocket)

func clear() -> void:
	var ai: Node=arena.aliens
	for entry in ai.garrisons.duplicate():
		if not entry.get("gully",false):continue
		if is_instance_valid(entry.squad):
			for unit in entry.squad.members:ai.enemies.erase(unit);unit.queue_free()
			ai.squads.erase(entry.squad);entry.squad.queue_free()
		ai.garrisons.erase(entry)
	for rocket in get_tree().get_nodes_in_group("enemy_rockets"):rocket.queue_free()
