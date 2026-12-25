extends "res://world/warthog_turret.gd"
## The arena's Warthog gun, fitted to Wilderness: ring gravity, the interpolated
## vehicle camera, the shared hit rules and enemies that hear it.
const Ring := preload("res://world/terrain_drive_ring.gd")
const DAMAGE := 14.0
const REACH := 500.0
const PITCH := PI/6
## What the arena script asks of its own vehicle kit while it takes the gun apart.
class Workshop extends Node:
	var importer: Node
	var figure: Node3D
	func bounds(node: Node3D) -> AABB: return importer.model_bounds(node)
	func imported(_path: String) -> Node3D: return figure
	func material(tint: Color) -> StandardMaterial3D:
		var mat := StandardMaterial3D.new();mat.albedo_color=tint;mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;return mat
## Wrists behind the handles, and the gunner's feet for his own view, both from the gun's pivot.
const GRIP := Vector3(.13,.19,.58)
const OWN_FEET := Vector3(0,-.98,.92)
var arena: Node3D
var alert_wait := 0.0
var on_enemy := false
var aim_wait := 0.0
var pad_armed := false
const TRACER := Color(1,.62,.2)
## A soldier's rounds do less, so the player's own aim still decides a fight.
const SOLDIER_DAMAGE := 8.0
var posed := INF

func fit(owner_kit: Node, vehicle: Node3D, figure: Node3D) -> bool:
	arena=owner_kit.arena;size=owner_kit.SIZE
	var shop := Workshop.new();shop.importer=preload("res://world/arena_live_content.gd").new();shop.figure=figure
	setup(shop,vehicle,vehicle.shell)
	shop.importer.contact_debug.free();shop.importer.free();shop.free()
	kit=owner_kit
	if not yaw: return false
	gunner.rotation=Vector3.ZERO;gunner.position=stand();flash.queue_free();flash=null
	return true

## Where the gunner's feet go, behind the grips on the bed.
func stand() -> Vector3: return Vector3(0,.85*size-yaw.position.y,.36*size)

func hold(who: Node3D) -> void:
	who.man_gun(pitch.to_global(GRIP*size),pitch.to_global(GRIP*Vector3(-1,1,1)*size),-pitch.global_basis.z)

## Through the gunner's own eyes the view, the gun and its handles all tilt
## together, so his body does too: his hands stay where they are on screen.
func own_eyes(on: bool) -> void:
	if on:
		gunner.transform=pitch.transform*Transform3D(Basis.IDENTITY.scaled(gunner.SIZE*Vector3.ONE),OWN_FEET*size)
		gunner.near_limit(arena.camera.near)
	if on==gunner.headless_now: return
	posed=INF;gunner.headless(on)
	if on: hold(gunner);gunner.bare(true)
	else: gunner.transform=Transform3D(Basis.IDENTITY.scaled(gunner.SIZE*Vector3.ONE),stand())

func soldier() -> Node3D:
	var squad: Node=arena.get("friendlies")
	return squad.occupant(body,"gun") if squad else null

func occupied() -> bool: return kit.gunning and kit.car==body

func blocked() -> bool:
	return kit.menu.opened or arena.editor.opened or not arena.loading.dismissed or arena.aliens.defeated or body.has_meta("trex_held")

func trigger() -> bool:
	var pad: Node=arena.controller
	if pad and pad.using_controller:
		if pad.right_trigger<.15: pad_armed=true
		return pad_armed and pad.right_trigger>.25 and DisplayServer.window_is_focused()
	pad_armed=false
	return Input.mouse_mode==Input.MOUSE_MODE_CAPTURED and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)

func fire_round() -> void:
	var skip: Array[RID]=[body.get_rid()];var start := pitch.global_position
	if occupied(): start_round(start,player_line(start,skip),DAMAGE,skip,true)
	else: start_round(start,-pitch.global_basis.z.normalized(),SOLDIER_DAMAGE,skip,false)

func start_round(start: Vector3,line: Vector3,damage: float,skip: Array[RID],mine: bool) -> void:
	arena.friendlies.rounds.launch(start,muzzle.global_position,cone_direction(line),damage,REACH,TRACER,skip,mine)
	shots+=1;bloom=minf(1,bloom+.045)
	if alert_wait<=0: alert_wait=.4;arena.aliens.alert_shot(start)

func player_line(start: Vector3,skip: Array[RID]) -> Vector3:
	var weapons: Node=arena.weapons
	# Converge on the crosshair, then trace from the breech so cover blocks the gun.
	var eye: Vector3=arena.camera.global_position;var ahead: Vector3=eye-arena.camera.global_basis.z*REACH
	var seen: Dictionary=weapons.trace_segment(eye,ahead,skip)
	return ((seen.position if not seen.is_empty() else ahead)-start).normalized()

## A soldier swings the gun on to what he sees, and fires once it is there.
func soldier_aim(who: Node3D,delta: float) -> bool:
	var line := Vector3.FORWARD;var ready: bool=is_instance_valid(who.foe)
	if ready: line=(body.global_basis.orthonormalized().inverse()*(arena.friendlies.chest(who.foe)-pitch.global_position)).normalized()
	var turn := atan2(-line.x,-line.z);var tilt := clampf(asin(line.y),-PITCH,PITCH)
	yaw.rotation.y=rotate_toward(yaw.rotation.y,turn,delta*2.4);pitch.rotation.x=move_toward(pitch.rotation.x,tilt,delta*1.6)
	return ready and absf(angle_difference(yaw.rotation.y,turn))<.05 and absf(pitch.rotation.x-tilt)<.04

func _physics_process(delta: float) -> void:
	if not yaw: return
	var manned := occupied()
	var who := soldier() if not manned else null
	if not manned and not who and spin<=0:
		if gunner.visible: gunner.hide()
		return
	alert_wait=maxf(0,alert_wait-delta)
	var active := manned and not blocked()
	var held := active and trigger()
	if who and not blocked(): held=soldier_aim(who,delta)
	var rounds := advance_trigger(delta,held)
	samples.update(delta,held,held and spin>=COLD_DELAY,spin,COLD_DELAY)
	if active:
		yaw.rotation.y=kit.driver_look.x;pitch.rotation.x=kit.driver_look.y
	if active or who:
		for i in rounds: fire_round()
	if active:
		aim_wait-=delta
		if aim_wait<=0:
			aim_wait=.1;var eye: Vector3=arena.camera.global_position
			var seen: Dictionary=arena.weapons.trace_segment(eye,eye-arena.camera.global_basis.z*REACH,[body.get_rid()] as Array[RID])
			on_enemy=not seen.is_empty() and arena.weapons.aim_assist.enemy(seen.collider,arena)!=null
	crouch=move_toward(crouch,clampf((pitch.rotation.x+PI/6)/(PI/3),0,1),delta*3)
	gunner.visible=manned;var own: bool=manned and int(kit.menu.settings.camera_mode)==1
	own_eyes(own)
	if manned and not own and absf(posed-pitch.rotation.x)>.004: posed=pitch.rotation.x;hold(gunner)
	if spin>.01: rotor.rotation.z-=spin*delta*35

func aim_camera() -> void:
	# The pose the vehicle is drawn at, not its last physics step.
	var pose: Transform3D=body.get_global_transform_interpolated()
	var look: Vector2=kit.driver_look
	var mount := pose*Transform3D(Basis(Vector3.UP,look.x),yaw.position)
	var chase := int(kit.menu.settings.camera_mode)==0
	var eye := mount*(Vector3(0,1.82-.35*crouch,.95)*size) if chase else mount*(pitch.position+Basis(Vector3.RIGHT,look.y)*Vector3(0,.62,1.15)*size)
	if not chase: eye+=mount.basis*Vector3(kit.gunner_eye.x,kit.gunner_eye.y,-kit.gunner_eye.z)
	if chase: eye=kit.camera_clear_position(eye,eye+mount.basis.z*3.8+pose.basis.y*.9)
	arena.camera.global_transform=Transform3D(pose.basis*Basis.from_euler(Vector3(look.y,look.x,0)),eye)
	arena.camera.fov=kit.menu.settings.camera_fov

func readout() -> String:
	if spin<=0: return "Gun ready"
	return "Gun spinning up" if spin<COLD_DELAY else "Gun firing"
