extends MeshInstance3D
## Patrol routes laid over the ground during play. The editor has its own pins.
const Ring := preload("res://world/terrain_drive_ring.gd")
const Store := preload("res://world/actor_store.gd")
const WIDTH := .45
var arena: Node3D
var on := false
var drawn := []
var wait := 0.0

func setup(owner_arena: Node3D) -> void:
	arena=owner_arena;cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;hide()
	var look := StandardMaterial3D.new();look.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;look.albedo_color=Color(1,.7,.15);look.cull_mode=BaseMaterial3D.CULL_DISABLED;material_override=look

func set_on(value: bool) -> void:
	on=value;visible=on;drawn=[];wait=0

func _process(delta: float) -> void:
	if not on or not arena.actors: return
	wait-=delta
	if wait>0: return
	wait=.5
	# The mesh is built round the shifting origin, so a shift means a new one.
	var now := [arena.actors.store.revision,Ring.origin_x,Ring.origin_y,Ring.origin_z]
	if now!=drawn: drawn=now;draw()

func on_ground(p: Array) -> Vector3: return Ring.point(p[0],arena.source.surface_height(Vector2(p[0],p[2])),p[2])

func draw() -> void:
	position=Vector3.ZERO;mesh=null
	var points := PackedVector3Array()
	for record in arena.actors.store.records:
		if not record.enabled or record.route.is_empty(): continue
		var path: Array=record.route.duplicate()
		if record.loop and path.size()>1: path.append(path[0])
		else: path.push_front(record.p)
		for i in path.size()-1: stretch(points,path[i],path[i+1])
		for p in record.route: post(points,on_ground(p))
	if points.is_empty(): arena.on_foot.notice="No patrol routes to show yet. Give a squad one in Edit the world, Actors.";return
	var parts := [];parts.resize(Mesh.ARRAY_MAX);parts[Mesh.ARRAY_VERTEX]=points
	var made := ArrayMesh.new();made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,parts);mesh=made

func stretch(points: PackedVector3Array,a: Array,b: Array) -> void:
	var steps := clampi(int(Vector2(b[0]-a[0],b[2]-a[2]).length()/3.0),1,400);var before := on_ground(a)
	for i in range(1,steps+1):
		var t := float(i)/steps;var here := on_ground([lerpf(a[0],b[0],t),0,lerpf(a[2],b[2],t)]);var up := Ring.up_at(here)
		var side := (here-before).cross(up).normalized()*WIDTH*.5;var lift := up*.35
		for corner in [before-side,here-side,here+side,before-side,here+side,before+side]: points.append(corner+lift)
		before=here

## A thin upright arrowhead over each waypoint.
func post(points: PackedVector3Array,at: Vector3) -> void:
	var frame := Ring.tangent_basis(at,0);var up := Ring.up_at(at)
	for side in [frame.x,frame.z]:
		for corner in [at+up*.4,at+up*3.0+side*.7,at+up*3.0-side*.7]: points.append(corner)
