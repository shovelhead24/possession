extends "res://benchmarks/check_drive_editor.gd"
func run() -> void:
	var source := Source.new();source.curve_to_ring=true;require(source.initialize(),"Source failed")
	var arena := Support.Fixture.new();arena.source=source;root.add_child(arena)
	var edits := Edits.new();edits.arena=arena;arena.destruction=edits;arena.add_child(edits)
	edits.save_path=ProjectSettings.globalize_path("res://../../sky-test/home-flatten-"+str(Time.get_ticks_usec())+".json")
	var editor := Editor.new();editor.arena=arena
	install(arena,Vector2i(1,1),source.build_tile(Vector2i(1,1)))
	await physics_frame;await physics_frame
	editor.radius=3;editor.strength=5;editor.tool="hill"
	require(editor.sculpt(ground(arena,206,310),1),"Home raise rejected");await settle(edits)
	editor.tool="lower";require(editor.sculpt(ground(arena,214,310),1),"Home lower rejected");await settle(edits)
	var plane := ground(arena,210,310);var target := Ring.coordinates(plane).y
	var left := Ring.coordinates(ground(arena,206,310)).y;var right := Ring.coordinates(ground(arena,214,310)).y
	editor.tool="flatten";editor.radius=8
	require(editor.sculpt(plane,1),"Home Flatten rejected");await settle(edits)
	var after_left := Ring.coordinates(ground(arena,206,310)).y;var after_right := Ring.coordinates(ground(arena,214,310)).y
	require(absf(after_left-target)<absf(left-target)-.5 and absf(after_right-target)<absf(right-target)-.5,"Flatten did not level both sides toward clicked height")
	edits.undo();await settle(edits)
	require(absf(Ring.coordinates(ground(arena,206,310)).y-left)<.02,"Home Flatten undo failed")
	edits.redo();await settle(edits);require(edits.save_edits(),"Home Flatten save failed")
	require(edits.replace_features([]),"Home reset failed");await settle(edits)
	require(edits.load_edits(),"Home Flatten load failed");await settle(edits)
	require(absf(Ring.coordinates(ground(arena,206,310)).y-after_left)<.02,"Home Flatten collision changed on reload")
	print("HOME_FLATTEN_PASS target=",target," left=",left," -> ",after_left," right=",right," -> ",after_right," undo, redo, save/reload")
	editor.free();quit(1 if failed else 0)
