extends SceneTree
## Compiles the landscapes' ground shader and every version the corridor
## and the regions make from it by replacing text. A name used twice there turns whole mountains white.
## Needs a window: without one Godot does not read shader code.
class Land extends RefCounted:
	var area:=Rect2(0,0,1000,1000)
class Stand extends Node3D:
	var material:=ShaderMaterial.new()
	var backdrop={"ownership_origin":Vector2i.ZERO,"ownership_texture":null}
	var showcases={"terrain_materials":[]}
	var showcase_edits={}
func _initialize():
	create_timer(40).timeout.connect(func():quit(1))
	var ground:=ShaderMaterial.new();ground.shader=load("res://world/showcase_terrain.gdshader")
	var stand:=Stand.new();stand.showcase_edits={"sites":[{"chunks":[{"material":ground}]},{"chunks":[{"material":ground}]}]}
	var failures:=0
	if DisplayServer.get_name()=="headless":print("GROUND_SHADERS needs a window");quit(1);return
	var made: Array=[["landscapes",ground]]
	for region in ["valley","dolomites"]:
		var place=load("res://world/wilderness_%s.gd"%region).new();place.arena=stand;place.describe()
		if not place.make_materials(Land.new()):failures+=1;continue
		made.append([region+" near",place.material]);made.append([region+" far",place.far_material]);place.free()
	var corridor=load("res://world/wilderness_corridor.gd").new();var site={"site":{"arc":0.0,"lateral":0.0,"base":0.0}}
	made.append(["corridor",corridor.ground_material(stand,[site,site])]);corridor.free()
	for item in made:
		var ok: bool=not item[1].shader.get_shader_uniform_list().is_empty()
		if not ok:failures+=1
		print("GROUND_SHADERS ",item[0]," ","compiles" if ok else "FAILS")
	stand.free();print("GROUND_SHADERS failures=",failures);quit(1 if failures else 0)
