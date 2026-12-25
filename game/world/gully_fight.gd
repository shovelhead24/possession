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
	var row=HFlowContainer.new();row.name="GullyFights";column.add_child(row);column.move_child(row,2)
	for item in [["Gully: fight rocket squad",true,false,0],["Gully: fight rifle squad",false,false,0],["Gully: Warthog gun",true,true,0],["Gully: two Ghosts, on the gun",false,true,2],["Gully: one Ghost, on foot",false,false,1]]:
		var button=Button.new();button.text=item[0];button.tooltip_text=("Enemies on Ghosts. Shoot the rider off to take one, or blow it up." if item[3] else "Puts you on the Warthog's gun with a soldier driving, facing the rocket squad." if item[2] else "Puts you on foot 45 m from five enemies.")+" Press again to restart."
		button.pressed.connect(start.bind(item[1],item[2],item[3]));row.add_child(button)

static func ground_height(land: Node3D,p: Vector2) -> Vector3:return Ring.point(p.x,land.source.surface_height(p),p.y)

func start(rocket: bool,mounted := false,ghosts := 0) -> void:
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
	# The last fight's Warthog may be parked on the spot.
	var ground: Dictionary={}
	for aside in [0,5,-5,9,-9,14,-14]:
		ground=arena.on_foot.find_ground(feet+Ring.tangent_basis(feet,Ring.tangent_yaw(feet,(target-feet).slide(up).normalized())).x*aside,20.0,40.0)
		if not ground.is_empty():break
	tour.player_start.restoring=false;arena.on_foot.notice="";preparing=false
	if ground.is_empty():arena.on_foot.notice="The gully could not be loaded.";return
	tour.player_start.place_player(ground.feet,Ring.tangent_yaw(ground.feet,(target-ground.feet).slide(up).normalized()))
	if mounted:mount(ground.feet,Ring.tangent_yaw(ground.feet,(target-ground.feet).slide(up).normalized()))
	if arena.get("friendlies"):
		arena.friendlies.gather()
		if mounted:arena.friendlies.fill(arena.vehicle_kit.car)
	ai.health=100.0;ai.defeated=false;ai.checkpoint=ground.feet
	if ghosts>0:
		for i in ghosts:
			var point: Dictionary=ai.ground(target+Ring.tangent_basis(target,0)*Vector3((i-(ghosts-1)*.5)*9,0,0))
			if not point.is_empty():preload("res://world/aliens/ghost_rider.gd").spawn(ai,point.position,Ring.tangent_yaw(point.position,(ground.feet-point.position).slide(up).normalized()))
		return
	ai.garrisons.append({"gully":true,"rocket":rocket,"home":target,"squad":null,"snapshot":{},"quiet":300.0,"last_known":ground.feet,"retired_at":0.0})
	print("GULLY_FIGHT rocket=",rocket)

func mount(feet: Vector3,yaw: float) -> void:
	var kit: Node=arena.vehicle_kit
	arena.on_foot.deactivate();kit.select_vehicle(kit.original_car)
	var car: RigidBody3D=kit.car
	if arena.get("vehicle_damage"):arena.vehicle_damage.restore(car)
	car.global_transform=Transform3D(Ring.tangent_basis(feet,yaw),feet+Ring.up_at(feet)*.6);car.force_update_transform()
	car.linear_velocity=Vector3.ZERO;car.angular_velocity=Vector3.ZERO;car.reset_physics_interpolation()
	car.stream_velocity=Vector3.ZERO;car.stream_angular=Vector3.ZERO;car.set_stream_ready(true)
	kit.driving=true;kit.take_gun()

func clear() -> void:
	var ai: Node=arena.aliens
	ai.clear_raiders()
	for entry in ai.garrisons.duplicate():
		if not entry.get("gully",false):continue
		if is_instance_valid(entry.squad):
			for unit in entry.squad.members:ai.enemies.erase(unit);unit.queue_free()
			ai.squads.erase(entry.squad);entry.squad.queue_free()
		ai.garrisons.erase(entry)
	for rocket in get_tree().get_nodes_in_group("enemy_rockets"):rocket.queue_free()
