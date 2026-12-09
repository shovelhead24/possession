extends RefCounted
const Plan=preload("res://world/wilderness_rare_tree_plan.gd")
const Policy=preload("res://world/wilderness_tree_distribution.gd")
const Rare=preload("res://world/wilderness_rare_tree_variants.gd")
var regular: RefCounted
var natural={}
var entries={}
var grid={}
func cell(point: Vector2) -> Vector2i:return Vector2i(posmod(floori(fposmod(point.x,3000000.)/600.),5000),floori(point.y/600.))
func sync_painted(records: Array):
	entries.clear();grid.clear()
	for key in natural:
		var arc: int=key.x if key.x<=150000000 else key.x-300000000
		put("n"+str(key),Vector2(float(arc)/100.,float(key.y)/100.),natural[key])
	for record in records:add_record(record)
func put(token: String, point: Vector2, variant: int):
	remove(token)
	if variant<10:return
	var at=cell(point);var entry={"point":point,"variant":variant,"cell":at}
	entries[token]=entry
	if not grid.has(at):grid[at]={}
	grid[at][token]=entry
func remove(token: String):
	if not entries.has(token):return
	var at: Vector2i=entries[token].cell;grid[at].erase(token);entries.erase(token)
	if grid[at].is_empty():grid.erase(at)
func add_record(record: Dictionary):
	var variant=-1
	for i in Rare.DEFINITIONS.size():
		if Rare.DEFINITIONS[i].id==record.species:variant=i+10;break
	put("p"+str(record.id),Vector2(record.x,record.z),variant)
func remove_record(id: int):remove("p"+str(id))
func allows(point: Vector2, variant: int) -> bool:
	if variant<10:return true
	var at=cell(point)
	for dx in range(-1,2):
		for dz in range(-1,2):
			for other in grid.get(Vector2i(posmod(at.x+dx,5000),at.y+dz),{}).values():
				var limit=Plan.VARIANT_DISTANCE if variant==other.variant else (Plan.FAMILY_DISTANCE if int((variant-10)/3)==int((other.variant-10)/3) else Plan.ANY_DISTANCE)
				if Plan.distance_squared(Plan.key_for(point),Plan.key_for(other.point))<(limit+.02)*(limit+.02):return false
	return true
func pick(point: Vector2, seed: int=0) -> int:
	var fallback=regular.pick(point,seed)
	if Policy.unit(Policy.coord_hash(point,seed,0x7154823))>=regular.rare_rate:return fallback
	var first=int(Policy.coord_hash(point,seed,0x2465123)%12)
	for i in 12:
		var variant=10+(first+i)%12
		if allows(point,variant):return variant
	return fallback
