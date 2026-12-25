extends "res://world/valley_terrain.gd"
## Any further baked mountain region. valley_terrain.gd names the Tatra folder
## and is part of the Tatra tiles' identity, so it stays as it is and only the
## loading is repeated here.
var folder := ""

func configure(home: RefCounted) -> bool:
	elevation=home.elevation;metadata=home.metadata;base_hash=home.base_hash
	centre_height=home.centre_height;curve_to_ring=home.curve_to_ring;features=[]
	var parsed: Variant=JSON.parse_string(FileAccess.get_file_as_string(folder+"valley.json"))
	heights=FileAccess.get_file_as_bytes(folder+"height.r16")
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
	# One texel of ground.png is one grid point, so both must come from one bake.
	var signature: String=home.identity+FileAccess.get_sha256(folder+"height.r16")
	for script in ["valley_terrain","corridor_tile"]: signature+=FileAccess.get_sha256("res://world/"+script+".gd")
	identity=signature.sha256_text()
	return true
