extends RefCounted
## Study windows. `at` is arc/lateral metres from each source's camera pixel.
const HALF := 1200.0
const CASES := {
	# Between the autumn (arc 10,000) and alpine (arc 16,000) landscapes.
	"corridor": {"dem":"millstreet","at":Vector2(13000,10000),"region":"pastoral"},
	"cairngorms": {"dem":"cairngorms","at":Vector2(0,0),"region":"upland"},
	"dolomites": {"dem":"dolomites","at":Vector2(0,0),"region":"alpine"},
	"badlands": {"dem":"badlands_sd","at":Vector2(0,0),"region":"badlands"},
}
static func option(name: String, fallback := "") -> String:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--"+name+"="): return argument.get_slice("=",1)
	return fallback
static func detail() -> GDScript:
	# One implementation: the lab reads the game's own source file.
	var path := ProjectSettings.globalize_path("res://").path_join("../../game/world/landform_detail.gd").simplify_path()
	var script := GDScript.new()
	script.source_code = FileAccess.get_file_as_string(path).replace("res://world/ring_frame.gd",path.get_base_dir()+"/ring_frame.gd")
	assert(script.reload()==OK)
	return script
