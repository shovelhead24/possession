extends SceneTree
## Isolated baker repeatability, cache hit and stale-signature recovery.
const Baker=preload("res://benchmarks/bake_wilderness_tree_impostors.gd")
const Settings=preload("res://world/wilderness_tree_impostor_settings.gd")
const Loader=preload("res://world/wilderness_tree_assets.gd")
const ID="wilderness_pine_umbrella"
var output=""
var failed=false
func _initialize() -> void:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--bake-cache-output="):output=argument.trim_prefix("--bake-cache-output=")
	create_timer(180).timeout.connect(func():push_error("IMPOSTOR_BAKE_CACHE_TIMEOUT");quit(1))
	run.call_deferred()
func check(condition: bool,message: String) -> bool:
	if not condition:failed=true;push_error(message)
	return condition
func hashes() -> Array:
	return [FileAccess.get_sha256(output.path_join(ID+"-albedo.png")),FileAccess.get_sha256(output.path_join(ID+"-normals.png"))]
func run() -> void:
	if not check("sky-test" in output and not output.is_empty(),"An isolated sky-test output directory is required"):
		quit(1);return
	if not check(not DisplayServer.get_name() in ["headless","dummy"],"Cache regression requires a rendered backend"):
		quit(1);return
	Engine.max_fps=0;DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var sources=Loader.new().load_source_meshes()
	Baker.force_rebuild=true
	var first=await Baker.build(sources,output,ID);check(first.ok,"First forced isolated bake failed");var original=hashes()
	var second=await Baker.build(sources,output,ID);check(second.ok,"Second forced isolated bake failed")
	check(original==hashes(),"Repeated forced bakes changed the atlas PNG bytes")
	Baker.force_rebuild=false
	var cached=await Baker.build(sources,output,ID)
	check(cached.ok and cached.models.size()==1 and cached.models[0].get("cached",false),"Valid matching bake was not reused")
	var path=output.path_join(ID+".res")
	var stale=ResourceLoader.load(path,"",ResourceLoader.CACHE_MODE_IGNORE)
	stale.set_meta("signature","deliberately-stale-test-signature")
	check(ResourceSaver.save(stale,path,ResourceSaver.FLAG_COMPRESS)==OK,"Could not write isolated stale resource")
	check(not Settings.valid(ResourceLoader.load(path,"",ResourceLoader.CACHE_MODE_IGNORE),ID,Settings.source_signature()),"Stale-signature test setup failed")
	var repaired=await Baker.build(sources,output,ID)
	check(repaired.ok and repaired.models.size()==1 and not repaired.models[0].get("cached",false),"Stale bake was incorrectly reused")
	check(Settings.valid(ResourceLoader.load(path,"",ResourceLoader.CACHE_MODE_IGNORE),ID,Settings.source_signature()),"Regenerated resource still fails current signature validation")
	check(original==hashes(),"Stale recovery changed the deterministic atlas pixels")
	FileAccess.open(output.path_join("bake-cache-check.json"),FileAccess.WRITE).store_string(JSON.stringify({"pass":not failed,"id":ID,"png_hashes":original,"forced_repeat_identical":true,"valid_cache_hit":true,"stale_signature_rebuilt":true},"  "))
	if not failed:print("WILDERNESS_IMPOSTOR_BAKE_CACHE_PASS: repeated forced PNG bytes identical; valid cache reused; stale signature regenerated to identical pixels; isolated sky-test output only")
	quit(1 if failed else 0)
