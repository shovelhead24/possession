extends RefCounted
## Stateless selection in authored ring arc/lateral metres. No RNG or mesh state.
const VARIANT_COUNT=10
const CIRCUMFERENCE=3000000.0
const HALF_RING=CIRCUMFERENCE*.5
const SECONDARY_PROBABILITY=.12
const MASK32=0xffffffff
var cluster_metres=300.0
var ids: Array[String]=[]
var labels: Array[String]=[]
var path=""
var base=""
var notice="Configure the ten tree definitions first."
var revision=0
var rare_rate=.045
var _weights: Array[float]=[]
var _defaults: Array[float]=[]
var _cumulative: Array[float]=[]
var _total=0.0
var _last_positive=-1
var _saved_signature=""
var _secondary_mix=false
var _cached_cluster=Vector2(INF,INF)
var _cached_seed=0
var _cached_revision=-1
var _cached_pair=Vector2i(-1,-1)
var weights: Array[float]:
	get:return _weights.duplicate()
	set(value):set_weights(value)
var secondary_mix: bool:
	get:return _secondary_mix
	set(value):set_secondary_mix(value)

func configure(definitions: Array) -> bool:
	if definitions.size()!=VARIANT_COUNT:
		notice="Tree variants require exactly ten definitions.";return false
	var candidate_ids: Array[String]=[];var candidate_labels: Array[String]=[];var values=[]
	for definition in definitions:
		if not definition is Dictionary or not definition.get("id") is String or definition.id.is_empty() or definition.id in candidate_ids:
			notice="Tree variant identifiers must be unique nonempty strings.";return false
		candidate_ids.append(definition.id);candidate_labels.append(str(definition.get("name",definition.id)));values.append(definition.get("weight"))
	if not valid_weights(values):
		notice="Tree variant defaults must contain finite nonnegative weights and a positive total.";return false
	ids=candidate_ids;labels=candidate_labels;_defaults.assign(values)
	set_weights(values);set_secondary_mix(false);_saved_signature=signature();notice="Default tree variant weights ready."
	return true

static func valid_weights(values: Variant) -> bool:
	if not values is Array or values.size()!=VARIANT_COUNT:return false
	var total=0.0
	for value in values:
		if not (value is int or value is float) or not is_finite(float(value)) or value<0 or value>1000000:return false
		total+=float(value)
	return total>0

func set_weights(values: Array) -> bool:
	if ids.size()!=VARIANT_COUNT or not valid_weights(values):
		notice="Use ten finite nonnegative weights with at least one above zero. Current weights retained.";return false
	if _weights==values:return true
	_weights.assign(values);_cumulative.clear();_total=0.0;_last_positive=-1
	for i in _weights.size():
		_total+=_weights[i];_cumulative.append(_total)
		if _weights[i]>0:_last_positive=i
	revision+=1;notice="Tree variant weights applied. Save weights to keep them."
	return true

func set_secondary_mix(enabled: bool) -> bool:
	if _secondary_mix==enabled:return true
	_secondary_mix=enabled;revision+=1
	notice="Within-grove secondary trees enabled. Save weights to keep this setting." if enabled else "One model per grove enabled. Save weights to keep this setting."
	return true

func reset_defaults() -> bool:
	if not set_weights(_defaults):return false
	rare_rate=.045
	return set_secondary_mix(false)

func signature() -> String:return JSON.stringify({"weights":_weights,"secondary_mix":_secondary_mix,"rare_rate":rare_rate})
func unsaved() -> bool:return signature()!=_saved_signature

func percentages() -> Array[float]:
	var result: Array[float]=[]
	for value in _weights:result.append(value*100.0/_total if _total>0 else 0.0)
	return result

static func valid_coord(coord: Vector2) -> bool:
	return coord.is_finite() and absf(coord.x)<1e12 and absf(coord.y)<1e9

func cluster_tag(coord: Vector2) -> Vector2i:
	if not valid_coord(coord) or not is_finite(cluster_metres) or cluster_metres<=0:return Vector2i.ZERO
	var arc=fposmod(float(coord.x)+HALF_RING,CIRCUMFERENCE)
	return Vector2i(floori(arc/cluster_metres),floori(float(coord.y)/cluster_metres))

func cluster_center(coord: Vector2) -> Vector2:
	var tag=cluster_tag(coord)
	return Vector2(-HALF_RING+(tag.x+.5)*cluster_metres,(tag.y+.5)*cluster_metres)

func pair_for_cluster(cluster_coord: Vector2, seed: int=0) -> Vector2i:
	if _total<=0 or not valid_coord(cluster_coord):return Vector2i(-1,-1)
	# A baked MultiMesh calls this repeatedly with one fixed batch center.
	if cluster_coord==_cached_cluster and seed==_cached_seed and revision==_cached_revision:return _cached_pair
	var primary=weighted(unit(coord_hash(cluster_coord,seed,0x43a19f25)))
	var secondary=weighted(unit(coord_hash(cluster_coord,seed,0x192d68f3)),primary)
	_cached_cluster=cluster_coord;_cached_seed=seed;_cached_revision=revision;_cached_pair=Vector2i(primary,secondary)
	return _cached_pair

func pick_cluster(coord: Vector2, seed: int=0) -> int:
	if not valid_coord(coord):return -1
	return pair_for_cluster(cluster_center(coord),seed).x

func pick_in_cluster(coord: Vector2, cluster_coord: Vector2, seed: int=0) -> int:
	if not valid_coord(coord):return -1
	var pair=pair_for_cluster(cluster_coord,seed)
	if pair.x<0:return -1
	if not _secondary_mix:return pair.x
	return pair.y if unit(coord_hash(coord,seed,0x5a381e9b))<SECONDARY_PROBABILITY else pair.x

func pick(coord: Vector2, seed: int=0) -> int:
	if not valid_coord(coord) or not is_finite(cluster_metres) or cluster_metres<=0:return -1
	return pick_in_cluster(coord,cluster_center(coord),seed)

func yaw(coord: Vector2, seed: int=0) -> float:
	return unit(coord_hash(coord,seed,0x68bc21eb))*TAU if valid_coord(coord) else 0.0

func radius_scale(coord: Vector2, seed: int=0) -> float:
	return lerpf(.88,1.12,unit(coord_hash(coord,seed,0x2f719a63))) if valid_coord(coord) else 1.0

func weighted(value: float, excluded: int=-1) -> int:
	var remaining=_total-(_weights[excluded] if excluded>=0 else 0.0)
	if remaining<=0:return excluded
	var goal=value*remaining
	if excluded<0:
		for i in _cumulative.size():
			if goal<_cumulative[i]:return i
		return _last_positive
	var sum=0.0;var fallback=excluded
	for i in _weights.size():
		if i==excluded or _weights[i]<=0:continue
		sum+=_weights[i];fallback=i
		if goal<sum:return i
	return fallback

static func unit(value: int) -> float:return float(value)/4294967296.0

static func mix32(value: int) -> int:
	# All products fit signed int64; masks make results platform-independent uint32.
	var mixed=value&MASK32
	mixed=((mixed^(mixed>>16))*0x45d9f3b)&MASK32
	mixed=((mixed^(mixed>>16))*0x45d9f3b)&MASK32
	return (mixed^(mixed>>16))&MASK32

static func coord_hash(coord: Vector2, seed: int, salt: int) -> int:
	var arc=fposmod(float(coord.x)+HALF_RING,CIRCUMFERENCE)
	# 1/16 m is finer than tree placement spacing while ignoring insignificant noise.
	var x=roundi(arc*16.0);var z=roundi(float(coord.y)*16.0)
	return mix32(mix32((seed&MASK32)^salt)^mix32(x)^mix32((z&MASK32)^0x9e3779b9))

func configure_path(tree_paint_path: String, source_base: String="") -> bool:
	if tree_paint_path.is_empty():notice="Tree paint path is empty; no weights file selected.";return false
	path=tree_paint_path+".tree-variants.json";base=source_base
	return true

func save() -> bool:
	if path.is_empty() or ids.size()!=VARIANT_COUNT or not valid_weights(_weights):
		notice="Cannot save unconfigured tree variant weights.";return false
	var disk_path=ProjectSettings.globalize_path(path)
	var error=DirAccess.make_dir_recursive_absolute(disk_path.get_base_dir())
	if error!=OK:notice="Tree weight save failed: directory unavailable.";return false
	var file=FileAccess.open(path+".pending",FileAccess.WRITE)
	if not file:notice="Tree weight save failed: cannot write sidecar.";return false
	file.store_string(JSON.stringify({"schema":1,"base":base,"frame":"terrain-drive-ring-metres","variant_ids":ids,"weights":_weights,"secondary_mix":_secondary_mix,"rare_rate":rare_rate},"\t",true,true));file.flush()
	error=file.get_error();file.close()
	if error!=OK:notice="Tree weight save failed while writing.";return false
	if FileAccess.file_exists(path) and DirAccess.copy_absolute(disk_path,disk_path+".bak")!=OK:
		notice="Tree weight save failed: backup unavailable.";return false
	if DirAccess.rename_absolute(disk_path+".pending",disk_path)!=OK:
		notice="Tree weight save failed: replacement unavailable.";return false
	_saved_signature=signature();notice="Tree variant weights saved."
	return true

func load_saved() -> bool:
	if path.is_empty() or not FileAccess.file_exists(path):
		notice="No saved tree variant weights; current weights retained.";return false
	var doc: Variant=JSON.parse_string(FileAccess.get_file_as_string(path))
	if not doc is Dictionary or doc.get("schema")!=1 or doc.get("base")!=base or doc.get("frame")!="terrain-drive-ring-metres" or doc.get("variant_ids")!=ids or not valid_weights(doc.get("weights")) or not doc.get("secondary_mix",false) is bool:
		notice="Invalid tree weight sidecar; current weights retained.";return false
	var saved_rate: Variant=doc.get("rare_rate",.045)
	if not (saved_rate is int or saved_rate is float) or not is_finite(float(saved_rate)) or saved_rate<0 or saved_rate>.05:
		notice="Invalid rare-tree rate; current settings retained.";return false
	if not set_weights(doc.weights):return false
	rare_rate=float(saved_rate)
	set_secondary_mix(doc.get("secondary_mix",false))
	_saved_signature=signature();notice="Saved tree variant weights loaded."
	return true
