extends Node
## Be the enemy: the player steers one reptile or T. rex while their own body
## waits where it was left. Enemies ignore that body meanwhile; the player's own
## soldiers do not know it is you.
const Ring := preload("res://world/terrain_drive_ring.gd")
const REACH := 300.0
var arena: Node3D
var body: Node3D
## Where the player's own body waits, and the creature's last place.
var home := Vector3.ZERO
var last := Vector3.ZERO
var yaw := 0.0
var pitch := 0.0
var old_mode := 0
var old_speed := 0.0
## Read by the reptile each tick.
var move := Vector3.ZERO
var ahead := Vector3.FORWARD
var aim := Vector3.ZERO
var running := false
var firing := false
## Something is close enough for the T. rex to bite.
var in_reach := false
var jump := false
var pad_ready := false
## For checks: held keys as {move:Vector2,run,fire}.
var test := {}
## The T. rex that came only to be steered, if any.
var visitor: Node3D
## Not "body is set": a deleted creature counts as null, and the player must still come back.
var active := false

func setup(owner_arena: Node3D) -> void:
	arena=owner_arena;process_physics_priority=-10;process_priority=60

func is_rex(who: Node) -> bool: return who.is_in_group("tyrants")
func living(who: Variant) -> bool: return is_instance_valid(who) and who.health>0 and who.get("dead")!=true

## Everything near enough to become, nearest first. kind: "reptile", "trex" or "" for both.
func choices(kind := "") -> Array:
	var from: Vector3=arena.camera.global_position;var found := []
	if kind!="trex": found.append_array(arena.aliens.enemies)
	if kind!="reptile": found.append_array(get_tree().get_nodes_in_group("tyrants"))
	found=found.filter(func(who): return living(who) and not who.has_meta("trex_held") and who.global_position.distance_to(from)<REACH)
	found.sort_custom(func(a,b): return a.global_position.distance_squared_to(from)<b.global_position.distance_squared_to(from))
	return found

func begin(kind: String) -> bool:
	var found := choices(kind).filter(func(who): return who!=body)
	if found.is_empty() and kind=="trex":
		var brought := bring_rex()
		if brought: found=[brought]
	if found.is_empty():
		arena.on_foot.notice="No reptile within %d m. Start a gully fight first, or go nearer." % int(REACH) if kind=="reptile" else "No room for a T. rex here. Try more open ground.";return false
	if take(found[0]): return true
	if visitor: dismiss()
	return false

func dismiss() -> void:
	if is_instance_valid(visitor): visitor.release_hold();visitor.remove_from_group("tyrants");visitor.queue_free()
	visitor=null

## None live nearby in most places, so one comes for as long as it is steered.
func bring_rex() -> Node3D:
	var ai: Node=arena.aliens;var from: Vector3=arena.camera.global_position;var up := Ring.up_at(from)
	var ahead_of: Vector3=(-arena.camera.global_basis.z).slide(up).normalized()
	for turn in [0.0,.6,-.6,1.2,-1.2,2.0,-2.0,PI]:
		var ground: Dictionary=ai.ground(from+ahead_of.rotated(up,turn)*45)
		if ground.is_empty(): continue
		visitor=preload("res://world/aliens/trex.gd").new();visitor.arena=arena;visitor.manager=ai;visitor.patrol=[ground.position]
		visitor.set_meta("floating_origin_root",true);ai.add_child(visitor);visitor.global_transform=Transform3D(Ring.tangent_basis(ground.position,Ring.tangent_yaw(ground.position,ahead_of.rotated(up,turn))),ground.position)
		return visitor
	return null

func take(who: Node3D) -> bool:
	if not active:
		if arena.vehicle_kit.driving and not arena.on_foot.exit_vehicle(): return false
		if not arena.on_foot.active: return false
		home=arena.on_foot.global_position;arena.on_foot.deactivate();arena.on_foot.notice="";arena.weapons.trigger_held=false
	else: let_go()
	active=true;body=who;last=who.global_position;yaw=Ring.tangent_yaw(last,(-who.global_basis.z).slide(Ring.up_at(last)).normalized());pitch=-.15
	jump=false;firing=false;pad_ready=false
	if is_rex(who): old_mode=who.behavior_mode;old_speed=who.walk_speed;who.behavior_mode=4
	else: who.stop_charge();who.driver=self
	Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
	return true

## The creature thinks for itself again.
func let_go() -> void:
	active=false
	if is_instance_valid(body):
		if is_rex(body): body.behavior_mode=old_mode;body.walk_speed=old_speed;body.manual_move=Vector3.ZERO
		else: body.driver=null;body.destination=body.global_position;body.repath=0
	if visitor and body==visitor: dismiss()
	body=null

## The player is themself again: where they were left, or here if that is out of reach.
func back() -> void:
	if not active: return
	let_go()
	if arena.on_foot.active or arena.vehicle_kit.driving or arena.cloud_review.viewpoints.player_start.restoring: return
	var feet := home
	if not arena.streamer.ready_at(home):
		feet=arena.aliens.safe_spawn(last)
		if feet==Vector3.INF: feet=last+Ring.up_at(last)*.5
	arena.on_foot.activate_at(feet)

func next() -> void:
	var all := choices();var from: Vector3=arena.camera.global_position
	all.sort_custom(func(a,b): return a.get_instance_id()<b.get_instance_id())
	if all.size()>1: take(all[(all.find(body)+1)%all.size()])

func origin_shifted(delta: Vector3) -> void: home-=delta;last-=delta;aim-=delta

func handle_input(event: InputEvent) -> bool:
	if not active or arena.aliens.paused(): return false
	arena.controller.intercept(event)
	if event is InputEventMouseMotion and Input.mouse_mode==Input.MOUSE_MODE_CAPTURED:
		turn(event.relative*Vector2(.0025,.0025*arena.on_foot.look_flip)*arena.on_foot.look_speed);return true
	if event is InputEventMouseButton: return true
	if not event is InputEventKey: return false
	if event.keycode in [KEY_F1,KEY_F5,KEY_F7]: back();return false
	if event.pressed and not event.echo:
		match event.keycode:
			KEY_E,KEY_BACKSPACE: back()
			KEY_Q: next()
			KEY_SPACE: jump=true
	# The function keys, Tab and Esc keep their meaning.
	return event.keycode!=KEY_TAB and event.keycode!=KEY_ESCAPE and not (event.keycode>=KEY_F1 and event.keycode<=KEY_F12)

func turn(amount: Vector2) -> void:
	yaw=wrapf(yaw-amount.x,-PI,PI);pitch=clampf(pitch-amount.y,-1.2,.9)

## Called by the controller script, which owns the pad.
func pad_step(pressed: Dictionary,pad: Node,delta: float) -> void:
	turn(Vector2(pad.look.x*deg_to_rad(150),pad.look.y*deg_to_rad(110)*pad.look_flip)*delta*pad.look_speed)
	if pressed.has(JOY_BUTTON_X): back();return
	if pressed.has(JOY_BUTTON_Y): next();return
	if pressed.has(JOY_BUTTON_A): jump=true
	if pressed.has(JOY_BUTTON_LEFT_STICK): running=not running
	if pad.right_trigger<.15: pad_ready=true

func view() -> Basis: return Ring.tangent_basis(last,yaw)*Basis(Vector3.RIGHT,pitch)

func _physics_process(_delta: float) -> void:
	if not active: return
	if not living(body) or body.has_meta("trex_held") or arena.on_foot.active or arena.vehicle_kit.driving or arena.cloud_review.viewpoints.active or arena.editor.opened:
		if is_instance_valid(body): last=body.global_position
		back();return
	last=body.global_position
	if arena.aliens.paused(): firing=false;move=Vector3.ZERO;return
	var axes := Vector2.ZERO;var pad: Node=arena.controller
	if not test.is_empty(): axes=test.get("move",Vector2.ZERO);running=test.get("run",false);firing=test.get("fire",false)
	elif pad.using_controller:
		axes=pad.move;firing=pad_ready and pad.right_trigger>.25
		if axes.length()<.1: running=false
	elif Input.mouse_mode==Input.MOUSE_MODE_CAPTURED:
		axes=Vector2(float(Input.is_physical_key_pressed(KEY_D))-float(Input.is_physical_key_pressed(KEY_A)),float(Input.is_physical_key_pressed(KEY_S))-float(Input.is_physical_key_pressed(KEY_W)))
		running=Input.is_physical_key_pressed(KEY_SHIFT);firing=Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	else: firing=false
	ahead=Ring.tangent_basis(last,yaw)*Vector3.FORWARD
	move=Ring.tangent_basis(last,yaw)*Vector3(axes.x,0,axes.y).limit_length()
	if is_rex(body):
		body.manual_move=move;body.walk_speed=15.0 if running else 9.0
		var prey: Node3D=body.cached_prey
		in_reach=is_instance_valid(prey) and body.bite_can_reach(prey) or snap(false)
		if firing: body.manual_bite=true;snap(true)
	else:
		var eye: Vector3=arena.camera.global_position;var far := eye-view().z*200
		var seen: Dictionary=arena.weapons.trace_segment(eye,far,body.friendly_rids())
		aim=seen.position if not seen.is_empty() else far

## The T. rex's own bite is for vehicles and other creatures. Soldiers on foot just go down.
func snap(shut: bool) -> bool:
	if not arena.friendlies or body.cooldown>0: return false
	for man in arena.friendlies.bodies():
		if man is CharacterBody3D and man.global_position.distance_to(body.mouth_point())<9.0:
			if shut: man.struck(1000);body.cooldown=.8
			return true
	return false

func _process(_delta: float) -> void:
	if not active or not is_instance_valid(body): return
	var at: Vector3=body.get_global_transform_interpolated().origin;var up := Ring.up_at(at);var look := Ring.tangent_basis(at,yaw)*Basis(Vector3.RIGHT,pitch)
	var rex := is_rex(body);var pivot := at+up*(24.0 if rex else (2.1 if body.elite else 1.5));var wanted := pivot+look.z*(42.0 if rex else 4.2)+look.x*(5.0 if rex else .7)
	# Only the ground stops the T. rex's camera: it looks over trees and rocks.
	var ray := PhysicsRayQueryParameters3D.create(pivot,wanted,1 if rex else 7);ray.exclude=[body.get_rid()] if rex else body.friendly_rids()
	var hit: Dictionary=arena.get_world_3d().direct_space_state.intersect_ray(ray)
	if not hit.is_empty(): wanted=hit.position+(pivot-wanted).normalized()*.35
	arena.camera.global_transform=Transform3D(look,wanted);arena.camera.fov=75
	var mark: Control=arena.weapons.crosshair
	mark.visible=not rex and not arena.menu_open;mark.modulate=Color(1,.8,.35);mark.position=mark.get_viewport().get_visible_rect().size*.5-mark.size*.5

func readout() -> String:
	var who: String="the T. rex" if is_rex(body) else ("the captain" if body.elite else ("the rocket carrier" if body.rocketeer else "a reptile"))
	return "You are %s, health %d  |  WASD, Shift run  |  Click %s  |  Q next  |  E be yourself" % [who,int(body.health),("BITE NOW" if in_reach else "bite, when something is close") if is_rex(body) else "fire"]
