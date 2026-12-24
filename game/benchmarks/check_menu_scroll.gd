extends SceneTree
## The wheel over a slider or number box scrolls the menu page and changes nothing.
const Menu := preload("res://world/game_menu.gd")
func _initialize() -> void: run.call_deferred()
func wheel(at: Vector2) -> void:
	for down in [true,false]:
		var event := InputEventMouseButton.new();event.button_index=MOUSE_BUTTON_WHEEL_DOWN;event.pressed=down;event.factor=1;event.position=at;event.global_position=at
		root.push_input(event)
	await process_frame
func run() -> void:
	root.size=Vector2i(600,400);var failures := 0
	var scroll := ScrollContainer.new();root.add_child(scroll);scroll.size=Vector2(400,200)
	var column := VBoxContainer.new();column.custom_minimum_size=Vector2(380,1200);scroll.add_child(column)
	var slider := HSlider.new();slider.value=50;slider.custom_minimum_size.y=60;column.add_child(slider)
	var box := SpinBox.new();box.value=50;column.add_child(box)
	await process_frame;await process_frame
	await wheel(slider.get_global_rect().get_center())
	if slider.value==50: failures+=1;print("SCROLL FAIL the fault this guards against no longer shows")
	slider.value=50;scroll.scroll_vertical=0
	Menu.keep_still(scroll)
	for control: Range in [slider,box]:
		scroll.scroll_vertical=0;await process_frame
		if control is SpinBox: control.get_line_edit().edit()
		await wheel(control.get_global_rect().get_center())
		var good: bool=control.value==50 and scroll.scroll_vertical>0
		if not good: failures+=1
		print("SCROLL ","ok   " if good else "FAIL ",control.get_class()," value ",control.value," page moved ",scroll.scroll_vertical)
	print("SCROLL ","PASS" if failures==0 else "FAILED");quit(failures)
