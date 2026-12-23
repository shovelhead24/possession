extends CanvasLayer
## Points at an enemy rocket that is charging or in flight, also when it is
## behind the player. It adds to the glow and the tone; it replaces neither.
const MARGIN=70.0
var arena: Node3D
var label: Label
func setup(owner_arena: Node3D) -> void:
	arena=owner_arena;layer=3
	label=Label.new();label.mouse_filter=Control.MOUSE_FILTER_IGNORE;label.add_theme_font_size_override("font_size",24)
	label.add_theme_color_override("font_color",Color(1,.55,.15));label.add_theme_color_override("font_shadow_color",Color.BLACK)
	label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;label.vertical_alignment=VERTICAL_ALIGNMENT_CENTER;label.size=Vector2(160,34);label.hide();add_child(label)

func threat() -> Dictionary:
	var eye: Vector3=arena.camera.global_position;var best={};var nearest=INF
	for rocket in get_tree().get_nodes_in_group("enemy_rockets"):
		if rocket.detonated or rocket.velocity.dot(eye-rocket.global_position)<0:continue
		var gap=rocket.global_position.distance_to(eye)
		if gap<nearest:nearest=gap;best={"point":rocket.global_position,"text":"ROCKET!"}
	if best.is_empty():
		for unit in arena.aliens.enemies:
			if is_instance_valid(unit) and unit.rocketeer and unit.charge>0 and is_instance_valid(unit.combat_target) and arena.aliens.is_target(unit.combat_target):best={"point":unit.lizard.muzzle_position(),"text":"ROCKET"}
	return best

func _process(_delta: float) -> void:
	if not arena or not arena.aliens or not arena.aliens.initialized:return
	var found={} if arena.aliens.paused() or arena.collision_debug.hud_hidden else threat()
	label.visible=not found.is_empty()
	if found.is_empty():return
	var size=get_viewport().get_visible_rect().size;var at=place(arena.camera,found.point,size)
	label.text=found.text+"\nv" if at.inside else ("< "+found.text if at.p.x<size.x*.5 else found.text+" >")
	label.position=at.p-Vector2(label.size.x*.5,label.size.y+20.0 if at.inside else 17.0)

## Screen position, or the side to turn to when it is out of view.
static func place(camera: Camera3D,point: Vector3,size: Vector2) -> Dictionary:
	var behind=camera.is_position_behind(point)
	var p=camera.unproject_position(point) if not behind else Vector2.ZERO
	if not behind and Rect2(Vector2.ZERO,size).grow(-MARGIN).has_point(p):return {"inside":true,"p":p}
	var right=(point-camera.global_position).dot(camera.global_basis.x)>=0
	return {"inside":false,"p":Vector2(size.x-MARGIN-40 if right else MARGIN+40,size.y*.5)}
