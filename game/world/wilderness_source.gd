extends "res://world/terrain_baseline_source.gd"
## Home ground plus the corridor and the valley. Saves and existing tile caches
## keep the home identity; each region builds and caches only its own tiles.
const Home = preload("res://world/terrain_baseline_source.gd")
var regions: Array[RefCounted] = []
## Builds unchanged tiles. Without it a tile bordering a region would sample
## region height on the shared line and store it under the home identity.
var home: RefCounted

func attach(next: RefCounted) -> void:
	if not home:
		home=Home.new()
		for name in ["elevation","metadata","base_hash","centre_height","curve_to_ring","identity","features"]: home.set(name,get(name))
	regions.append(next)

func region_at(key: Vector2i) -> RefCounted:
	for region in regions:
		if region.owns(key): return region
	return null

func surface_height(point: Vector2, spacing := 0.0) -> float:
	var region := region_at(Vector2i((point/TILE).floor()))
	return region.surface_height(point,spacing) if region else super.surface_height(point,spacing)

func build_tile(key: Vector2i) -> Dictionary:
	if not home: return super.build_tile(key)
	var region := region_at(key)
	return region.build_tile(key) if region else home.build_tile(key)

## Identity for anything persistently derived from one tile.
func tile_identity(key: Vector2i) -> String:
	var region := region_at(key)
	return region.identity if region else identity
