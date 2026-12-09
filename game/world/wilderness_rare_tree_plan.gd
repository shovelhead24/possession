extends RefCounted
## Seeded allocation over original ring-space tree points. Never relax spacing.
const BASE=10
const COUNT=12
const CIRCUMFERENCE=3000000.0
const UNITS=100.0
const ANY_DISTANCE=50.0
const FAMILY_DISTANCE=150.0
const VARIANT_DISTANCE=350.0
const MARGIN=.02
const CELL=200.0
const COLUMNS=15000
const MASK32=0xffffffff
var report={}
var assignments={}
var external: Array=[]
static func key_for(point: Vector2)->Vector2i:
	return Vector2i(posmod(roundi(fposmod(float(point.x),CIRCUMFERENCE)*UNITS),300000000),roundi(float(point.y)*UNITS))
func pick(point: Vector2)->int:return int(assignments.get(key_for(point),-1))
static func distance_squared(a: Vector2i,b: Vector2i)->float:
	var dx=absi(a.x-b.x);dx=mini(dx,300000000-dx)
	var dy=a.y-b.y
	return (float(dx)*dx+float(dy)*dy)/(UNITS*UNITS)
func allowed(point: Vector2,variant: int)->bool:
	var key=key_for(point)
	for other in assignments:
		var distance=distance_squared(key,other)
		var kind: int=assignments[other]
		if distance<ANY_DISTANCE*ANY_DISTANCE:return false
		if (kind-BASE)/3==(variant-BASE)/3 and distance<FAMILY_DISTANCE*FAMILY_DISTANCE:return false
		if kind==variant and distance<VARIANT_DISTANCE*VARIANT_DISTANCE:return false
	return true
func build(points: Array[Vector2],seed: int=0x4f444454,rate: float=.045,regions: Dictionary={},attempts: int=8)->Dictionary:
	var unique={}
	for point in points:
		if not point.is_finite():continue
		var key=key_for(point);var region=int(regions.get(key,0))
		if unique.has(key):unique[key].region=mini(unique[key].region,region)
		else:unique[key]={"key":key,"region":region}
	var records: Array=unique.values();var quota=clampi(roundi(records.size()*clampf(rate,0,1)),0,records.size())
	assignments.clear()
	if quota==0:report={"requested":0,"placed":0,"complete":true,"unique_points":records.size(),"attempts":0};return {}
	var targets=region_targets(records,quota,seed);var caps=variant_caps(quota,seed);var best={};var used=0
	for attempt in maxi(1,attempts):
		var result=run_attempt(records,quota,caps,targets,seed,attempt);used+=1
		if best.is_empty() or result.count>best.count:best=result
		if best.count==quota:break
	assignments=best.plan
	report={"requested":quota,"placed":assignments.size(),"complete":assignments.size()==quota,"unique_points":records.size(),"attempts":used,"variant_counts":best.variant_counts,"region_counts":best.region_counts,"region_targets":targets,"reason":"complete" if assignments.size()==quota else "search_shortfall"}
	return assignments.duplicate()
func run_attempt(records: Array,quota: int,caps: PackedInt32Array,targets: Dictionary,seed: int,attempt: int)->Dictionary:
	var salt=mix32(seed^((attempt+1)*0x1f123bb5));var ordered=[]
	for record in records:ordered.append({"key":record.key,"region":record.region,"priority":hash_key(record.key,salt)})
	ordered.sort_custom(func(a,b):return a.priority<b.priority if a.priority!=b.priority else (a.key.x<b.key.x or (a.key.x==b.key.x and a.key.y<b.key.y)))
	var plan={};var accepted=[];var grid={};var counts=PackedInt32Array();counts.resize(COUNT);counts.fill(0)
	var regional_counts={};var regional_variants={}
	for region in targets:
		regional_counts[region]=0;var values=PackedInt32Array();values.resize(COUNT);values.fill(0);regional_variants[region]=values
	for entry in external:
		var item={"key":key_for(entry.point),"variant":int(entry.variant)-BASE}
		insert(item,accepted,grid)
	# Preserve each site's proportional quota: sparse scenes must stay rare too.
	for pass_index in 1:
		for record in ordered:
			if plan.size()>=quota:break
			var key: Vector2i=record.key;var region: int=record.region
			if plan.has(key) or (pass_index==0 and regional_counts[region]>=targets[region]):continue
			var local: PackedInt32Array=regional_variants[region]
			var variant=choose(key,accepted,grid,counts,caps,local,quota,salt)
			if variant<0:continue
			plan[key]=BASE+variant;counts[variant]+=1;local[variant]+=1;regional_variants[region]=local;regional_counts[region]+=1
			insert({"key":key,"variant":variant},accepted,grid)
	return {"plan":plan,"count":plan.size(),"variant_counts":counts,"region_counts":regional_counts}
func insert(item: Dictionary,accepted: Array,grid: Dictionary):
	var index=accepted.size();accepted.append(item);var cell=cell_for(item.key)
	if not grid.has(cell):grid[cell]=[]
	grid[cell].append(index)
func choose(key: Vector2i,accepted: Array,grid: Dictionary,counts: PackedInt32Array,caps: PackedInt32Array,local: PackedInt32Array,quota: int,salt: int)->int:
	var blocked=PackedByteArray();blocked.resize(COUNT);blocked.fill(0)
	var families=PackedByteArray();families.resize(4);families.fill(0);var cell=cell_for(key)
	var steps=ceili((VARIANT_DISTANCE+MARGIN)/CELL)
	for dy in range(-steps,steps+1):
		for dx in range(-steps,steps+1):
			for index in grid.get(Vector2i(posmod(cell.x+dx,COLUMNS),cell.y+dy),[]):
				var other: Dictionary=accepted[index];var distance=distance_squared(key,other.key)
				if distance<pow(ANY_DISTANCE+MARGIN,2):return -1
				var kind: int=other.variant
				if distance<pow(FAMILY_DISTANCE+MARGIN,2):families[kind/3]=1
				if distance<pow(VARIANT_DISTANCE+MARGIN,2):blocked[kind]=1
	var selected=-1;var best=0x7fffffffffffffff;var tie_best=MASK32
	for kind in COUNT:
		if counts[kind]>=caps[kind] or blocked[kind]!=0 or families[kind/3]!=0:continue
		var score=int(counts[kind])*(quota+1)+int(local[kind]);var tie=hash_key(key,salt^mix32(kind+0x6a09e667))
		if score<best or (score==best and tie<tie_best):selected=kind;best=score;tie_best=tie
	return selected
func region_targets(records: Array,quota: int,seed: int)->Dictionary:
	var sizes={}
	for record in records:sizes[record.region]=int(sizes.get(record.region,0))+1
	var targets={};var remainder=[];var allocated=0
	for region in sizes:
		var raw=float(sizes[region])*quota/records.size();targets[region]=floori(raw);allocated+=targets[region]
		remainder.append({"region":region,"fraction":raw-floorf(raw),"tie":mix32(int(region)^seed)})
	remainder.sort_custom(func(a,b):return a.fraction>b.fraction if a.fraction!=b.fraction else (a.tie<b.tie if a.tie!=b.tie else a.region<b.region))
	for i in quota-allocated:targets[remainder[i].region]+=1
	return targets
func variant_caps(quota: int,seed: int)->PackedInt32Array:
	var caps=PackedInt32Array();caps.resize(COUNT);caps.fill(quota/COUNT);var order=[]
	for kind in COUNT:order.append(kind)
	order.sort_custom(func(a,b):var ha=mix32(seed^(a+0x510e527f));var hb=mix32(seed^(b+0x510e527f));return ha<hb if ha!=hb else a<b)
	for i in quota%COUNT:caps[order[i]]+=1
	return caps
func cell_for(key: Vector2i)->Vector2i:return Vector2i(floori(float(key.x)/(CELL*UNITS)),floori(float(key.y)/(CELL*UNITS)))
static func hash_key(key: Vector2i,salt: int)->int:return mix32(mix32(key.x)^mix32(key.y+0x9e3779b9)^mix32(salt))
static func mix32(value: int)->int:
	var mixed=value&MASK32;mixed=(((mixed>>16)^mixed)*0x45d9f3b)&MASK32;mixed=(((mixed>>16)^mixed)*0x45d9f3b)&MASK32
	return ((mixed>>16)^mixed)&MASK32
