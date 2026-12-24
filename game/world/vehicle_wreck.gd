extends RigidBody3D
## A burnt-out vehicle. It falls towards the ring, lies there, and is cleared
## away once the player has left it.
const Ring := preload("res://world/terrain_drive_ring.gd")
var age := 0.0

func _ready() -> void:
	gravity_scale=0;collision_layer=2;collision_mask=3;angular_damp=.8;linear_damp=.1;continuous_cd=true
	reset_physics_interpolation()

func _physics_process(delta: float) -> void:
	age+=delta
	if not freeze: apply_central_force(-Ring.up_at(global_position)*mass*12.0)
	if age>5 and not freeze and linear_velocity.length()<.3: freeze_mode=RigidBody3D.FREEZE_MODE_STATIC;freeze=true
	if age>12:
		for plume in find_children("*","CPUParticles3D",true,false): plume.emitting=false
	var camera := get_viewport().get_camera_3d()
	if age>40 and camera and camera.global_position.distance_to(global_position)>60 or age>240: queue_free()
