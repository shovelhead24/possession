extends SceneTree
## Small rendered fixture: production availability/input path, no overridden gates.
const Hover=preload("res://world/wilderness_hover_vehicle.gd")
class Flags extends Node:
	var opened=false
	var dismissed=true
class Pad extends Node:
	var using_controller=false
	var buttons={}
class Shots extends Node:
	var effects=[]
	var updates=0
	func update_effects():updates+=1
	func apply_hit(_hit, _damage, _origin):pass
class Arena extends Node3D:
	var ready_to_play=true
	var loading: Node
	var editor: Node
	var controller: Node
	var weapons: Node
	var on_foot: CharacterBody3D
	var forge: Node3D
	var painted_trees: Node
	var aliens: Node
class Kit extends Node:
	var arena: Node3D
	var driving=true
	var car: RigidBody3D
	var menu: Node
var failed=false
func _initialize():
	root.title="Ghost input regression";root.size=Vector2i(480,300)
	create_timer(20).timeout.connect(func():push_error("HOVER_INPUT_TIMEOUT");quit(1))
	run.call_deferred()
func check(ok: bool, message: String):
	if not ok:failed=true;push_error(message);quit(1)
func run():
	root.grab_focus()
	for i in 90:
		if DisplayServer.window_is_focused():break
		await process_frame
	check(DisplayServer.window_is_focused(),"Rendered Ghost input fixture did not receive OS focus")
	if failed:quit(1);return
	var arena=Arena.new();root.add_child(arena)
	arena.loading=Flags.new();arena.add_child(arena.loading);arena.editor=Flags.new();arena.add_child(arena.editor)
	arena.controller=Pad.new();arena.add_child(arena.controller);arena.weapons=Shots.new();arena.add_child(arena.weapons)
	arena.on_foot=CharacterBody3D.new();arena.add_child(arena.on_foot)
	var kit=Kit.new();kit.arena=arena;kit.menu=Flags.new();arena.add_child(kit);kit.add_child(kit.menu)
	var car=Hover.new();arena.add_child(car);car.set_physics_process(false);car.set_process(false);kit.car=car
	var model=Node3D.new();car.add_child(model)
	for side in [-1.0,1.0]:
		var muzzle=Node3D.new();muzzle.name="MuzzleLeft" if side<0 else "MuzzleRight";muzzle.position=Vector3(side*.7,.2,-2.32);model.add_child(muzzle)
	car.setup_hover(model,kit);car.controlled=true
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE;arena.controller.using_controller=true;arena.controller.buttons[JOY_BUTTON_RIGHT_SHOULDER]=true
	check(car.primary_available(),"Controller RB was blocked by a visible mouse cursor")
	car._process(.2)
	check(car.primary_shots==1 and arena.weapons.effects.size()==2 and arena.weapons.updates==1,"Controller RB did not fire twin plasma through the real process path")
	arena.controller.using_controller=false;arena.controller.buttons.clear()
	check(not car.primary_available(),"Mouse firing was available without capture or controller")
	Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
	check(car.primary_available(),"Captured mouse primary was unavailable")
	car._process(.2)
	check(car.fire_primary() and car.primary_shots==2,"Captured mouse primary could not fire through its production availability gate")
	var edit=LineEdit.new();root.add_child(edit);edit.position=Vector2(15,15);edit.size=Vector2(300,40);edit.grab_focus();await process_frame
	check(not car.primary_available(),"Focused LineEdit failed to block vehicle fire");root.gui_release_focus();edit.queue_free()
	arena.editor.opened=true;check(not car.primary_available(),"Editor failed to block vehicle fire");arena.editor.opened=false
	kit.menu.opened=true;check(not car.primary_available(),"Vehicle menu failed to block vehicle fire");kit.menu.opened=false
	arena.loading.dismissed=false;check(not car.primary_available(),"Loading briefing failed to block vehicle fire");arena.loading.dismissed=true
	check(car.primary_available(),"Vehicle primary did not recover after UI guards cleared")
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	await RenderingServer.frame_post_draw
	arena.queue_free();await process_frame;await process_frame
	if failed:quit(1);return
	print("WILDERNESS_HOVER_INPUT_PASS OS focused; real process fires controller RB with visible cursor; captured mouse availability/fire; LineEdit/editor/menu/loading guards")
	quit()
