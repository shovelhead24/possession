extends "res://world/terrain_baseline_source.gd"
## Home ground plus the corridor. Saves and existing tile caches keep the home
## identity; only corridor tiles are built and cached by the corridor source.
const Home = preload("res://world/terrain_baseline_source.gd")
var corridor: RefCounted
## Builds unchanged tiles. Without it a tile bordering the corridor would sample
## corridor height on the shared line and store it under the home identity.
var home: RefCounted

func attach(next: RefCounted) -> void:
	home=Home.new()
	for name in ["elevation","metadata","base_hash","centre_height","curve_to_ring","identity","features"]: home.set(name,get(name))
	corridor=next

func in_corridor(key: Vector2i) -> bool:
	return corridor!=null and corridor.owns(key)

func surface_height(point: Vector2, spacing := 0.0) -> float:
	if corridor and corridor.owns(Vector2i((point/TILE).floor())): return corridor.surface_height(point,spacing)
	return super.surface_height(point,spacing)

func build_tile(key: Vector2i) -> Dictionary:
	if not corridor: return super.build_tile(key)
	return corridor.build_tile(key) if corridor.owns(key) else home.build_tile(key)

## Identity for anything persistently derived from one tile.
func tile_identity(key: Vector2i) -> String:
	return corridor.identity if in_corridor(key) else identity
