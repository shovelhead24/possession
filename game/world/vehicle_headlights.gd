extends Node3D
## Two beams from the lamps on the Warthog's nose. No shadows: they are cheap, and
## the loading warm-up already draws every material under one (see
## wilderness_shader_warmup.gd), so switching on costs no first-use stall.
## They come on by themselves in the dark for the car being driven; H overrides
## that until the next dusk or dawn.
const DARK := .22
const LIGHT := .38
const REACH := 115.0
var arena: Node
var car: RigidBody3D
var lit := false
var dark := false
var beams: Array[SpotLight3D]=[]
var lamps: Array[ShaderMaterial]=[]
var clock := 0.0
var glows: Array[MeshInstance3D]=[]
static var shared_glare: QuadMesh

func setup(owner_arena: Node, vehicle: RigidBody3D, model: Node3D) -> void:
	arena=owner_arena;car=vehicle;name="Headlights";car.add_child(self)
	var into := car.global_transform.affine_inverse()
	var ends := {-1:[],1:[]}
	for mesh: MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
		for i in mesh.mesh.get_surface_count():
			var source: Material=mesh.mesh.surface_get_material(i)
			if not source or not "light" in source.resource_name.to_lower(): continue
			var place: Transform3D=into*mesh.global_transform
			var material := ShaderMaterial.new();material.shader=preload("res://world/warthog_lamps.gdshader")
			material.set_shader_parameter("forward",(place.basis.inverse()*Vector3.FORWARD).normalized())
			mesh.set_surface_override_material(i,material);lamps.append(material)
			for vertex: Vector3 in mesh.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]:
				var at: Vector3=place*vertex
				if at.z<-1.5: ends[-1 if at.x<0 else 1].append(at)
	for side in ends:
		var at := Vector3(side*.55,.8,-2.35)
		if not ends[side].is_empty():
			at=Vector3.ZERO
			for vertex in ends[side]: at+=vertex/float(ends[side].size())
		var beam := SpotLight3D.new();beam.position=at+Vector3(0,0,-.12)
		beam.light_color=Color(1.0,.95,.84);beam.light_energy=15.0;beam.light_specular=.3
		beam.spot_range=REACH;beam.spot_angle=34;beam.spot_attenuation=.7;beam.spot_angle_attenuation=.8
		beam.rotation=Vector3(deg_to_rad(-2.5),deg_to_rad(-side*7.0),0)
		beam.shadow_enabled=false;beam.visible=false
		add_child(beam);beams.append(beam)
		var glow := MeshInstance3D.new();glow.mesh=glare();glow.position=at+Vector3(0,0,-.1)
		glow.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;glow.visible=false
		add_child(glow);glows.append(glow)

## The soft bloom around a lamp seen from ahead; the bodywork hides it from behind.
static func glare() -> QuadMesh:
	if shared_glare: return shared_glare
	var fade := Gradient.new();fade.colors=[Color(1,.95,.84,.85),Color(1,.9,.7,.16),Color(1,.9,.7,0)];fade.offsets=[0.0,.35,1.0]
	var picture := GradientTexture2D.new();picture.gradient=fade;picture.width=64;picture.height=64
	picture.fill=GradientTexture2D.FILL_RADIAL;picture.fill_from=Vector2(.5,.5);picture.fill_to=Vector2(1,.5)
	var material := StandardMaterial3D.new();material.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA;material.blend_mode=BaseMaterial3D.BLEND_MODE_ADD
	material.billboard_mode=BaseMaterial3D.BILLBOARD_ENABLED;material.albedo_texture=picture
	shared_glare=QuadMesh.new();shared_glare.size=Vector2.ONE*.75;shared_glare.material=material
	return shared_glare

func switch(on: bool) -> void:
	lit=on
	for beam in beams: beam.visible=on
	for glow in glows: glow.visible=on
	for lamp in lamps: lamp.set_shader_parameter("power",1.0 if on else 0.0)

func toggle() -> void: switch(not lit)

func _process(delta: float) -> void:
	clock-=delta
	if clock>0 or not arena.ready_to_play: return
	clock=.5
	var sun: float=arena.daylight.sun.light_energy
	var now := sun<(LIGHT if dark else DARK)
	if now==dark:
		# Climbing into another Warthog at night finds its lamps off.
		if dark and arena.vehicle_kit.car==car and arena.vehicle_kit.driving and not has_meta("used"): set_meta("used",true);switch(true)
		return
	dark=now
	if has_meta("used"): remove_meta("used")
	if not dark: switch(false)
