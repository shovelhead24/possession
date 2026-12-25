extends SceneTree
## Sliders move only after being picked, and the menu makes way while they do.
var failures := 0
func check(ok: bool,text: String) -> void:
	if not ok: failures+=1
	print("SLIDER ","ok   " if ok else "FAIL ",text)
func _initialize() -> void: run.call_deferred()
func click(at: Vector2) -> void:
	for down in [true,false]:
		var event := InputEventMouseButton.new();event.button_index=MOUSE_BUTTON_LEFT;event.pressed=down;event.position=at;event.global_position=at
		root.push_input(event)
func key(code: int) -> void:
	for down in [true,false]:
		var event := InputEventKey.new();event.keycode=code;event.physical_keycode=code;event.pressed=down;root.push_input(event)
func run() -> void:
	root.size=Vector2i(900,600)
	var focus=load("res://world/slider_focus.gd").new();root.add_child(focus)
	var panel := PanelContainer.new();root.add_child(panel);panel.size=Vector2(500,200)
	var row := HBoxContainer.new();panel.add_child(row)
	var name_label := Label.new();name_label.text="Haze";row.add_child(name_label)
	var slider := HSlider.new();slider.value=50;slider.size_flags_horizontal=Control.SIZE_EXPAND_FILL;row.add_child(slider)
	var shown := Label.new();shown.text="50";row.add_child(shown);slider.value_changed.connect(func(v): shown.text=str(v))
	slider.gui_input.connect(func(event): focus.offer(event,slider,panel))
	await process_frame;await process_frame
	slider.grab_focus();key(KEY_RIGHT);check(slider.value==50,"arrow keys do nothing before it is picked")
	click(slider.get_global_rect().position+Vector2(4,6))
	check(slider.value==50 and focus.active,"the first click picks it and moves nothing")
	await create_timer(.5).timeout
	check(not panel.visible and focus.visible,"the menu is gone and the bar is there")
	check(focus.title.text=="Haze" and focus.copy.value==50,"the bar shows its name and value")
	var box: Rect2=focus.bar.get_global_rect();check(box.end.y<=600.5 and box.position.y>500 and box.size.x>890,"along the bottom: %s" % box)
	click(focus.copy.get_global_rect().position+Vector2(focus.copy.size.x*.9,10));await process_frame;await process_frame
	check(slider.value>80 and focus.shown.text==shown.text,"dragging the bar moves the real slider, now %s" % slider.value)
	key(KEY_LEFT);check(slider.value<100 and focus.active,"arrow keys work once picked")
	key(KEY_ESCAPE);await process_frame
	check(panel.visible and not focus.active and not focus.visible and panel.modulate.a==1.0,"Esc brings the menu back")
	key(KEY_ENTER);check(focus.active,"Enter picks it too");await create_timer(.5).timeout
	key(KEY_ENTER);await process_frame;check(panel.visible and not focus.active,"and Enter ends it")
	print("SLIDER ","PASS" if failures==0 else "FAILED");quit(failures)
