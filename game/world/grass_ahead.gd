extends RefCounted
## How far ahead of a moving vehicle grass is shown: twice as far straight ahead,
## easing back to the usual distance at the sides and behind.
const Ring = preload("res://world/terrain_drive_ring.gd")
## Along the direction of travel, 0 long standing still to 1 long at speed.
var world := Vector3.ZERO
## The same, as arc and lateral.
var flat := Vector2.ZERO

func update(arena: Node3D, delta: float) -> void:
	var kit: Node=arena.vehicle_kit;var wanted := Vector3.ZERO
	if kit.driving and is_instance_valid(kit.car):
		var travel: Vector3=kit.car.linear_velocity.slide(Ring.up_at(kit.car.global_position))
		wanted=travel.normalized()*smoothstep(4.0,14.0,travel.length())
	world=world.lerp(wanted,1.0-exp(-1.5*delta))
	if world.length_squared()<.0001: world=Vector3.ZERO;flat=Vector2.ZERO;return
	var here: Vector3=arena.camera.global_position
	var step := Ring.coordinates(here+world*50.0)-Ring.coordinates(here)
	flat=Vector2(step.x,step.z)/50.0

## 1 to 2. The same sum as grass_stretch() in grass_ahead.gdshaderinc.
func stretch(offset: Vector2) -> float:
	var along := maxf(0.0,offset.normalized().dot(flat))
	return 1.0+along*along
