extends SceneTree
## Independent source inventory: every row on Halopedia's Structure page,
## including the two additional Tempest natural entries. No player saves used.
const Catalog=preload("res://world/forge_structure_catalog.gd")
const EXPECTED={
	"Building Blocks":[
		"Block, 1x1","Block, 1x1, Flat","Block, 1x1, Short","Block, 1x1, Tall","Block, 1x1, Tall and Thin",
		"Block, 1x2","Block, 1x4","Block, 2x1, Flat","Block, 2x2","Block, 2x2 Flat","Block, 2x2, Short","Block, 2x2, Tall",
		"Block, 2x3","Block, 2x4","Block, 3x1, Flat","Block, 3x3","Block, 3x3, Flat","Block, 3x3, Short","Block, 3x3, Tall",
		"Block, 3x4","Block, 4x4","Block, 4x4, Flat","Block, 4x4, Short","Block, 4x4, Tall","Block, 5x1, Short","Block, 5x5, Flat",
	],
	"Bridges and Platforms":[
		"Bridge, Small","Bridge, Medium","Bridge, Large","Bridge, XLarge","Bridge, Diagonal","Bridge, Diag, Small",
		"Dish","Dish, Open","Corner, 45 Degrees","Corner, 2x2","Corner, 4x4","Landing Pad","Platform, Ramped",
		"Platform, Large","Platform, XL","Platform, XXL","Platform, Y","Platform, Y, Large","Sniper Nest","Staircase","Walkway, Large",
	],
	"Buildings":[
		"Bunker, Small","Bunker, Small, Covered","Bunker, Box","Bunker, Round","Bunker, Ramp","Pyramid",
		"Tower, 2 Story","Tower, 3 Story","Tower, Tall","Room, Double","Room, Triple",
	],
	"Decorative":[
		"Antenna, Small","Antenna, Satellite","Brace","Brace, Large","Brace, Tunnel","Column","Cover","Cover, Crenellation",
		"Cover, Glass","Glass Sail","Railing, Small","Railing, Medium","Railing, Long","Teleporter Frame","Strut","Large Walkway Cover",
	],
	"Doors, Windows, and Walls":[
		"Door","Door, Double","Window","Window, Double","Wall","Wall, Double","Wall, Corner","Wall, Curved",
		"Wall, Coliseum","Window, Coliseum","Tunnel, Short","Tunnel, Long",
	],
	"Inclines":[
		"Bank, 1x1","Bank, 1x2","Bank, 2x1","Bank, 2x2","Ramp, 1x2","Ramp, 1x2, Shallow","Ramp, 2x2","Ramp, 2x2, Steep",
		"Ramp, Circular, Small","Ramp, Circular, Large","Ramp, Bridge, Small","Ramp, Bridge, Medium","Ramp, Bridge, Large","Ramp, XL","Ramp, Stunt",
	],
	"Natural":[
		"Rock, Small","Rock, Flat","Rock, Medium 1","Rock, Medium 2","Rock, Spire 1","Rock, Spire 2","Rock, Seastack","Rock, Arch","Rock, Small 1","Rock, Spire 3",
	],
	"Miscellaneous":["Grid"],
}
const COUNTS=[26,21,11,16,12,15,10,1]
var failures: Array[String]=[]

func check(condition: bool, message: String):
	if not condition:failures.append(message);push_error(message)

func _initialize():
	var ids={};var names={};var counts={};var seeds={};var slug=RegEx.new()
	slug.compile("[^a-z0-9]+")
	check(Catalog.CATEGORIES.size()==8,"Eight source categories required")
	check(Catalog.ENTRIES.size()==112,"All 112 source entries required")
	for entry in Catalog.ENTRIES:
		check(entry.keys().size()==5,"Entry schema must be id/name/category/recipe/params")
		check(entry.has("id") and entry.id is String and not ids.has(entry.id),"Duplicate or invalid ID")
		check(entry.has("name") and entry.name is String and not names.has(entry.name),"Duplicate or invalid item name")
		check(EXPECTED.has(entry.category),"Unknown source category: "+str(entry.category))
		if EXPECTED.has(entry.category):check(entry.name in EXPECTED[entry.category],"Unexpected source item: "+entry.name)
		check(entry.id=="reach_"+slug.sub(entry.name.to_lower(),"_",true).trim_suffix("_"),"Stable source-name key changed: "+entry.name)
		check(entry.recipe is String and not entry.recipe.is_empty(),"Missing procedural recipe: "+entry.id)
		check(entry.params is Dictionary and entry.params.get("size") is Vector3,"Missing size: "+entry.id)
		if entry.params.get("size") is Vector3:
			var size: Vector3=entry.params.size
			check(size.is_finite() and size.x>0 and size.y>0 and size.z>0,"Non-positive size: "+entry.id)
		check(entry.params.get("variant") is String and not entry.params.variant.is_empty(),"Missing variant: "+entry.id)
		if entry.category=="Natural":
			check(entry.params.get("seed") is int and not seeds.has(entry.params.seed),"Rock needs a distinct deterministic seed: "+entry.id)
			seeds[entry.params.seed]=true
		ids[entry.id]=true;names[entry.name]=entry.category;counts[entry.category]=counts.get(entry.category,0)+1
		check(Catalog.find(entry.id)==entry,"ID lookup lost metadata: "+entry.id)
	for i in Catalog.CATEGORIES.size():
		var category: String=Catalog.CATEGORIES[i]
		check(category==EXPECTED.keys()[i],"Source category order changed")
		check(EXPECTED[category].size()==COUNTS[i] and counts.get(category,0)==COUNTS[i],"Wrong category count: "+category)
		for title in EXPECTED[category]:check(names.get(title)==category,"Missing source row: "+category+" / "+title)
	check(Catalog.names().size()==112,"Palette name lookup omitted entries")
	check(Catalog.find("unknown_structure_kind").is_empty(),"Unknown catalogue ID should return no entry")
	# Proportions explicitly documented in the source survive our metre adaptation.
	var base: Vector3=Catalog.find("reach_block_1x1").params.size
	check(is_equal_approx(Catalog.find("reach_block_1x1_flat").params.size.y,base.y*.2),"Flat-height ratio lost")
	check(is_equal_approx(Catalog.find("reach_block_1x1_short").params.size.y,base.y*.5),"Short-height ratio lost")
	check(is_equal_approx(Catalog.find("reach_block_1x1_tall").params.size.y,base.y*2.5),"Tall-height ratio lost")
	check(Catalog.find("reach_block_1x1_tall_and_thin").params.size==Vector3(base.x,base.y*3,base.z*.5),"Tall/thin proportions lost")
	check(is_equal_approx(Catalog.find("reach_block_5x1_short").params.size.y,base.y*.2),"5x1 Short must have flat height")
	var bridge: float=Catalog.find("reach_bridge_small").params.size.z
	for ratio in [["medium",2],["large",3],["xlarge",5]]:
		check(is_equal_approx(Catalog.find("reach_bridge_"+ratio[0]).params.size.z,bridge*ratio[1]),"Bridge length ratio lost")
	check(Catalog.find("reach_rock_small_1").params.source_map=="Tempest","Tempest small-rock variant missing")
	check(Catalog.find("reach_rock_spire_3").params.source_map=="Tempest","Tempest spire variant missing")
	if failures.is_empty():print("FORGE_STRUCTURE_CATALOG_PASS entries=112 category_counts=",COUNTS," stable_ids=true deterministic_rocks=10 documented_ratios=true")
	quit(0 if failures.is_empty() else 1)
