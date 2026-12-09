extends RefCounted
## Offline recipe shared by the bake, loader and runtime impostor.
const SCHEMA = 1
const VIEWS = 8
const ELEVATIONS = [0.0, 35.0, 70.0]
const TILE = 256
const GUTTER = 8
const SUPERSAMPLE = 4
const MIP_LEVELS = 7
const ATLAS_CUT = 0.45
const DIRECTORY = "res://assets/wilderness_impostors"
const CACHE_DIRECTORY = "user://wilderness-impostors"
const CENTER = Vector3(0.0, 0.5, 0.0)
const DEPENDENCIES = [
	"res://assets/performance_trees/pine_lods.glb",
	"res://world/wilderness_tree_assets.gd",
	"res://world/wilderness_tree_variants.gd",
	"res://world/wilderness_rare_tree_variants.gd",
	"res://world/wilderness_rare_tree_assets.gd",
	"res://world/wilderness_tree_catalog.gd",
	"res://world/performance_tree_assets.gd",
	"res://world/tree_patch_assets.gd",
	"res://mocks/tree_foliage.gdshader",
	"res://world/wilderness_tree_impostor_settings.gd",
	"res://benchmarks/bake_wilderness_tree_impostors.gd",
]

static func path_for(id: String) -> String:
	return DIRECTORY.path_join(id + ".res")

static func load_valid(id: String, signature: String) -> Resource:
	for directory in [DIRECTORY, CACHE_DIRECTORY]:
		var path: String = directory.path_join(id + ".res")
		if not FileAccess.file_exists(path):continue
		var bake = ResourceLoader.load(path,"",ResourceLoader.CACHE_MODE_IGNORE)
		if valid(bake,id,signature):return bake
	return null

static func source_signature() -> String:
	var description = {"schema":SCHEMA, "views":VIEWS, "elevations":ELEVATIONS,
		"tile":TILE, "gutter":GUTTER, "supersample":SUPERSAMPLE,
		"source_lod":2, "engine":Engine.get_version_info().hex, "files":{}}
	for path in DEPENDENCIES:
		description.files[path] = FileAccess.get_sha256(path)
	var directory = DirAccess.open("res://benchmarks/tree_impostor_bake")
	if directory:
		var files = directory.get_files()
		files.sort()
		for file in files:
			if file.ends_with(".gdshader") or file.ends_with(".gdshaderinc"):
				var path = "res://benchmarks/tree_impostor_bake".path_join(file)
				description.files[path] = FileAccess.get_sha256(path)
	return JSON.stringify(description).sha256_text()

static func valid(bake: Resource, id: String, signature: String) -> bool:
	if not (bake != null and bake.get_meta("schema",0) == SCHEMA \
		and bake.get_meta("id","") == id and bake.get_meta("signature","") == signature \
		and bake.has_meta("albedo") and bake.get_meta("albedo") is Texture2D \
		and bake.has_meta("normals") and bake.get_meta("normals") is Texture2D \
		and bake.get_meta("views",0) == VIEWS and bake.get_meta("tile_size",0) == TILE \
		and bake.get_meta("gutter",-1) == GUTTER and bake.get_meta("source_lod",-1) == 2 \
		and bake.get_meta("cut",-1.0) == ATLAS_CUT \
		and bake.get_meta("center",Vector3.INF) == CENTER \
		and bake.get_meta("elevations",PackedFloat32Array()) == PackedFloat32Array(ELEVATIONS)):
		return false
	var frame: float=bake.get_meta("frame_size",0.0)
	var albedo: Texture2D=bake.get_meta("albedo")
	var normals: Texture2D=bake.get_meta("normals")
	return is_finite(frame) and frame>0.0 \
		and albedo.get_width()==TILE*VIEWS and albedo.get_height()==TILE*ELEVATIONS.size() \
		and normals.get_width()==albedo.get_width() and normals.get_height()==albedo.get_height()
