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
var arena: Node3D
var alert_wait := 0.0
var on_enemy := false
var aim_wait := 0.0
var pad_armed := false

func fit(owner_kit: Node, vehicle: Node3D, figure: Node3D) -> bool:
	arena=owner_kit.arena
	var shop := Workshop.new();shop.importer=preload("res://world/arena_live_content.gd").new();shop.figure=figure
	setup(shop,vehicle,vehicle.shell)
	shop.importer.contact_debug.free();shop.importer.free();shop.free()
	kit=owner_kit
	return yaw!=null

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
	var weapons: Node=arena.weapons;var skip: Array[RID]=[body.get_rid()]
	# Converge on the crosshair, then trace from the breech so cover blocks the gun.
	var eye: Vector3=arena.camera.global_position;var ahead: Vector3=eye-arena.camera.global_basis.z*REACH
	var seen: Dictionary=weapons.trace_segment(eye,ahead,skip)
	var start := pitch.global_position
	var direction := cone_direction(((seen.position if not seen.is_empty() else ahead)-start).normalized())
	var hit: Dictionary=weapons.trace_segment(start,start+direction*REACH,skip)
	weapons.apply_hit(hit,DAMAGE,start)
	weapons.show_shot(muzzle.global_position,hit.position if not hit.is_empty() else start+direction*REACH,not hit.is_empty(),Color(1,.75,.2))
	shots+=1;bloom=minf(1,bloom+.045);flash_time=.035;flash.show()
	if alert_wait<=0: alert_wait=.4;arena.aliens.alert_shot(start)

func _physics_process(delta: float) -> void:
	if not yaw: return
	var manned := occupied()
	if not manned and spin<=0 and flash_time<=0:
		if gunner.visible: gunner.hide()
		return
	alert_wait=maxf(0,alert_wait-delta)
	var active := manned and not blocked()
	var held := active and trigger()
	var rounds := advance_trigger(delta,held)
	samples.update(delta,held,held and spin>=COLD_DELAY,spin,COLD_DELAY)
	if active:
		yaw.rotation.y=kit.driver_look.x;pitch.rotation.x=kit.driver_look.y
		for i in rounds: fire_round()
		aim_wait-=delta
		if aim_wait<=0:
			aim_wait=.1;var eye: Vector3=arena.camera.global_position
			var seen: Dictionary=arena.weapons.trace_segment(eye,eye-arena.camera.global_basis.z*REACH,[body.get_rid()] as Array[RID])
			on_enemy=not seen.is_empty() and arena.weapons.aim_assist.enemy(seen.collider,arena)!=null
	crouch=move_toward(crouch,clampf((pitch.rotation.x+PI/6)/(PI/3),0,1),delta*3)
	if pose_player and manned: pose_player.seek(crouch*pose_player.get_animation(crouch_clip).length,true)
	gunner.visible=manned and int(kit.menu.settings.camera_mode)==0
	if spin>.01: rotor.rotation.z-=spin*delta*35
	flash_time-=delta
	if flash_time<=0: flash.hide()

func aim_camera() -> void:
	# The pose the vehicle is drawn at, not its last physics step.
	var pose: Transform3D=body.get_global_transform_interpolated()
	var look: Vector2=kit.driver_look
	var mount := pose*Transform3D(Basis(Vector3.UP,look.x),yaw.position)
	var chase := int(kit.menu.settings.camera_mode)==0
	var eye := mount*Vector3(0,1.82-.35*crouch,.95) if chase else mount*(pitch.position+Basis(Vector3.RIGHT,look.y)*Vector3(0,.62,1.15))
	if chase: eye=kit.camera_clear_position(eye,eye+mount.basis.z*3.8+pose.basis.y*.9)
	arena.camera.global_transform=Transform3D(pose.basis*Basis.from_euler(Vector3(look.y,look.x,0)),eye)
	arena.camera.fov=kit.menu.settings.camera_fov

func readout() -> String:
	if spin<=0: return "Gun ready"
	return "Gun spinning up" if spin<COLD_DELAY else "Gun firing"
