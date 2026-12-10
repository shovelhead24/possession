extends SceneTree
## Headless synthetic ring, fresh disposable path. Never opens a player layout.
const Source=preload("res://benchmarks/check_stream_cache_revisit.gd").Source
const Recipe=preload("res://world/sdf_recipe.gd")
const Cache=preload("res://world/terrain_drive_edit_cache.gd")
const Disk=preload("res://world/wilderness_edit_columns.gd")
var failures=0

func check(ok: bool, label: String):
	if not ok:
		failures+=1
		printerr("FAIL ",label)

func same(a,b) -> bool:
	for field in ["vertices","indices","normals","render_lods"]:
		if a[field]!=b[field]:return false
	return true

func _initialize():
	var source=Source.new()
	var key=Vector2i.ZERO
	var path="user://columns-test-%d-%d"%[OS.get_process_id(),Time.get_ticks_usec()]
	var disk=Disk.new(path)
	var hill=Recipe.feature("hill",Vector3(24,0,24))
	hill.radius=8;hill.amount=3.0
	var hole=Recipe.feature("carve",Vector3(28,1,25))
	hole.radius=3
	var edits=[hill,hole]
	var raw=Cache.new().build(source,key,edits)
	var first=Cache.new().build(source,key,edits,{},disk)
	var warm=Cache.new()
	var loaded=warm.build(source,key,edits,{},disk)
	check(same(first,raw) and same(loaded,raw) and disk.written==1 and disk.hits==1,"cold and warm mesh")
	check(loaded.profile.rebuilt_columns==0 and loaded.profile.reused_columns>0,"warm reuse")
	var extra=Recipe.feature("carve",Vector3(20,1,20))
	extra.radius=2
	var changed=edits+[extra]
	check(same(warm.build(source,key,changed),Cache.new().build(source,key,changed)),"subsequent crater")
	check(same(warm.build(source,key,edits),raw),"revert crater")
	check(disk.read(source.identity,key,[hole,hill]).is_empty(),"operation order")
	check(disk.read("other",key,edits).is_empty(),"source mismatch")
	var altered=edits.duplicate(true)
	altered[0].amount+=0.0000001
	check(disk.read(source.identity,key,altered).is_empty(),"small change")
	var file=FileAccess.open(disk.path(key),FileAccess.READ_WRITE)
	if file:
		file.seek(32);file.store_32(0);file.close()
		var restored=Cache.new().build(source,key,edits,{},disk)
		check(same(restored,raw) and disk.written==2 and disk.hits==1,"corrupt file rebuilt")
		var retry=Cache.new().build(source,key,edits,{},disk)
		check(same(retry,raw) and disk.hits==2,"repaired file reused")
		DirAccess.remove_absolute(disk.path(key))
		DirAccess.remove_absolute(path)
	else:check(false,"missing file")
	print("EDIT_COLUMN_TEST failures=",failures)
	quit(1 if failures else 0)
