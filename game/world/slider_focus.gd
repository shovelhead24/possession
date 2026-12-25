extends CanvasLayer
## How every menu slider works: pick it first, then the menu fades away and only
## that slider stays, along the bottom, so its effect can be seen while it moves.
## Enter, Esc, Done, or A or B on a controller brings the menu back.
const FADE := .15
var active := false
var slider: Slider
var host: Node
var bar: PanelContainer
var title: Label
var shown: Label
var copy: HSlider
var began := 0
var motion: Tween

func _ready() -> void:
	layer=40;visible=false
	bar=PanelContainer.new();bar.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE);bar.grow_vertical=Control.GROW_DIRECTION_BEGIN;add_child(bar)
	var look := StyleBoxFlat.new();look.bg_color=Color(.055,.065,.075,.82);look.set_content_margin_all(14);bar.add_theme_stylebox_override("panel",look)
	var row := HBoxContainer.new();row.add_theme_constant_override("separation",16);bar.add_child(row)
	title=Label.new();row.add_child(title)
	copy=HSlider.new();copy.scrollable=false;copy.size_flags_horizontal=Control.SIZE_EXPAND_FILL;copy.size_flags_vertical=Control.SIZE_SHRINK_CENTER;copy.custom_minimum_size.y=28;row.add_child(copy)
	copy.value_changed.connect(func(v): if active and is_instance_valid(slider): slider.value=v)
	shown=Label.new();shown.custom_minimum_size.x=80;row.add_child(shown)
	var done := Button.new();done.text="Done";done.custom_minimum_size=Vector2(90,34);done.focus_mode=Control.FOCUS_NONE;done.pressed.connect(finish);row.add_child(done)

## Connect to a slider's gui_input. `from` is the Window or Control to fade.
func offer(event: InputEvent, wanted: Slider, from: Node) -> void:
	if not wanted.editable: return
	var picked: bool=event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT
	picked=picked or (event.is_action_pressed("ui_accept") and not event.is_echo())
	# Until it is picked a slider moves for nothing: not a click, not an arrow key.
	if picked: wanted.accept_event();begin(wanted,from)
	elif event.is_action("ui_left") or event.is_action("ui_right") or event.is_action("ui_home") or event.is_action("ui_end"): wanted.accept_event()

func begin(wanted: Slider, from: Node) -> void:
	if active: return
	slider=wanted;host=from;began=Time.get_ticks_msec()
	copy.min_value=slider.min_value;copy.max_value=slider.max_value;copy.step=slider.step;copy.set_value_no_signal(slider.value)
	active=true;refresh()
	motion=create_tween();motion.tween_property(content(),"modulate:a",0.0,FADE)
	motion.tween_callback(func(): host.hide();visible=true;bar.modulate.a=0.0;copy.grab_focus())
	motion.tween_property(bar,"modulate:a",1.0,FADE)

func finish() -> void:
	if not active: return
	if motion: motion.kill()
	visible=false;content().modulate.a=1.0
	# Shown before `active` ends, so nothing in between takes the menu for closed.
	if host is Window: host.popup_centered()
	else: host.show()
	active=false
	if is_instance_valid(slider) and slider.is_visible_in_tree(): slider.grab_focus()

func content() -> Control:
	return host if host is Control else host.get_child(0)

func refresh() -> void:
	var at := slider.get_index();var row := slider.get_parent()
	var before: Node=row.get_child(at-1) if at>0 else null
	var after: Node=row.get_child(at+1) if at+1<row.get_child_count() else null
	title.text=before.text if before is Label else ""
	shown.text=after.text if after is Label and row is HBoxContainer else (after.get_line_edit().text if after is SpinBox and row is HBoxContainer else "")
	copy.set_value_no_signal(slider.value)

func _process(_delta: float) -> void:
	if not active: return
	if is_instance_valid(slider): refresh()
	else: finish()

func _input(event: InputEvent) -> void:
	# The press that picked the slider must not also be the one that ends it.
	if not active or not visible or Time.get_ticks_msec()-began<250: return
	var start: bool=event is InputEventJoypadButton and event.pressed and event.button_index==JOY_BUTTON_START
	if start or ((event.is_action_pressed("ui_cancel") or event.is_action_pressed("ui_accept")) and not event.is_echo()):
		get_viewport().set_input_as_handled();finish()
