extends Node
const Ring=preload("res://world/terrain_drive_ring.gd")
const Definitions=preload("res://world/wilderness_tree_variants.gd")
const Policy=preload("res://world/wilderness_tree_distribution.gd")
const RarePlan=preload("res://world/wilderness_rare_tree_plan.gd")
const Rare=preload("res://world/wilderness_rare_tree_variants.gd")
var manager: Node
var distribution=Policy.new()
var rare_plan=RarePlan.new()
var rare_pools=preload("res://world/wilderness_rare_tree_pools.gd").new()
var paint_policy=preload("res://world/wilderness_rare_tree_paint.gd").new()
var rare_control: SpinBox
var planned_rate=-1.0
var population=0
var tree_clusters: Array=[]
var weight_controls: Array[SpinBox]=[]
var percentages: Array[Label]=[]
var secondary_control: CheckBox
var notice: Label
var counts: Array[int]=[]
var rebuilding=false
func setup(owner_manager: Node):
	manager=owner_manager;assert(distribution.configure(Definitions.DEFINITIONS))
	distribution.configure_path(manager.arena.painted_trees.store.path,manager.arena.source.identity)
	if FileAccess.file_exists(distribution.path):distribution.load_saved()
	rare_pools.manager=manager;paint_policy.regular=distribution
	manager.arena.painted_trees.variant_distribution=paint_policy

func register_source(node: MultiMeshInstance3D, site_index: int):
	var parent=node.get_parent();var body: StaticBody3D
	var siblings=parent.get_children()
	for i in range(node.get_index()+1,siblings.size()):
		if siblings[i] is MultiMeshInstance3D:break
		if siblings[i] is StaticBody3D and siblings[i].collision_layer==2:body=siblings[i];break
	var transforms=[];var points=[];var colors=[];var custom=[];var low=Vector2(INF,INF);var high=Vector2(-INF,-INF);var root_bounds=AABB()
	for i in node.multimesh.instance_count:
		var pose=node.multimesh.get_instance_transform(i);transforms.append(pose)
		root_bounds=AABB(pose.origin,Vector3.ZERO) if i==0 else root_bounds.expand(pose.origin)
		var at=Ring.coordinates(node.to_global(pose.origin));var p=Vector2(at.x,at.z);points.append(p);low=low.min(p);high=high.max(p)
		if node.multimesh.use_colors:colors.append(node.multimesh.get_instance_color(i))
		if node.multimesh.use_custom_data:custom.append(node.multimesh.get_instance_custom_data(i))
	if body:body.set_meta("forest_owned_body",true);body.set_meta("forest_bounds",Rect2(low,high-low).grow(2))
	var record={"parent":parent,"transform":node.transform,"transforms":transforms,"points":points,"colors":colors,"custom":custom,"center":(low+high)*.5,"bounds":Rect2(low,high-low).grow(2),"lod_bounds":root_bounds,"site":site_index,"body":body,"nodes":[]}
	tree_clusters.append(record);node.free()
	if manager.wind_variants.size()<22:build_cluster(record)

func finalize_sources():
	if manager.wind_variants.size()<22:return
	replan_rares()
	for cluster in tree_clusters:build_cluster(cluster)
	rare_pools.update_lods(true)

func replan_rares():
	var points: Array[Vector2]=[];var regions={};var painted_rare=0
	rare_plan.external.clear()
	for cluster in tree_clusters:
		# Corridor trees must not reshuffle the rare trees already in the landscapes.
		if cluster.get("regular_only",false):continue
		for point in cluster.points:points.append(point);regions[RarePlan.key_for(point)]=cluster.site
	var painted: Array=manager.arena.painted_trees.store.records
	for record in painted:
		for i in Rare.DEFINITIONS.size():
			if record.species==Rare.DEFINITIONS[i].id:
				rare_plan.external.append({"point":Vector2(record.x,record.z),"variant":i+10});painted_rare+=1;break
	population=points.size()+painted.size()
	var target=maxi(0,roundi(population*distribution.rare_rate)-painted_rare)
	rare_plan.build(points,0x4f444454,float(target)/maxi(1,points.size()),regions)
	planned_rate=distribution.rare_rate
	paint_policy.natural=rare_plan.assignments.duplicate();paint_policy.sync_painted(painted)
	print("WILDERNESS_RARE_FOREST ",JSON.stringify({"overall":population,"painted_rare":painted_rare,"plan":rare_plan.report}))

func update_rare_masks(backend: Node, cuts: Array):rare_pools.update_masks(backend,cuts)

func build_cluster(cluster: Dictionary):
	var groups={}
	for i in cluster.transforms.size():
		var rare_variant=rare_plan.pick(cluster.points[i])
		if rare_variant>=10:
			rare_pools.add(cluster,i,rare_variant);continue
		var variant=distribution.pick_in_cluster(cluster.points[i],cluster.center,9102026)
		if not groups.has(variant):groups[variant]=[]
		groups[variant].append(i)
	for variant in groups:
		var draw=MultiMeshInstance3D.new();draw.name="TreeVariant_"+str(variant);draw.physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF;cluster.parent.add_child(draw);draw.transform=cluster.transform
		var mm=MultiMesh.new();mm.transform_format=MultiMesh.TRANSFORM_3D;mm.use_colors=not cluster.colors.is_empty();mm.use_custom_data=not cluster.custom.is_empty()
		mm.mesh=manager.wind_variants[variant][3];mm.instance_count=groups[variant].size();draw.multimesh=mm
		var authored=[]
		for j in groups[variant].size():
			var index: int=groups[variant][j];mm.set_instance_transform(j,cluster.transforms[index])
			authored.append(cluster.transforms[index])
			if mm.use_colors:mm.set_instance_color(j,cluster.colors[index])
			if mm.use_custom_data:mm.set_instance_custom_data(j,cluster.custom[index])
		draw.extra_cull_margin=12;draw.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;draw.physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF
		draw.set_meta("forest_shared_body",cluster.body);draw.set_meta("forest_bounds",cluster.bounds);draw.set_meta("tree_variant",variant)
		draw.set_meta("forest_authored_transforms",authored)
		cluster.nodes.append(draw);manager.tree_batches.append({"node":draw,"species":variant,"lod":3,"lod_bounds":cluster.lod_bounds})

func apply_distribution() -> bool:
	var backend: Node=manager.arena.get("showcase_edits")
	if backend and backend.busy():distribution.notice="Finish the terrain update before changing tree weights.";refresh_notice();return false
	if backend:backend.restore_vegetation_masks()
	rebuilding=true
	for cluster in tree_clusters:
		for node in cluster.nodes:node.free()
		cluster.nodes.clear()
	manager.tree_batches.clear()
	rare_pools.clear()
	if planned_rate!=distribution.rare_rate and manager.wind_variants.size()>=22:replan_rares()
	for cluster in tree_clusters:build_cluster(cluster)
	rare_pools.update_lods(true)
	if backend:backend.refresh_scatter();backend.update_vegetation()
	rebuilding=false;refresh_notice();return true

func apply_controls() -> bool:
	var values=[]
	for control in weight_controls:values.append(control.value)
	var old=distribution.weights
	var old_mix: bool=distribution.secondary_mix
	var old_rate: float=distribution.rare_rate
	if not distribution.set_weights(values):refresh_notice();return false
	distribution.set_secondary_mix(secondary_control.button_pressed)
	distribution.rare_rate=rare_control.value/100.0
	if (old!=distribution.weights or old_mix!=distribution.secondary_mix or old_rate!=distribution.rare_rate) and not apply_distribution():
		var message=distribution.notice;distribution.set_weights(old);distribution.set_secondary_mix(old_mix);distribution.rare_rate=old_rate;distribution.notice=message;refresh_notice();return false
	refresh_notice()
	return true

func refresh_notice():
	if not notice:return
	var chances=distribution.percentages()
	for i in percentages.size():percentages[i].text="%.1f%%" % chances[i]
	notice.text=distribution.notice+"\nWeights choose the regular dominant shape in each grove.\n"+("12% use a secondary regular shape." if distribution.secondary_mix else "One regular model per patch keeps rendering cost lower.")+"\nRare trees: %d / %d overall; 12 equally weighted shapes.\nSpacing: same model 350 m; family 150 m; any rare tree 50 m.\nExisting painted species stay fixed." % [rare_plan.assignments.size()+rare_plan.external.size(),population]
	if not rare_plan.report.get("complete",true):notice.text+="\nSpacing limits prevented the full requested rare quota."

func build_ui():
	var scroll=ScrollContainer.new();scroll.name="Trees";manager.arena.cloud_review.tabs.add_child(scroll)
	var page=VBoxContainer.new();page.size_flags_horizontal=Control.SIZE_EXPAND_FILL;scroll.add_child(page)
	var heading=Label.new();heading.text="Ten regular shapes + twelve rare silhouettes";page.add_child(heading)
	var rare_row=HBoxContainer.new();page.add_child(rare_row)
	var rare_label=Label.new();rare_label.text="Rare trees overall";rare_label.custom_minimum_size.x=205;rare_row.add_child(rare_label)
	rare_control=SpinBox.new();rare_control.min_value=0;rare_control.max_value=5;rare_control.step=.5;rare_control.suffix="%";rare_control.value=distribution.rare_rate*100;rare_row.add_child(rare_control)
	secondary_control=CheckBox.new();secondary_control.text="Mix a second shape within each grove (higher rendering cost)";secondary_control.button_pressed=distribution.secondary_mix;page.add_child(secondary_control)
	for i in Definitions.DEFINITIONS.size():
		var row=HBoxContainer.new();page.add_child(row)
		var label=Label.new();label.text=Definitions.DEFINITIONS[i].name;label.custom_minimum_size.x=205;row.add_child(label)
		var control=SpinBox.new();control.min_value=0;control.max_value=1000;control.step=1;control.value=distribution.weights[i];row.add_child(control);weight_controls.append(control)
		var chance=Label.new();chance.custom_minimum_size.x=65;row.add_child(chance);percentages.append(chance)
	var buttons=HBoxContainer.new();page.add_child(buttons)
	var apply=Button.new();apply.text="Apply weights";buttons.add_child(apply);apply.pressed.connect(apply_controls)
	var save=Button.new();save.text="Save weights";buttons.add_child(save);save.pressed.connect(func():
		if apply_controls():distribution.save()
		refresh_notice())
	var reset=Button.new();reset.text="Reset defaults";buttons.add_child(reset);reset.pressed.connect(func():
		var backend=manager.arena.get("showcase_edits")
		if backend and backend.busy():distribution.notice="Finish the terrain update before changing tree weights.";refresh_notice();return
		distribution.reset_defaults()
		rare_control.value=distribution.rare_rate*100
		secondary_control.button_pressed=distribution.secondary_mix
		for i in weight_controls.size():weight_controls[i].value=distribution.weights[i]
		apply_distribution())
	notice=Label.new();notice.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;page.add_child(notice);refresh_notice()
