extends Node
## Shift at the start of a physics tick; leave ring coordinates and velocities intact.
const Ring=preload("res://world/terrain_drive_ring.gd")
const LIMIT=2048.0
var arena: Node3D
var enabled=true
var shifts=0
var last_shift_ms=0.0
## Hidden landscapes this far away follow over the next ticks, one each.
const FAR=7500.0
var waiting: Array=[]

func setup(owner_arena: Node3D):
	arena=owner_arena;process_physics_priority=-1000

func _physics_process(_delta: float):
	if not waiting.is_empty():settle(waiting.pop_front())
	if not enabled or not arena.ready_to_play:return
	if arena.ring_landing.updating or arena.cloud_review.viewpoints.player_start.restoring:return
	if arena.vehicle_kit.relocating:return
	var focus: Vector3=arena.camera.global_position
	var viewing=arena.cloud_review.viewpoints.active or arena.editor.opened
	if arena.vehicle_kit.driving and not viewing:focus=arena.vehicle_kit.car.global_position
	elif arena.on_foot.active and not viewing:focus=arena.on_foot.global_position
	if focus.length()>LIMIT:rebase(focus)

func rebase(delta: Vector3):
	if delta.length_squared()<1.0:return
	var started=Time.get_ticks_usec()
	while not waiting.is_empty():settle(waiting.pop_front())
	# Integer shifts keep the offset exact, including repeated travel around the ring.
	delta=delta.round()
	Ring.origin_x+=delta.x;Ring.origin_y+=delta.y;Ring.origin_z+=delta.z
	RenderingServer.global_shader_parameter_set("ring_origin_offset",Ring.offset())
	for child in arena.get_children():shift_nodes(child,delta)
	for child in arena.get_children():notify_shift(child,delta)
	shifts+=1
	last_shift_ms=(Time.get_ticks_usec()-started)/1000.0
	print("FLOATING_ORIGIN ",JSON.stringify({"shift":shifts,"offset":[Ring.origin_x,Ring.origin_y,Ring.origin_z],"duration_ms":last_shift_ms}))

func shift_nodes(node: Node, delta: Vector3):
	# Organizational Node3D containers stay at identity: their children and future
	# spawns share the local simulation frame. Model hierarchies move just once.
	if node is CanvasLayer or node is Control:return
	if node is Node3D and (node.has_meta("floating_origin_root") or node.transform!=Transform3D.IDENTITY or node is VisualInstance3D or node is PhysicsBody3D or node is Camera3D or node is AudioStreamPlayer3D):
		var velocity=Vector3.ZERO;var spin=Vector3.ZERO
		if node is RigidBody3D:velocity=node.linear_velocity;spin=node.angular_velocity
		# Keep untouched distant objects anchored in doubles across return trips.
		var anchor: Dictionary=node.get_meta("floating_origin_anchor",{})
		var current: Vector3=node.global_position
		if anchor.is_empty() or current!=anchor.local:
			anchor={"x":Ring.origin_x-delta.x+current.x,"y":Ring.origin_y-delta.y+current.y,"z":Ring.origin_z-delta.z+current.z}
		# Safe to move late only if it is out of reach both before and after.
		if not node.visible and node.has_meta("floating_origin_root") and current.length()>FAR and (current-delta).length()>FAR:
			waiting.append({"node":node,"anchor":anchor});return
		place(node,anchor)
		node.reset_physics_interpolation()
		if node is RigidBody3D:node.linear_velocity=velocity;node.angular_velocity=spin
		return
	for child in node.get_children():shift_nodes(child,delta)

func place(node: Node3D, anchor: Dictionary):
	var local=Vector3(anchor.x-Ring.origin_x,anchor.y-Ring.origin_y,anchor.z-Ring.origin_z)
	node.global_position=local;anchor.local=local;node.set_meta("floating_origin_anchor",anchor)

func settle(late: Dictionary):
	if is_instance_valid(late.node):place(late.node,late.anchor);late.node.reset_physics_interpolation()

func notify_shift(node: Node, delta: Vector3):
	# Tree trunks and tiles: tens of thousands of plain shapes that hold no points.
	if node is StaticBody3D and node.get_script()==null and node.get_child_count()>0 and node.get_child(0) is CollisionShape3D and node.get_child(-1) is CollisionShape3D:return
	if node is PhysicsBody3D:teleport(node)
	if node.has_method("origin_shifted"):node.origin_shifted(delta)
	for child in node.get_children():notify_shift(child,delta)

## Walking bodies (soldiers, the player on foot) are swept by the physics engine
## from the old spot to the new one, and their next step is then tested against
## every trunk along those 2 km. Re-entering the mode makes the move a teleport.
func teleport(body: PhysicsBody3D):
	var id=body.get_rid()
	if PhysicsServer3D.body_get_mode(id)!=PhysicsServer3D.BODY_MODE_KINEMATIC:return
	PhysicsServer3D.body_set_mode(id,PhysicsServer3D.BODY_MODE_STATIC)
	PhysicsServer3D.body_set_mode(id,PhysicsServer3D.BODY_MODE_KINEMATIC)
	PhysicsServer3D.body_set_state(id,PhysicsServer3D.BODY_STATE_TRANSFORM,body.global_transform)
