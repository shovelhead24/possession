extends RefCounted
## Launcher model, charging glow and rising tone for the soldier with the rocket.
const Rocket=preload("res://world/aliens/enemy_rocket.gd")
static var whine: AudioStreamWAV
var glow: MeshInstance3D
var tone: AudioStreamPlayer3D

## The muzzle bone's Y axis points along the barrel.
func fit(lizard: Node3D,weapon: Dictionary) -> void:
	if not lizard.muzzle:return
	for rifle in lizard.weapons:rifle.hide()
	var tube=part(CylinderMesh.new(),.1,.95);tube.position=Vector3(0,-.36,.05)
	var steel=StandardMaterial3D.new();steel.albedo_color=Color(.2,.19,.23);tube.material_override=steel
	for ring in [[.135,.16,.1],[.13,.12,-.42]]:
		var collar=part(CylinderMesh.new(),ring[0],ring[1]);collar.position.y=ring[2]+.36
		var paint=StandardMaterial3D.new();paint.albedo_color=Color(.62,.24,.05);collar.material_override=paint;tube.add_child(collar)
	lizard.muzzle.add_child(tube)
	var only: Array[MeshInstance3D]=[tube];lizard.weapons=only
	glow=Rocket.glow(weapon.color);glow.position.y=.2;glow.hide();lizard.muzzle.add_child(glow)
	tone=AudioStreamPlayer3D.new();tone.stream=warning(weapon.windup);tone.volume_db=-2;tone.unit_size=14;tone.max_distance=130;lizard.muzzle.add_child(tone)

func part(mesh: CylinderMesh,radius: float,height: float) -> MeshInstance3D:
	mesh.top_radius=radius;mesh.bottom_radius=radius;mesh.rings=1;mesh.height=height;mesh.radial_segments=10
	var node=MeshInstance3D.new();node.mesh=mesh;node.visibility_range_end=190
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;return node

## progress 0 to 1 while charging. A flicker near the end says "now".
func charge(progress: float) -> void:
	if not glow:return
	if not glow.visible:glow.show();tone.play()
	var size=lerpf(.4,3.2,progress)
	if progress>.7:size*=1.0+.25*sin(progress*90.0)
	glow.scale=Vector3.ONE*size

func stop() -> void:
	if glow and glow.visible:glow.hide();tone.stop()

static func warning(duration: float) -> AudioStreamWAV:
	if whine:return whine
	whine=Rocket.tone(duration,func(time,part):
		var pulse=.55+.45*signf(sin(TAU*(3.0*time+3.2*time*time)))
		return .6*pulse*sin(TAU*(320.0*time+220.0*time*time))*minf(part*12.0,1.0),.03)
	return whine
