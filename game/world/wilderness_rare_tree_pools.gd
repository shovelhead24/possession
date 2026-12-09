extends RefCounted
# Rare silhouettes pool across groves, retaining each original root and pose.
var manager: Node
var records: Array=[]
var pools={}
func clear():
	for draw in pools.values():
		if is_instance_valid(draw):draw.free()
	pools.clear();records.clear()
func add(cluster: Dictionary, index: int, variant: int):
	records.append({"site":cluster.parent,"pose":cluster.transform*cluster.transforms[index],"point":cluster.points[index],"variant":variant,"hidden":false,"lod":-1,"color":cluster.colors[index] if not cluster.colors.is_empty() else Color.WHITE,"custom":cluster.custom[index] if not cluster.custom.is_empty() else Color.WHITE})
func update_lods(force=false):
	var changed=force
	for record in records:
		var distance=manager.arena.camera.global_position.distance_to(record.site.to_global(record.pose.origin))
		var lod=2 if distance<=220 else (5 if distance<260 else (3 if distance<1800 else 4))
		if lod!=record.lod:record.lod=lod;changed=true
	if changed:rebuild()
func update_masks(backend: Node, cuts: Array):
	var changed=false
	for record in records:
		var hidden=backend.affects_point(cuts,Vector3(record.point.x,0,record.point.y))
		if record.hidden!=hidden:record.hidden=hidden;changed=true
	if changed:rebuild()
func rebuild():
	var groups={}
	for record in records:
		if record.hidden or record.lod<0:continue
		var key="%d/%d/%d" % [record.site.get_instance_id(),record.variant,record.lod]
		if not groups.has(key):groups[key]=[]
		groups[key].append(record)
	for draw in pools.values():draw.visible=false
	for key in groups:
		var group: Array=groups[key];var first: Dictionary=group[0];var draw: MultiMeshInstance3D
		if pools.has(key):draw=pools[key]
		else:
			draw=MultiMeshInstance3D.new();draw.name="RareTrees_"+str(first.variant)+"_LOD"+str(first.lod)
			draw.set_meta("forest_rare_pool",true);draw.physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF
			draw.extra_cull_margin=12;draw.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			first.site.add_child(draw);pools[key]=draw
		var levels: Array=manager.wind_variants[first.variant]
		var mm=MultiMesh.new();mm.transform_format=MultiMesh.TRANSFORM_3D;mm.use_colors=true;mm.use_custom_data=true
		mm.mesh=levels[3].get_meta("wilderness_transition",levels[2]) if first.lod==5 else levels[first.lod]
		mm.instance_count=group.size()
		for i in group.size():mm.set_instance_transform(i,group[i].pose);mm.set_instance_color(i,group[i].color);mm.set_instance_custom_data(i,group[i].custom)
		draw.multimesh=mm;draw.visible=true
func statistics() -> Dictionary:
	var active=0;var hidden=0;var visible=0
	for draw in pools.values():
		if draw.visible:active+=1
		if draw.is_visible_in_tree():visible+=1
	for record in records:
		if record.hidden:hidden+=1
	return {"registered":records.size(),"hidden":hidden,"active_pools":active,"visible_pools":visible,"allocated_pools":pools.size()}
