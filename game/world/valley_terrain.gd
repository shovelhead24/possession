extends "res://world/terrain_baseline_source.gd"
## The weathered Tatra valley: a stored 8 m height grid on an empty part of the
## ring, blended to home ground at its border. Made by
## tools/terrain-lab/bake_valley.py. Saves, base_hash and all tiles outside
## `owns` stay unchanged. Read-only after `configure`.
const FOLDER := "res://assets/terrain/tatra-valley/"
## The grid already ends on home ground. This hides its 3 cm rounding.
const RIM := 160.0
var info := {}
var area := Rect2()
## Where trees and boulders stand.
var gap := Rect2()
var track: PackedVector2Array = []
var heights: PackedByteArray = []
var columns := 0
var rows := 0
var low := 0.0
var scale := 1.0

func configure(home: RefCounted) -> bool:
	elevation=home.elevation;metadata=home.metadata;base_hash=home.base_hash
	centre_height=home.centre_height;curve_to_ring=home.curve_to_ring;features=[]
	var parsed: Variant=JSON.parse_string(FileAccess.get_file_as_string(FOLDER+"valley.json"))
	heights=FileAccess.get_file_as_bytes(FOLDER+"height.r16")
	if not parsed is Dictionary: return false
	info=parsed;columns=int(info.columns);rows=int(info.rows);low=info.low;scale=info.scale
	area=Rect2(info.arc,info.lateral,(columns-1)*STEP,(rows-1)*STEP)
	if heights.size()!=columns*rows*2 or int(info.step)!=STEP: return false
	for value in [area.position.x,area.position.y,area.size.x,area.size.y]:
		if not is_zero_approx(fposmod(value,TILE)): return false
	for p in info.track: track.append(Vector2(p[0],p[1]))
	gap=Rect2(track[0],Vector2.ZERO)
	for p in track: gap=gap.expand(p)
	gap=gap.grow(560.0).intersection(area)
	var signature: String=home.identity+FileAccess.get_sha256(FOLDER+"height.r16")
	for script in ["valley_terrain","corridor_tile"]: signature+=FileAccess.get_sha256("res://world/"+script+".gd")
	identity=signature.sha256_text()
	return true

func owns(key: Vector2i) -> bool:
	return area.encloses(Rect2(Vector2(key)*TILE,Vector2.ONE*TILE))

func stored(x: int, z: int) -> float:
	return heights.decode_u16((z*columns+x)*2)/scale+low

## Interpolated grid height. No gully detail is added at run time.
func broad_height(p: Vector2) -> float:
	var at := (p.clamp(area.position,area.end)-area.position)/STEP
	var x := mini(int(at.x),columns-2);var z := mini(int(at.y),rows-2)
	var u := at.x-x;var v := at.y-z
	var h := lerpf(lerpf(stored(x,z),stored(x+1,z),u),lerpf(stored(x,z+1),stored(x+1,z+1),u),v)
	var border := minf(minf(p.x-area.position.x,area.end.x-p.x),minf(p.y-area.position.y,area.end.y-p.y))
	return h if border>=RIM else lerpf(super.surface_height(p),h,smoothstep(0.0,RIM,border))

func detailed(_p: Vector2, broad: float, _gradient: Vector2) -> float:
	return broad

func surface_height(p: Vector2, _spacing := 0.0) -> float:
	return broad_height(p)

func build_tile(key: Vector2i) -> Dictionary:
	var builder := preload("res://world/corridor_tile.gd").new()
	builder.prepare(self,key)
	return builder.build_tile(key)
