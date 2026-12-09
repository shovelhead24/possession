extends Node3D
## A placed door's stationary frame and synchronized moving leaves.
## Layout identity/pose are owned by ForgeWorld; open state is runtime state.
const OPEN_SECONDS=0.8
var kind="door_sliding"
var forge_id=0
var open_amount=0.0
var target_open=false
var blocked=false
var blocked_notice=""
var frame: StaticBody3D
var leaves: Array[AnimatableBody3D]=[]
var leaf_shapes: Array[CollisionShape3D]=[]
var leaf_visuals: Array[MeshInstance3D]=[]
var main_visuals: Array[MeshInstance3D]=[]
var indicator_material: StandardMaterial3D
var base_material: StandardMaterial3D
var collision_enabled=false
var shadows_enabled=true

func _ready() -> void:
	set_meta("floating_origin_root",true)
	physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF
	set_physics_process(absf(open_amount-float(target_open))>.0001)

func setup(door_kind: String, material: StandardMaterial3D, id: int) -> void:
	assert(door_kind in ["door_sliding","door_hinged"])
	kind=door_kind;forge_id=id;set_meta("forge_kind",kind);set_meta("forge_id",id)
	name="ForgeDoor_"+str(id)
	frame=StaticBody3D.new();frame.collision_layer=0;frame.collision_mask=0;tag_body(frame);add_child(frame)
	for item in [[Vector3(1,3,.25),Vector3(-1.5,0,0)],[Vector3(1,3,.25),Vector3(1.5,0,0)],[Vector3(2,.5,.25),Vector3(0,1.25,0)]]:
		add_box(frame,item[0],item[1],material,true)
	var trim=StandardMaterial3D.new();trim.albedo_color=Color(.08,.10,.12);trim.roughness=.75
	# Recessed jambs and a header make the moving aperture legible from either side.
	for side in [-1.0,1.0]:
		add_box(frame,Vector3(.08,2.5,.32),Vector3(side*1.02,-.25,0),trim,false)
	add_box(frame,Vector3(2.1,.08,.32),Vector3(0,1.02,0),trim,false)
	if kind=="door_sliding":
		for i in 2:
			var leaf=add_leaf(Vector3(.98,2.4,.14),Vector3.ZERO)
			for side in [-1.0,1.0]:
				add_box(leaf,Vector3(.04,1.5,.025),Vector3(0,0,side*.085),trim,false)
	else:
		var leaf=add_leaf(Vector3(1.94,2.4,.16),Vector3(.97,0,0))
		for side in [-1.0,1.0]:
			add_box(leaf,Vector3(.06,.32,.08),Vector3(1.70,-.05,side*.115),trim,false)
	indicator_material=StandardMaterial3D.new();indicator_material.emission_enabled=true;indicator_material.roughness=.65
	for side in [-1.0,1.0]:add_box(frame,Vector3(.42,.08,.025),Vector3(0,1.27,side*.14),indicator_material,false)
	set_material(material)
	merge_visuals(frame)
	for leaf in leaves:merge_visuals(leaf)
	apply_amount();update_indicator();set_physics_process(absf(open_amount-float(target_open))>.0001)

func merge_visuals(parent: Node3D) -> void:
	# Keep detail without a draw per box. Motion still uses one body per leaf.
	var groups={};var originals=[]
	for child in parent.get_children():
		if not child is MeshInstance3D:continue
		var key=child.material_override.get_instance_id()
		if not groups.has(key):
			var surface=SurfaceTool.new();surface.begin(Mesh.PRIMITIVE_TRIANGLES)
			groups[key]={"surface":surface,"material":child.material_override,"main":false,"leaf":false}
		var group: Dictionary=groups[key]
		group.surface.append_from(child.mesh,0,child.transform)
		group.main=group.main or child in main_visuals;group.leaf=group.leaf or child in leaf_visuals
		originals.append(child)
	for child in originals:main_visuals.erase(child);leaf_visuals.erase(child);child.free()
	for group in groups.values():
		var visual=MeshInstance3D.new();visual.mesh=group.surface.commit();visual.material_override=group.material;parent.add_child(visual)
		visual.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows_enabled else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if group.main:main_visuals.append(visual)
		if group.leaf:leaf_visuals.append(visual)

func tag_body(body: CollisionObject3D) -> void:
	body.set_meta("forge_id",forge_id);body.set_meta("forge_kind",kind)

func add_box(parent: Node3D, size: Vector3, point: Vector3, material: Material, solid: bool) -> MeshInstance3D:
	var visual=MeshInstance3D.new();var mesh=BoxMesh.new();mesh.size=size;visual.mesh=mesh
	visual.material_override=material;visual.position=point;parent.add_child(visual)
	if solid:
		var collision=CollisionShape3D.new();var shape=BoxShape3D.new();shape.size=size
		collision.shape=shape;collision.position=point;parent.add_child(collision);main_visuals.append(visual)
	return visual

func add_leaf(size: Vector3, center: Vector3) -> AnimatableBody3D:
	var leaf=AnimatableBody3D.new();leaf.sync_to_physics=false;leaf.collision_layer=0;leaf.collision_mask=0
	tag_body(leaf);add_child(leaf);leaves.append(leaf)
	var visual=add_box(leaf,size,center,base_material,false);main_visuals.append(visual);leaf_visuals.append(visual)
	var collision=CollisionShape3D.new();var shape=BoxShape3D.new();shape.size=size
	collision.shape=shape;collision.position=center;leaf.add_child(collision);leaf_shapes.append(collision)
	return leaf

func set_material(material: StandardMaterial3D) -> void:
	if base_material==material:return
	base_material=material
	for visual in main_visuals:visual.material_override=material

func collision_rids() -> Array[RID]:
	var result: Array[RID]=[]
	if is_instance_valid(frame):result.append(frame.get_rid())
	for leaf in leaves:result.append(leaf.get_rid())
	return result

func set_collision_enabled(enabled: bool) -> void:
	if collision_enabled==enabled:return
	collision_enabled=enabled
	if is_instance_valid(frame):frame.collision_layer=2 if enabled else 0;frame.collision_mask=3 if enabled else 0
	for leaf in leaves:leaf.collision_layer=2 if enabled else 0;leaf.collision_mask=3 if enabled else 0

func set_shadows_enabled(enabled: bool) -> void:
	if shadows_enabled==enabled:return
	shadows_enabled=enabled
	for body in [frame]+leaves:
		if not is_instance_valid(body):continue
		for visual in body.get_children():
			if visual is GeometryInstance3D:
				visual.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON if enabled else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func set_open(opened: bool) -> void:
	target_open=opened;blocked=false;blocked_notice=""
	set_physics_process(absf(open_amount-float(target_open))>.0001)
	update_indicator()

func toggle() -> void:set_open(not target_open)
func is_open() -> bool:return open_amount>=.9999
func is_moving() -> bool:return is_physics_processing() and absf(open_amount-float(target_open))>.0001

func restore_state(amount: float, opened: bool) -> void:
	open_amount=clampf(amount,0,1);target_open=opened;blocked=false;blocked_notice=""
	apply_amount();set_physics_process(absf(open_amount-float(target_open))>.0001);update_indicator()

func leaf_pose(index: int, amount: float) -> Transform3D:
	if kind=="door_sliding":
		var sign_value=-1.0 if index==0 else 1.0
		return Transform3D(Basis.IDENTITY,Vector3(sign_value*(.49+amount),-.25,0))
	return Transform3D(Basis(Vector3.UP,-PI*.5*amount),Vector3(-.97,-.25,0))

func apply_amount() -> void:
	for i in leaves.size():leaves[i].transform=leaf_pose(i,open_amount)

func movement_clear(from_amount: float, to_amount: float) -> bool:
	var space=get_world_3d().direct_space_state
	var excluded=collision_rids()
	for i in leaves.size():
		var query=PhysicsShapeQueryParameters3D.new();query.shape=leaf_shapes[i].shape
		query.exclude=excluded;query.collision_mask=3;query.margin=.012
		var from_pose=global_transform*leaf_pose(i,from_amount)*leaf_shapes[i].transform
		var next_pose=global_transform*leaf_pose(i,to_amount)*leaf_shapes[i].transform
		query.transform=from_pose;query.motion=next_pose.origin-from_pose.origin
		var sweep=space.cast_motion(query)
		if sweep.size()==2 and sweep[0]<.9999:return false
		query.motion=Vector3.ZERO
		# A short angular step plus midpoint/endpoint tests covers the hinge arc;
		# cast_motion alone translates a shape and does not rotate its basis.
		for amount in [lerpf(from_amount,to_amount,.5),to_amount]:
			query.transform=global_transform*leaf_pose(i,amount)*leaf_shapes[i].transform
			if not space.intersect_shape(query,1).is_empty():return false
	return true

func _physics_process(delta: float) -> void:
	var next=move_toward(open_amount,float(target_open),delta/OPEN_SECONDS)
	var steps=maxi(1,ceili(absf(next-open_amount)/(1.5/90.0 if kind=="door_hinged" else .035)))
	var start=open_amount;var safe=start
	for i in range(1,steps+1):
		var proposed=lerpf(start,next,float(i)/steps)
		if collision_enabled and not movement_clear(safe,proposed):
			open_amount=safe;apply_amount();blocked=true
			if not target_open:
				target_open=true;blocked_notice="Door blocked; reopening."
			else:
				blocked_notice="Door blocked.";set_physics_process(false)
			update_indicator();return
		safe=proposed
	open_amount=next;apply_amount()
	if absf(open_amount-float(target_open))<.0001:set_physics_process(false)
	update_indicator()

func update_indicator() -> void:
	if not indicator_material:return
	var colour=Color(.8,.24,.06) if blocked else (Color(.22,.65,.40) if target_open else Color(.18,.45,.65))
	indicator_material.albedo_color=colour;indicator_material.emission=colour*.25
