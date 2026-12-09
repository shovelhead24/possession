extends SceneTree
const Distribution=preload("res://world/wilderness_tree_distribution.gd")
const Definitions=preload("res://world/wilderness_tree_variants.gd")
var failed=false
func _initialize():run.call_deferred()
func check(ok: bool, message: String):
	if not ok:failed=true;push_error(message)
func definitions() -> Array:
	var result=[]
	for i in 10:result.append({"id":"tree_"+str(i),"name":"Tree "+str(i),"weight":float(i+1),"source":i,"profile":{}})
	return result
func configured():
	var result=Distribution.new();check(result.configure(definitions()),"Valid tree definitions rejected");return result
func selection_checks():
	var dist=configured();var twin=configured()
	check(not dist.secondary_mix and not dist.unsaved(),"Secondary trees were not disabled by default")
	var yaw_bins={};var seen={};var height_bins={}
	for i in 3000:
		var coord=Vector2(-50000+i*13.25,-900+(i%123)*7.5)
		var index=dist.pick(coord,29);check(index==twin.pick(coord,29) and index>=0 and index<10,"Tree selection was not deterministic")
		var angle=dist.yaw(coord,29);check(angle>=0 and angle<TAU,"Tree yaw escaped full-turn bounds")
		yaw_bins[floori(angle/TAU*12)]=true;seen[index]=true
		var scale=dist.radius_scale(coord,29);check(scale>=.88 and scale<=1.12,"Tree radius scale escaped its bounds");height_bins[floori((scale-.88)/.24*6)]=true
	check(yaw_bins.size()==12 and seen.size()==10 and height_bins.size()>=6,"Variation did not cover the full yaw/radius/catalogue range")
	var center=Vector2(1234.25,567.5);var pair=dist.pair_for_cluster(center,73);var selected={};var secondary=0
	for i in 300:
		check(dist.pick_in_cluster(Vector2(i*7.25,i*3.5),center,73)==pair.x,"Default grove contained more than one model")
	var mode_revision=dist.revision;var mode_signature=dist.signature()
	check(dist.set_secondary_mix(true) and dist.revision==mode_revision+1 and dist.signature()!=mode_signature and dist.unsaved(),"Secondary mode did not update revision/signature/dirty state")
	check(dist.pair_for_cluster(center,73)==pair,"Secondary mode changed the stable model pair")
	dist.pair_for_cluster(center+Vector2(1000,1000),74)
	check(dist.pair_for_cluster(center,73)==pair,"Pair cache made sampling depend on call order")
	for i in 10000:
		var coord=Vector2(-2000+(i%100)*37.25,500+floori(i/100.0)*29.5)
		var index=dist.pick_in_cluster(coord,center,73);selected[index]=true
		check(index==pair.x or index==pair.y,"A baked cluster exceeded its fixed variant pair")
		secondary+=int(index==pair.y)
	check(selected.size()==2 and secondary>950 and secondary<1450,"Cluster secondary variation was not approximately twelve percent")
	var grove_center=dist.cluster_center(Vector2(1000,2000));var primary=dist.pick_cluster(grove_center)
	for i in 200:
		var coord=grove_center+Vector2((i%20)*9-85,floori(i/20.0)*15-70)
		check(dist.pick_cluster(coord)==primary and dist.cluster_tag(coord)==dist.cluster_tag(grove_center),"A coherent grove changed its primary inside one cell")
	for coord in [Vector2(-1500000,-900),Vector2(1234.25,50.5),Vector2(1499925.5,-300.25)]:
		for shift in [-3000000.0,3000000.0]:
			var mirror=coord+Vector2(shift,0)
			check(dist.cluster_tag(coord)==dist.cluster_tag(mirror) and dist.pick(coord,89)==dist.pick(mirror,89),"Ring-seam selection changed")
			check(dist.pair_for_cluster(coord,89)==dist.pair_for_cluster(mirror,89),"Ring-seam explicit cluster pair changed")
			check(dist.yaw(coord,89)==dist.yaw(mirror,89) and dist.radius_scale(coord,89)==dist.radius_scale(mirror,89),"Ring-seam yaw/radius changed")
	seed(719);var expected=randf();seed(719)
	for i in 100:dist.pick(Vector2(i*5,i*9),i);dist.yaw(Vector2(i,i),i);dist.radius_scale(Vector2(i,i),i)
	check(randf()==expected,"Distribution mutated Godot's global RNG")
	check(dist.pick(Vector2(NAN,0))==-1 and dist.pick_in_cluster(Vector2.ZERO,Vector2(INF,0))==-1,"Invalid coordinates were accepted")
	print("TREE_DISTRIBUTION_SELECTION_PASS deterministic pairs/groves, 12% secondary, yaw/radius, ring seam, no global RNG")
func weight_checks():
	var dist=configured();var counts=PackedInt32Array();counts.resize(10)
	for i in 20000:
		var coord=Vector2(-30000+(i%200)*300,-15000+floori(i/200.0)*300)
		counts[dist.pick_cluster(coord,113)]+=1
	for i in 10:check(absf(float(counts[i])/20000.0-float(i+1)/55)<.014,"Primary grove likelihood does not follow weight "+str(i))
	var one_hot=[0,0,0,0,0,0,100,0,0,0];check(dist.set_weights(one_hot),"Single positive weight rejected")
	dist.set_secondary_mix(true)
	check(dist.pair_for_cluster(Vector2(1234.25,567.5),73)==Vector2i(6,6),"Weight revision did not invalidate the cached pair")
	for i in 1000:
		var coord=Vector2(i*27,-i*13)
		check(dist.pick(coord,i)==6 and dist.pair_for_cluster(coord,i)==Vector2i(6,6),"A zero-weight variant was selected")
	var valid=dist.weights;var revision=dist.revision
	for invalid in [[0,0,0,0,0,0,0,0,0,0],[1,2,3,4,5,6,7,8,9],[-1,1,1,1,1,1,1,1,1,1],[INF,1,1,1,1,1,1,1,1,1],[NAN,1,1,1,1,1,1,1,1,1],["1",1,1,1,1,1,1,1,1,1]]:
		check(not dist.set_weights(invalid) and dist.weights==valid and dist.revision==revision,"Rejected weights changed the active distribution")
	var copy=dist.weights;copy[6]=0;check(dist.weights[6]==100,"Mutable weight getter bypassed validation")
	check(dist.reset_defaults() and dist.weights==configured().weights and not dist.secondary_mix,"Reset defaults failed to restore weights and disable secondary trees")
	var percentages=dist.percentages();var total=0.0
	for value in percentages:total+=value
	check(absf(total-100)<.00001,"UI percentages are not normalized")
	var production=Distribution.new();check(production.configure(Definitions.DEFINITIONS),"The real ten-tree catalogue did not configure")
	check(production.weights==[38.0,24.0,13.0,6.0,5.0,4.0,3.0,3.0,2.0,2.0],"The approved catalogue default weights changed")
	var fir_clusters=0
	for i in 10000:fir_clusters+=int(production.pick_cluster(Vector2((i%100)*300,floori(i/100.0)*300),71)<3)
	check(absf(float(fir_clusters)/10000.0-.75)<.02,"Default primary groves lost the 75/25 fir/pine balance")
	print("TREE_DISTRIBUTION_WEIGHTS_PASS primary frequencies=",counts," zero exclusion and atomic invalid/all-zero rejection")
func persistence_checks():
	var dist=configured()
	var directory=ProjectSettings.globalize_path("res://../../sky-test/tree-distribution-tests")
	check("tree-distribution-tests" in directory,"Persistence fixture path is not isolated")
	DirAccess.make_dir_recursive_absolute(directory)
	var original=directory.path_join("paint-"+str(Time.get_ticks_usec())+".json")
	var sentinel="existing painted-tree fixture stays byte-identical"
	var file=FileAccess.open(original,FileAccess.WRITE);file.store_string(sentinel);file.close()
	check(dist.configure_path(original,"fixture-base") and not FileAccess.file_exists(dist.path),"Configuring a path wrote settings")
	check(not dist.load_saved() and not FileAccess.file_exists(dist.path),"Missing-file load wrote settings")
	check(dist.set_weights([0,1,0,0,0,0,0,0,0,0]) and dist.unsaved(),"Applied weights were not marked unsaved")
	dist.set_secondary_mix(true)
	dist.rare_rate=.04
	check(dist.save() and not dist.unsaved(),"Weight sidecar save failed")
	var copy=configured();copy.configure_path(original,"fixture-base")
	check(copy.load_saved() and copy.weights==dist.weights and copy.secondary_mix and is_equal_approx(copy.rare_rate,.04),"Saved weights/mode/rare quota did not round-trip")
	dist.set_secondary_mix(false);check(dist.unsaved(),"Changing only secondary mode did not mark settings unsaved")
	dist.set_secondary_mix(true);check(not dist.unsaved(),"Restoring the saved mode did not clear dirty state")
	dist.set_weights([1,0,0,0,0,0,0,0,0,0]);check(dist.save() and FileAccess.file_exists(dist.path+".bak"),"Replacing weights did not retain a sidecar backup")
	var preserved=dist.weights
	var document=JSON.parse_string(FileAccess.get_file_as_string(dist.path))
	for field in ["weights","schema","variant_ids","base","secondary_mix","rare_rate"]:
		var invalid=document.duplicate(true)
		if field=="weights":invalid[field]=[0,0,0,0,0,0,0,0,0,0]
		elif field=="schema":invalid[field]=999
		elif field=="variant_ids":invalid[field][0]="unknown-tree"
		elif field=="secondary_mix":invalid[field]="false";invalid.weights=[0,0,1,0,0,0,0,0,0,0]
		elif field=="rare_rate":invalid[field]=.08;invalid.weights=[0,0,1,0,0,0,0,0,0,0]
		else:invalid[field]="wrong-base"
		var text=JSON.stringify(invalid);file=FileAccess.open(dist.path,FileAccess.WRITE);file.store_string(text);file.close()
		check(not dist.load_saved() and dist.weights==preserved and dist.secondary_mix,"Invalid sidecar changed active weights or mode")
		check(FileAccess.get_file_as_string(dist.path)==text,"Invalid load rewrote its source sidecar")
	var legacy=document.duplicate(true);legacy.erase("secondary_mix");legacy.erase("rare_rate")
	file=FileAccess.open(dist.path,FileAccess.WRITE);file.store_string(JSON.stringify(legacy));file.close()
	check(dist.load_saved() and dist.weights==preserved and not dist.secondary_mix and not dist.unsaved() and is_equal_approx(dist.rare_rate,.045),"Older sidecar did not default safely to one model per grove and 4.5% rare")
	check(FileAccess.get_file_as_string(original)==sentinel,"Weight settings modified the painted-tree source file")
	for fixture in [original,dist.path,dist.path+".bak",dist.path+".pending"]:
		if FileAccess.file_exists(fixture):DirAccess.remove_absolute(fixture)
	print("TREE_DISTRIBUTION_PERSISTENCE_PASS weights/mode sidecar, explicit saves, backup, atomic validation, legacy mode default, painted source unchanged")
func run():
	selection_checks();weight_checks();persistence_checks()
	if failed:quit(1);return
	var dist=configured();var started=Time.get_ticks_usec()
	for i in 50000:dist.pick_in_cluster(Vector2(i*3.25,(i%200)*4),Vector2(1000,2000),17)
	print("TREE_DISTRIBUTION_CPU 50000 fixed-cluster samples_ms=",snappedf((Time.get_ticks_usec()-started)/1000.0,.01))
	print("WILDERNESS_TREE_DISTRIBUTION_PASS");quit()
