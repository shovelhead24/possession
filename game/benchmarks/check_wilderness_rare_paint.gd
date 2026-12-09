extends SceneTree
const Bridge=preload("res://world/wilderness_rare_tree_paint.gd")
const Plan=preload("res://world/wilderness_rare_tree_plan.gd")
const Policy=preload("res://world/wilderness_tree_distribution.gd")
const Rare=preload("res://world/wilderness_rare_tree_variants.gd")
var failed=false
func check(ok: bool, message: String):
	if not ok:failed=true;push_error(message)
func _initialize():run.call_deferred()
func run():
	var bridge=Bridge.new();bridge.regular=Policy.new();bridge.regular.configure(preload("res://world/wilderness_tree_variants.gd").DEFINITIONS)
	bridge.natural[Plan.key_for(Vector2(-1499990,0))]=10;bridge.sync_painted([])
	check(not bridge.allows(Vector2(1499990,0),10),"Rare repeat crossed the ring seam")
	check(not bridge.allows(Vector2(-1499890,0),11),"Same-family spacing was ignored")
	check(bridge.allows(Vector2(-1499890,0),13),"Different rare family incorrectly blocked at 100 m")
	check(bridge.allows(Vector2(-1499290,0),10),"Same rare model blocked beyond repeat distance")
	var record={"id":991,"x":1000.,"z":0.,"species":Rare.DEFINITIONS[0].id}
	bridge.add_record(record);bridge.add_record(record)
	check(bridge.entries.size()==2 and not bridge.allows(Vector2(1100,0),10),"Painted rare was not reserved exactly once")
	bridge.remove_record(991);check(bridge.allows(Vector2(1100,0),10),"Erase did not release rare-tree spacing")
	bridge.sync_painted([record]);check(not bridge.allows(Vector2(1100,0),10) and bridge.entries.size()==2,"Reload/redo did not restore painted and natural blockers")
	bridge.sync_painted([]);check(bridge.entries.size()==1,"Undo discarded natural blockers")
	bridge.natural.clear();bridge.sync_painted([])
	var count=0;seed(991);var expected=randf();seed(991)
	for i in 20000:
		var point=Vector2((i%200)*1000,floori(i/200.)*1000);var first=bridge.pick(point,73)
		check(first==bridge.pick(point,73),"Rare paint choice was not deterministic")
		if first>=10:count+=1
	check(absf(float(count)/20000.-.045)<.005,"Rare painting attempt rate differs from 4.5%")
	check(randf()==expected and bridge.entries.is_empty(),"Choosing a preview reserved space or changed global RNG")
	print("WILDERNESS_RARE_PAINT ",JSON.stringify({"pass":not failed,"attempts":20000,"rare":count,"rate":float(count)/20000.,"seam_family_undo_redo":true}));quit(1 if failed else 0)
