extends Node3D
const Parts=preload("res://world/forge_parts.gd")
const Store=preload("res://world/forge_store.gd")
const Ring=preload("res://world/terrain_drive_ring.gd")
const Door=preload("res://world/forge_door.gd")
const CELL := 128.0
var store := Store.new()
var arena: Node3D
var cells := {}
var by_id := {}
var batches := {}
var uploaded := {}
var bodies := {}
var materials: Array[StandardMaterial3D]=[]
var glass_materials: Array[StandardMaterial3D]=[]
var render_meshes := {}
var rock_materials := {}
var revision := -1
var clock := 0.0
var last_camera := Vector3(INF,INF,INF)
var hidden_ids: Array=[]
var last_hidden := []
var active_count := 0
var update_ms := 0.0
var collision_queue: Array=[]
var doors := {}
var door_states := {}
var visible_doors := {}
var door_prompt := ""
var prompt_label: Label

func terrain_ready(point: Vector3) -> bool:
	var stream: Node=arena.get("streamer")
	if stream:return stream.ready_at(point)
	var at := Ring.coordinates(point)
	return arena.tile_entries.has(Vector2i(floori(at.x/200),floori(at.z/200)))

func retire_door(id: int, remember := true) -> void:
	if not doors.has(id):return
	var node: Node3D=doors[id]
	if remember:door_states[id]=[node.open_amount,node.target_open]
	else:door_states.erase(id)
	node.free();doors.erase(id)

func ensure_door(record: Dictionary) -> Node3D:
	if not doors.has(record.id):
		var node=Door.new();add_child(node);node.transform=Store.pose(record)
		node.setup(record.kind,materials[record.finish],record.id);node.set_collision_enabled(false)
		if door_states.has(record.id):node.restore_state(door_states[record.id][0],door_states[record.id][1])
		doors[record.id]=node
	var door: Node3D=doors[record.id]
	var target := Store.pose(record)
	if door.transform!=target:door.transform=target
	if door.get_meta("forge_finish",-1)!=record.finish:
		door.set_material(materials[record.finish]);door.set_meta("forge_finish",record.finish)
	return door

func excluded_rids(ids: Array) -> Array[RID]:
	var result: Array[RID]=[]
	for id in ids:
		if bodies.has(id):result.append(bodies[id].get_rid())
		if doors.has(id):result.append_array(doors[id].collision_rids())
	return result

static func door_ray_distance(pose: Transform3D, origin: Vector3, direction: Vector3, reach: float, far_exit := false) -> float:
	var local=pose.affine_inverse()*origin;var ray=pose.basis.inverse()*direction
	var low=Vector3(-1.15,-1.5,-.3);var high=Vector3(1.15,1.05,.3)
	var near=0.0;var far=reach
	for axis in 3:
		if absf(ray[axis])<.000001:
			if local[axis]<low[axis] or local[axis]>high[axis]:return INF
			continue
		var a=(low[axis]-local[axis])/ray[axis];var b=(high[axis]-local[axis])/ray[axis]
		near=maxf(near,minf(a,b));far=minf(far,maxf(a,b))
		if near>far:return INF
	return far if far_exit else near

func aimed_door() -> Node3D:
	if doors.is_empty():return null
	if not arena.ready_to_play or not arena.loading.dismissed or arena.editor.opened or arena.vehicle_kit.menu.opened:return null
	if not arena.on_foot or not arena.on_foot.active:return null
	var review: Node=arena.get("cloud_review")
	if review and review.dialog.visible:return null
	var origin: Vector3=arena.camera.global_position;var direction: Vector3=-arena.camera.global_basis.z
	var nearest=3.5;var target: Node3D
	for id in doors:
		if id in hidden_ids:continue
		var node: Node3D=doors[id]
		var distance=door_ray_distance(node.global_transform,origin,direction,nearest)
		if distance>=nearest:continue
		# Probe the whole aperture, excluding its frame and moving leaves.
		# Even a thin wall overlapping a phased doorway must occlude use.
		var exit_distance=door_ray_distance(node.global_transform,origin,direction,nearest,true)
		var query=PhysicsRayQueryParameters3D.create(origin,origin+direction*(exit_distance+.02),3)
		var ignored=excluded_rids([id]);ignored.append(arena.on_foot.get_rid());query.exclude=ignored
		var hit=get_world_3d().direct_space_state.intersect_ray(query)
		if not hit.is_empty():continue
		nearest=distance;target=node
	return target

func try_use_door() -> bool:
	var node=aimed_door()
	if not node:return false
	node.toggle();return true

func handle_input(event: InputEvent) -> bool:
	if not event is InputEventKey or not event.pressed or event.echo or event.keycode!=KEY_F or event.ctrl_pressed or event.alt_pressed:return false
	var focused=arena.get_viewport().gui_get_focus_owner()
	if is_instance_valid(focused) and focused.is_visible_in_tree():return false
	return try_use_door()

func origin_shifted(delta: Vector3):
	last_camera=Vector3.INF;uploaded.clear()
	if has_meta("weapon_geometry"):remove_meta("weapon_geometry")

func setup(owner_arena: Node3D) -> void:
	arena=owner_arena;physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF
	store.base=arena.source.identity
	store.path=OS.get_user_data_dir().get_base_dir().path_join("Rebuild Demo/construction.json")
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--forge-file="): store.path=arg.trim_prefix("--forge-file=")
	for color in Parts.COLORS:
		var material := StandardMaterial3D.new();material.albedo_color=color;material.roughness=.85
		materials.append(material)
		var glass := StandardMaterial3D.new();glass.albedo_color=Color(color,.28);glass.roughness=.15
		glass.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA;glass.cull_mode=BaseMaterial3D.CULL_DISABLED
		glass_materials.append(glass)
	store.load_saved(true);reindex()
	var layer := CanvasLayer.new();add_child(layer)
	var screen := Control.new();screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);screen.mouse_filter=Control.MOUSE_FILTER_IGNORE;layer.add_child(screen)
	prompt_label=Label.new();screen.add_child(prompt_label);prompt_label.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	prompt_label.offset_left=-300;prompt_label.offset_right=300;prompt_label.offset_top=-104;prompt_label.offset_bottom=-60
	prompt_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;prompt_label.mouse_filter=Control.MOUSE_FILTER_IGNORE
	prompt_label.add_theme_font_size_override("font_size",18);prompt_label.add_theme_color_override("font_shadow_color",Color.BLACK)
	prompt_label.add_theme_constant_override("shadow_offset_x",2);prompt_label.add_theme_constant_override("shadow_offset_y",2);prompt_label.hide()

static func collision_stamp(record: Dictionary) -> String:
	return JSON.stringify([record.kind,record.p,record.b])

func reindex() -> void:
	cells.clear();by_id.clear()
	for record in store.records:
		var key := Vector2i(floori(record.p[0]/CELL),floori(record.p[2]/CELL))
		if not cells.has(key): cells[key]=[]
		cells[key].append(record.id);by_id[record.id]=record
	revision=store.revision
	for id in bodies.keys():
		if not by_id.has(id) or bodies[id].get_meta("forge_stamp","")!=collision_stamp(by_id[id]):
			bodies[id].free();bodies.erase(id)
	for id in doors.keys():
		if not by_id.has(id) or not Parts.is_door(by_id[id].kind) or doors[id].get_meta("forge_kind","")!=by_id[id].kind:retire_door(id,false)
	for id in door_states.keys():
		if not by_id.has(id):door_states.erase(id)
	last_camera=Vector3(INF,INF,INF)

func nearby(point: Vector3, radius: float) -> Array:
	var coord := Ring.coordinates(point);var result := [];var visited := {}
	var c := Vector2(coord.x,coord.z);var low := Vector2i(((c-Vector2.ONE*radius)/CELL).floor());var high := Vector2i(((c+Vector2.ONE*radius)/CELL).floor())
	for x in range(low.x,high.x+1):
		for z in range(low.y,high.y+1):
			# Search both seam images: ring circumference is not a cell multiple.
			for shift in [0.0,-3000000.0,3000000.0]:
				var key := Vector2i(floori((x*CELL+shift)/CELL),z)
				for offset in [0,1] if shift!=0 else [0]:
					for id in cells.get(key+Vector2i(offset,0),[]):
						if not visited.has(id): result.append(id);visited[id]=true
	return result

func _physics_process(delta: float) -> void:
	if not arena or not arena.ready_to_play: return
	clock-=delta
	if clock<=0:
		clock=.2
		var started := Time.get_ticks_usec()
		if revision!=store.revision: reindex()
		var camera: Vector3=arena.camera.global_position
		if camera.distance_squared_to(last_camera)>4 or hidden_ids!=last_hidden:
			update_visuals(camera);last_camera=camera;last_hidden=hidden_ids.duplicate()
		update_collision(camera)
		var target=aimed_door()
		door_prompt=("F / X: Close door" if target.target_open else "F / X: Open door") if target else ""
		if target and target.blocked:door_prompt=target.blocked_notice+" · "+door_prompt
		if prompt_label:
			prompt_label.text=door_prompt
			var hud: CanvasItem=arena.get("hud")
			prompt_label.visible=not door_prompt.is_empty() and (not hud or hud.visible)
		update_ms=(Time.get_ticks_usec()-started)/1000.0
	for i in mini(12,collision_queue.size()):
		var id: int=collision_queue.pop_front()
		if not bodies.has(id) and by_id.has(id) and id not in hidden_ids: create_body(by_id[id])

func update_visuals(camera: Vector3) -> void:
	var groups := {};active_count=0
	visible_doors.clear()
	for id in nearby(camera,700):
		if id in hidden_ids: continue
		var record: Dictionary=by_id[id];var transform := Store.pose(record)
		var distance := transform.origin.distance_to(camera)
		if distance>650: continue
		if Parts.is_door(record.kind):
			visible_doors[id]=true;ensure_door(record).set_shadows_enabled(distance<140);active_count+=1;continue
		var cell := Vector2i(floori(record.p[0]/CELL),floori(record.p[2]/CELL))
		var key := "%s/%s/%s/%s" % [cell,record.kind,record.finish,int(distance<140)]
		if not groups.has(key): groups[key]={"record":record,"shadow":distance<140,"poses":[]}
		groups[key].poses.append(transform);active_count+=1
	for key in batches.keys():
		if not groups.has(key): batches[key].free();batches.erase(key);uploaded.erase(key)
	for key in groups:
		var group: Dictionary=groups[key]
		if not batches.has(key):
			var node := MultiMeshInstance3D.new();node.multimesh=MultiMesh.new();node.multimesh.transform_format=MultiMesh.TRANSFORM_3D
			var part=Parts.get_part(group.record.kind)
			if part.get("catalogue",false):node.multimesh.mesh=render_mesh(group.record.kind,group.record.finish)
			else:node.multimesh.mesh=part.mesh;node.material_override=materials[group.record.finish]
			node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON if group.shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(node);batches[key]=node
		if uploaded.get(key,[])==group.poses: continue
		batches[key].position=Vector3.ZERO
		uploaded[key]=group.poses
		var mm: MultiMesh=batches[key].multimesh;mm.instance_count=group.poses.size()
		for i in group.poses.size(): mm.set_instance_transform(i,group.poses[i])

func render_mesh(kind: String, finish: int) -> Mesh:
	var key=kind+"/"+str(finish)
	if render_meshes.has(key):return render_meshes[key]
	var part=Parts.get_part(kind);var mesh: ArrayMesh=part.mesh.duplicate()
	for i in part.slots.size():
		mesh.surface_set_material(i,glass_materials[finish] if part.slots[i]=="glass" else materials[finish])
	if kind=="reach_grid":
		var guide=StandardMaterial3D.new();guide.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		guide.albedo_color=Color(Color(.12,.5,1) if finish==0 else Parts.COLORS[finish],.45)
		guide.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA;guide.cull_mode=BaseMaterial3D.CULL_DISABLED
		for i in part.slots.size():mesh.surface_set_material(i,guide)
	if kind.begins_with("reach_rock_"):
		if not rock_materials.has(finish):
			var rock=StandardMaterial3D.new();rock.roughness=.95
			rock.albedo_texture=load("res://world/materials/nature/rock_boulder_dry_diffuse.jpg")
			rock.uv1_triplanar=true;rock.uv1_triplanar_sharpness=4;rock.uv1_scale=Vector3.ONE*.22
			rock.albedo_color=Color(.9,.88,.85) if finish==0 else Parts.COLORS[finish]
			rock_materials[finish]=rock
		for i in part.slots.size():mesh.surface_set_material(i,rock_materials[finish])
	render_meshes[key]=mesh;return mesh

func update_collision(camera: Vector3) -> void:
	var anchors: Array=[arena.vehicle_kit.car.global_position]
	if arena.on_foot and arena.on_foot.active: anchors.append(arena.on_foot.global_position)
	var editor_open: bool=arena.editor and arena.editor.opened
	if editor_open: anchors.append(camera)
	var wanted := {}
	for anchor in anchors:
		var radius := 220.0 if editor_open and anchor==camera else 120.0
		for id in nearby(anchor,radius+20):
			if id in hidden_ids: continue
			var record: Dictionary=by_id[id];var p := Store.pose(record).origin
			if p.distance_squared_to(anchor)<radius*radius and terrain_ready(p): wanted[id]=true
	for id in bodies.keys():
		if not wanted.has(id): bodies[id].free();bodies.erase(id)
	collision_queue.clear()
	for id in wanted:
		if Parts.is_door(by_id[id].kind):ensure_door(by_id[id])
		elif not bodies.has(id):collision_queue.append(id)
	for id in doors.keys():
		if id in hidden_ids or (not visible_doors.has(id) and not wanted.has(id)):
			retire_door(id);continue
		doors[id].visible=visible_doors.has(id)
		doors[id].set_collision_enabled(wanted.has(id))

func create_body(record: Dictionary) -> void:
	if Parts.is_door(record.kind):ensure_door(record).set_collision_enabled(true);return
	var body := StaticBody3D.new();body.collision_layer=2;body.collision_mask=3;body.set_meta("forge_id",record.id);body.set_meta("forge_stamp",collision_stamp(record))
	for piece in Parts.get_part(record.kind).pieces:
		if not piece.get("solid",true):continue
		var shape := CollisionShape3D.new();shape.shape=piece.shape;shape.transform=piece.pose;body.add_child(shape)
	add_child(body);body.transform=Store.pose(record);bodies[record.id]=body

func ray_pick(excluded: Array=[]) -> Dictionary:
	var mouse := arena.get_viewport().get_mouse_position()
	var origin: Vector3=arena.camera.project_ray_origin(mouse)
	var direction: Vector3=arena.camera.project_ray_normal(mouse)
	var query := PhysicsRayQueryParameters3D.create(origin,origin+direction*220,3)
	var ignored=excluded_rids(excluded)
	query.exclude=ignored
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty(): hit["id"]=int(hit.collider.get_meta("forge_id",0))
	return hit

func clear_placement(items: Array, excluded: Array) -> bool:
	var ignored=excluded_rids(excluded)
	for item in items:
		for piece in Parts.get_part(item.kind).pieces:
			if not piece.get("solid",true):continue
			var query := PhysicsShapeQueryParameters3D.new();query.shape=piece.shape
			query.transform=Store.pose(item)*piece.pose
			query.transform.basis=query.transform.basis.scaled(Vector3.ONE*.995)
			query.collision_mask=3;query.exclude=ignored;query.margin=0
			if not get_world_3d().direct_space_state.intersect_shape(query,1).is_empty(): return false
	return true

func status() -> String:
	return "Construction: %d parts / %d visible / %d batches / %d static colliders / %d doors · F1 → Construction" % [store.records.size(),active_count,batches.size(),bodies.size(),doors.size()]




func refresh_geometry() -> void:
	Parts.cache.clear()
	Parts.NAMES=Parts.all_names()
	render_meshes.clear()
	rock_materials.clear()
	for node in batches.values(): node.free()
	for body in bodies.values(): body.free()
	for id in doors.keys():retire_door(id)
	visible_doors.clear()
	batches.clear();uploaded.clear();bodies.clear();collision_queue.clear()
	reindex();update_visuals(arena.camera.global_position);update_collision(arena.camera.global_position)
	# Rebuild the previously resident support before returning to simulation.
	for id in collision_queue:
		if by_id.has(id): create_body(by_id[id])
	collision_queue.clear()

func overlapping_snap_target(pose: Transform3D, size: Vector3, excluded: Array, camera: Vector3) -> Dictionary:
	var best := INF;var result := {}
	for id in nearby(pose.origin,size.length()*.5+30.0):
		if id in excluded or not by_id.has(id): continue
		var record: Dictionary=by_id[id];var target := Store.pose(record);var target_size: Vector3=Parts.get_part(record.kind).size
		if not Parts.boxes_overlap(pose,size,target,target_size): continue
		var local := target.basis.inverse()*(pose.origin-target.origin)
		var normalized := local/(target_size*.5)
		var axis := normalized.abs().max_axis_index()
		var normal := target.basis[axis]*(1 if local[axis]>=0 else -1)
		var face := Parts.face_center(target,target_size,normal)
		var distance := camera.distance_squared_to(face)
		if distance>=best: continue
		best=distance;result={"id":id,"position":pose.origin,"normal":normal}
	return result
