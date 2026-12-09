extends RefCounted
## Complete item-name inventory from Halopedia's Halo: Reach Structure page.
## https://www.halopedia.org/Forge_objects_in_Halo:_Reach/Structure
## Source revision 1444241, checked 2026-10-30. These are procedural counterparts,
## not extracted game assets. Dimensions adapt a 4 m grid and 3 m storey; only
## explicitly documented proportions are carried over, not claimed original sizes.
const SOURCE_URL="https://www.halopedia.org/Forge_objects_in_Halo:_Reach/Structure"
const SOURCE_REVISION=1444241
const CATEGORIES: Array[String]=[
	"Building Blocks","Bridges and Platforms","Buildings","Decorative",
	"Doors, Windows, and Walls","Inclines","Natural","Miscellaneous",
]
const ENTRIES: Array[Dictionary]=[
	# Building Blocks. Flat=.2, Short=.5 and Tall=2.5 of the base height.
	{"id":"reach_block_1x1","name":"Block, 1x1","category":"Building Blocks","recipe":"block","params":{"size":Vector3(4,3,4),"variant":"standard"}},
	{"id":"reach_block_1x1_flat","name":"Block, 1x1, Flat","category":"Building Blocks","recipe":"block","params":{"size":Vector3(4,.6,4),"variant":"flat"}},
	{"id":"reach_block_1x1_short","name":"Block, 1x1, Short","category":"Building Blocks","recipe":"block","params":{"size":Vector3(4,1.5,4),"variant":"short"}},
	{"id":"reach_block_1x1_tall","name":"Block, 1x1, Tall","category":"Building Blocks","recipe":"block","params":{"size":Vector3(4,7.5,4),"variant":"tall"}},
	{"id":"reach_block_1x1_tall_and_thin","name":"Block, 1x1, Tall and Thin","category":"Building Blocks","recipe":"block","params":{"size":Vector3(4,9,2),"variant":"tall_thin"}},
	{"id":"reach_block_1x2","name":"Block, 1x2","category":"Building Blocks","recipe":"block","params":{"size":Vector3(4,3,8),"variant":"standard"}},
	{"id":"reach_block_1x4","name":"Block, 1x4","category":"Building Blocks","recipe":"block","params":{"size":Vector3(4,3,16),"variant":"standard"}},
	{"id":"reach_block_2x1_flat","name":"Block, 2x1, Flat","category":"Building Blocks","recipe":"block","params":{"size":Vector3(8,.6,4),"variant":"flat"}},
	{"id":"reach_block_2x2","name":"Block, 2x2","category":"Building Blocks","recipe":"block","params":{"size":Vector3(8,3,8),"variant":"standard"}},
	{"id":"reach_block_2x2_flat","name":"Block, 2x2 Flat","category":"Building Blocks","recipe":"block","params":{"size":Vector3(8,.6,8),"variant":"flat"}},
	{"id":"reach_block_2x2_short","name":"Block, 2x2, Short","category":"Building Blocks","recipe":"block","params":{"size":Vector3(8,1.5,8),"variant":"short"}},
	{"id":"reach_block_2x2_tall","name":"Block, 2x2, Tall","category":"Building Blocks","recipe":"block","params":{"size":Vector3(8,7.5,8),"variant":"tall"}},
	{"id":"reach_block_2x3","name":"Block, 2x3","category":"Building Blocks","recipe":"block","params":{"size":Vector3(8,3,12),"variant":"standard"}},
	{"id":"reach_block_2x4","name":"Block, 2x4","category":"Building Blocks","recipe":"block","params":{"size":Vector3(8,3,16),"variant":"standard"}},
	{"id":"reach_block_3x1_flat","name":"Block, 3x1, Flat","category":"Building Blocks","recipe":"block","params":{"size":Vector3(12,.6,4),"variant":"flat"}},
	{"id":"reach_block_3x3","name":"Block, 3x3","category":"Building Blocks","recipe":"block","params":{"size":Vector3(12,3,12),"variant":"standard"}},
	{"id":"reach_block_3x3_flat","name":"Block, 3x3, Flat","category":"Building Blocks","recipe":"block","params":{"size":Vector3(12,.6,12),"variant":"flat"}},
	{"id":"reach_block_3x3_short","name":"Block, 3x3, Short","category":"Building Blocks","recipe":"block","params":{"size":Vector3(12,1.5,12),"variant":"short"}},
	{"id":"reach_block_3x3_tall","name":"Block, 3x3, Tall","category":"Building Blocks","recipe":"block","params":{"size":Vector3(12,7.5,12),"variant":"tall"}},
	{"id":"reach_block_3x4","name":"Block, 3x4","category":"Building Blocks","recipe":"block","params":{"size":Vector3(12,3,16),"variant":"standard"}},
	{"id":"reach_block_4x4","name":"Block, 4x4","category":"Building Blocks","recipe":"block","params":{"size":Vector3(16,3,16),"variant":"standard"}},
	{"id":"reach_block_4x4_flat","name":"Block, 4x4, Flat","category":"Building Blocks","recipe":"block","params":{"size":Vector3(16,.6,16),"variant":"flat"}},
	{"id":"reach_block_4x4_short","name":"Block, 4x4, Short","category":"Building Blocks","recipe":"block","params":{"size":Vector3(16,1.5,16),"variant":"short"}},
	{"id":"reach_block_4x4_tall","name":"Block, 4x4, Tall","category":"Building Blocks","recipe":"block","params":{"size":Vector3(16,7.5,16),"variant":"tall"}},
	# The source explicitly describes this Short entry as flat-height.
	{"id":"reach_block_5x1_short","name":"Block, 5x1, Short","category":"Building Blocks","recipe":"block","params":{"size":Vector3(20,.6,4),"variant":"flat"}},
	{"id":"reach_block_5x5_flat","name":"Block, 5x5, Flat","category":"Building Blocks","recipe":"block","params":{"size":Vector3(20,.6,20),"variant":"flat"}},
	# Bridges and Platforms. Small/Medium/Large/XLarge length ratio is 1/2/3/5.
	{"id":"reach_bridge_small","name":"Bridge, Small","category":"Bridges and Platforms","recipe":"bridge","params":{"size":Vector3(4,.6,8),"variant":"small"}},
	{"id":"reach_bridge_medium","name":"Bridge, Medium","category":"Bridges and Platforms","recipe":"bridge","params":{"size":Vector3(4,.6,16),"variant":"medium"}},
	{"id":"reach_bridge_large","name":"Bridge, Large","category":"Bridges and Platforms","recipe":"bridge","params":{"size":Vector3(4,.6,24),"variant":"large"}},
	{"id":"reach_bridge_xlarge","name":"Bridge, XLarge","category":"Bridges and Platforms","recipe":"bridge","params":{"size":Vector3(4,.6,40),"variant":"xlarge"}},
	{"id":"reach_bridge_diagonal","name":"Bridge, Diagonal","category":"Bridges and Platforms","recipe":"bridge","params":{"size":Vector3(12,.6,12),"variant":"diagonal","angle_degrees":45.0}},
	{"id":"reach_bridge_diag_small","name":"Bridge, Diag, Small","category":"Bridges and Platforms","recipe":"bridge","params":{"size":Vector3(8,.6,8),"variant":"diagonal_small","angle_degrees":45.0}},
	{"id":"reach_dish","name":"Dish","category":"Bridges and Platforms","recipe":"platform","params":{"size":Vector3(24,2.5,12),"variant":"dish","segments":16}},
	{"id":"reach_dish_open","name":"Dish, Open","category":"Bridges and Platforms","recipe":"platform","params":{"size":Vector3(24,2.5,12),"variant":"dish_open","segments":16,"notch":true}},
	{"id":"reach_corner_45_degrees","name":"Corner, 45 Degrees","category":"Bridges and Platforms","recipe":"platform","params":{"size":Vector3(8,.6,8),"variant":"corner_45","angle_degrees":45.0}},
	{"id":"reach_corner_2x2","name":"Corner, 2x2","category":"Bridges and Platforms","recipe":"platform","params":{"size":Vector3(8,.6,8),"variant":"corner_2x2"}},
	{"id":"reach_corner_4x4","name":"Corner, 4x4","category":"Bridges and Platforms","recipe":"platform","params":{"size":Vector3(16,.6,16),"variant":"corner_4x4"}},
	{"id":"reach_landing_pad","name":"Landing Pad","category":"Bridges and Platforms","recipe":"platform","params":{"size":Vector3(24,1,24),"variant":"landing_pad","segments":8}},
	{"id":"reach_platform_ramped","name":"Platform, Ramped","category":"Bridges and Platforms","recipe":"platform","params":{"size":Vector3(8,3,8),"variant":"ramped"}},
	{"id":"reach_platform_large","name":"Platform, Large","category":"Bridges and Platforms","recipe":"platform","params":{"size":Vector3(16,1,16),"variant":"large"}},
	{"id":"reach_platform_xl","name":"Platform, XL","category":"Bridges and Platforms","recipe":"platform","params":{"size":Vector3(24,1,24),"variant":"xl"}},
	{"id":"reach_platform_xxl","name":"Platform, XXL","category":"Bridges and Platforms","recipe":"platform","params":{"size":Vector3(32,1,32),"variant":"xxl"}},
	{"id":"reach_platform_y","name":"Platform, Y","category":"Bridges and Platforms","recipe":"platform","params":{"size":Vector3(12,.6,12),"variant":"y"}},
	{"id":"reach_platform_y_large","name":"Platform, Y, Large","category":"Bridges and Platforms","recipe":"platform","params":{"size":Vector3(24,.6,24),"variant":"y_large"}},
	{"id":"reach_sniper_nest","name":"Sniper Nest","category":"Bridges and Platforms","recipe":"platform","params":{"size":Vector3(8,3,8),"variant":"sniper_nest"}},
	{"id":"reach_staircase","name":"Staircase","category":"Bridges and Platforms","recipe":"platform","params":{"size":Vector3(4,3,8),"variant":"staircase","steps":12}},
	{"id":"reach_walkway_large","name":"Walkway, Large","category":"Bridges and Platforms","recipe":"platform","params":{"size":Vector3(8,.6,16),"variant":"walkway_large"}},
	# Buildings. Hollow interiors and entrances are constructed by the recipes.
	{"id":"reach_bunker_small","name":"Bunker, Small","category":"Buildings","recipe":"arch_bunker","params":{"size":Vector3(8,3,8),"variant":"small"}},
	{"id":"reach_bunker_small_covered","name":"Bunker, Small, Covered","category":"Buildings","recipe":"arch_bunker","params":{"size":Vector3(8,4,8),"variant":"small_covered"}},
	{"id":"reach_bunker_box","name":"Bunker, Box","category":"Buildings","recipe":"arch_bunker","params":{"size":Vector3(12,3,8),"variant":"box"}},
	{"id":"reach_bunker_round","name":"Bunker, Round","category":"Buildings","recipe":"arch_bunker","params":{"size":Vector3(12,3,12),"variant":"round","segments":12}},
	{"id":"reach_bunker_ramp","name":"Bunker, Ramp","category":"Buildings","recipe":"arch_bunker","params":{"size":Vector3(12,4,12),"variant":"ramp"}},
	{"id":"reach_pyramid","name":"Pyramid","category":"Buildings","recipe":"arch_pyramid","params":{"size":Vector3(16,6,16),"variant":"standard"}},
	{"id":"reach_tower_2_story","name":"Tower, 2 Story","category":"Buildings","recipe":"arch_tower","params":{"size":Vector3(8,6,8),"variant":"standard","storeys":2}},
	{"id":"reach_tower_3_story","name":"Tower, 3 Story","category":"Buildings","recipe":"arch_tower","params":{"size":Vector3(8,9,8),"variant":"standard","storeys":3}},
	{"id":"reach_tower_tall","name":"Tower, Tall","category":"Buildings","recipe":"arch_tower","params":{"size":Vector3(8,12,8),"variant":"tall","storeys":4}},
	{"id":"reach_room_double","name":"Room, Double","category":"Buildings","recipe":"arch_room","params":{"size":Vector3(8,3,4),"variant":"double","rooms":2}},
	{"id":"reach_room_triple","name":"Room, Triple","category":"Buildings","recipe":"arch_room","params":{"size":Vector3(12,3,4),"variant":"triple","rooms":3}},
	# Decorative.
	{"id":"reach_antenna_small","name":"Antenna, Small","category":"Decorative","recipe":"arch_antenna","params":{"size":Vector3(1.5,6,1.5),"variant":"small"}},
	{"id":"reach_antenna_satellite","name":"Antenna, Satellite","category":"Decorative","recipe":"arch_antenna","params":{"size":Vector3(4,7,4),"variant":"satellite"}},
	{"id":"reach_brace","name":"Brace","category":"Decorative","recipe":"arch_brace","params":{"size":Vector3(4,3,1),"variant":"standard"}},
	{"id":"reach_brace_large","name":"Brace, Large","category":"Decorative","recipe":"arch_brace","params":{"size":Vector3(8,6,2),"variant":"large"}},
	{"id":"reach_brace_tunnel","name":"Brace, Tunnel","category":"Decorative","recipe":"arch_brace","params":{"size":Vector3(8,4,8),"variant":"tunnel"}},
	{"id":"reach_column","name":"Column","category":"Decorative","recipe":"arch_column","params":{"size":Vector3(1.5,6,1.5),"variant":"standard"}},
	{"id":"reach_cover","name":"Cover","category":"Decorative","recipe":"arch_cover","params":{"size":Vector3(4,1.5,.7),"variant":"standard"}},
	{"id":"reach_cover_crenellation","name":"Cover, Crenellation","category":"Decorative","recipe":"arch_cover","params":{"size":Vector3(4,1.8,.7),"variant":"crenellation"}},
	{"id":"reach_cover_glass","name":"Cover, Glass","category":"Decorative","recipe":"arch_cover","params":{"size":Vector3(4,1.5,.3),"variant":"glass","glass":true}},
	{"id":"reach_glass_sail","name":"Glass Sail","category":"Decorative","recipe":"arch_glass_sail","params":{"size":Vector3(4,6,1),"variant":"standard","glass":true}},
	{"id":"reach_railing_small","name":"Railing, Small","category":"Decorative","recipe":"arch_railing","params":{"size":Vector3(4,1,.2),"variant":"small"}},
	{"id":"reach_railing_medium","name":"Railing, Medium","category":"Decorative","recipe":"arch_railing","params":{"size":Vector3(8,1,.2),"variant":"medium"}},
	{"id":"reach_railing_long","name":"Railing, Long","category":"Decorative","recipe":"arch_railing","params":{"size":Vector3(12,1,.2),"variant":"long"}},
	{"id":"reach_teleporter_frame","name":"Teleporter Frame","category":"Decorative","recipe":"arch_teleporter_frame","params":{"size":Vector3(4,3,1),"variant":"standard"}},
	{"id":"reach_strut","name":"Strut","category":"Decorative","recipe":"arch_strut","params":{"size":Vector3(1,6,1),"variant":"standard"}},
	{"id":"reach_large_walkway_cover","name":"Large Walkway Cover","category":"Decorative","recipe":"arch_walkway_cover","params":{"size":Vector3(8,3,12),"variant":"standard"}},
	# Doors, Windows, and Walls. Reach Door entries are open architectural frames;
	# the existing working sliding/hinged doors retain their own saved identifiers.
	{"id":"reach_door","name":"Door","category":"Doors, Windows, and Walls","recipe":"arch_door","params":{"size":Vector3(4,3,.4),"variant":"standard","opening":2.0}},
	{"id":"reach_door_double","name":"Door, Double","category":"Doors, Windows, and Walls","recipe":"arch_door","params":{"size":Vector3(8,3,.4),"variant":"double","opening":4.0}},
	{"id":"reach_window","name":"Window","category":"Doors, Windows, and Walls","recipe":"arch_window","params":{"size":Vector3(4,3,.4),"variant":"standard","glass":true}},
	{"id":"reach_window_double","name":"Window, Double","category":"Doors, Windows, and Walls","recipe":"arch_window","params":{"size":Vector3(8,3,.4),"variant":"double","glass":true}},
	{"id":"reach_wall","name":"Wall","category":"Doors, Windows, and Walls","recipe":"arch_wall","params":{"size":Vector3(4,3,.4),"variant":"standard"}},
	{"id":"reach_wall_double","name":"Wall, Double","category":"Doors, Windows, and Walls","recipe":"arch_wall","params":{"size":Vector3(8,3,.4),"variant":"double"}},
	{"id":"reach_wall_corner","name":"Wall, Corner","category":"Doors, Windows, and Walls","recipe":"arch_wall","params":{"size":Vector3(4,3,4),"variant":"corner"}},
	{"id":"reach_wall_curved","name":"Wall, Curved","category":"Doors, Windows, and Walls","recipe":"arch_wall","params":{"size":Vector3(8,3,8),"variant":"curved","segments":8}},
	{"id":"reach_wall_coliseum","name":"Wall, Coliseum","category":"Doors, Windows, and Walls","recipe":"arch_wall","params":{"size":Vector3(32,12,1),"variant":"coliseum"}},
	{"id":"reach_window_coliseum","name":"Window, Coliseum","category":"Doors, Windows, and Walls","recipe":"arch_window","params":{"size":Vector3(24,9,1),"variant":"coliseum","glass":true}},
	{"id":"reach_tunnel_short","name":"Tunnel, Short","category":"Doors, Windows, and Walls","recipe":"arch_tunnel","params":{"size":Vector3(4,3,4),"variant":"short"}},
	{"id":"reach_tunnel_long","name":"Tunnel, Long","category":"Doors, Windows, and Walls","recipe":"arch_tunnel","params":{"size":Vector3(4,3,12),"variant":"long"}},
	# Inclines.
	{"id":"reach_bank_1x1","name":"Bank, 1x1","category":"Inclines","recipe":"incline","params":{"size":Vector3(4,1.5,4),"variant":"bank_1x1"}},
	{"id":"reach_bank_1x2","name":"Bank, 1x2","category":"Inclines","recipe":"incline","params":{"size":Vector3(4,1.5,8),"variant":"bank_1x2"}},
	{"id":"reach_bank_2x1","name":"Bank, 2x1","category":"Inclines","recipe":"incline","params":{"size":Vector3(8,1.5,4),"variant":"bank_2x1"}},
	{"id":"reach_bank_2x2","name":"Bank, 2x2","category":"Inclines","recipe":"incline","params":{"size":Vector3(8,1.5,8),"variant":"bank_2x2"}},
	{"id":"reach_ramp_1x2","name":"Ramp, 1x2","category":"Inclines","recipe":"incline","params":{"size":Vector3(4,3,8),"variant":"ramp_1x2"}},
	{"id":"reach_ramp_1x2_shallow","name":"Ramp, 1x2, Shallow","category":"Inclines","recipe":"incline","params":{"size":Vector3(4,1.5,8),"variant":"ramp_1x2_shallow"}},
	{"id":"reach_ramp_2x2","name":"Ramp, 2x2","category":"Inclines","recipe":"incline","params":{"size":Vector3(8,3,8),"variant":"ramp_2x2"}},
	{"id":"reach_ramp_2x2_steep","name":"Ramp, 2x2, Steep","category":"Inclines","recipe":"incline","params":{"size":Vector3(8,6,8),"variant":"ramp_2x2_steep"}},
	{"id":"reach_ramp_circular_small","name":"Ramp, Circular, Small","category":"Inclines","recipe":"incline","params":{"size":Vector3(8,3,8),"variant":"circular_small","segments":16}},
	{"id":"reach_ramp_circular_large","name":"Ramp, Circular, Large","category":"Inclines","recipe":"incline","params":{"size":Vector3(16,6,16),"variant":"circular_large","segments":24}},
	{"id":"reach_ramp_bridge_small","name":"Ramp, Bridge, Small","category":"Inclines","recipe":"incline","params":{"size":Vector3(4,3,8),"variant":"bridge_small"}},
	{"id":"reach_ramp_bridge_medium","name":"Ramp, Bridge, Medium","category":"Inclines","recipe":"incline","params":{"size":Vector3(4,3,16),"variant":"bridge_medium"}},
	{"id":"reach_ramp_bridge_large","name":"Ramp, Bridge, Large","category":"Inclines","recipe":"incline","params":{"size":Vector3(4,6,24),"variant":"bridge_large"}},
	{"id":"reach_ramp_xl","name":"Ramp, XL","category":"Inclines","recipe":"incline","params":{"size":Vector3(8,6,32),"variant":"xl"}},
	{"id":"reach_ramp_stunt","name":"Ramp, Stunt","category":"Inclines","recipe":"incline","params":{"size":Vector3(8,9,24),"variant":"stunt","segments":12}},
	# Natural. Stable seeds retain the method used to generate every rock.
	{"id":"reach_rock_small","name":"Rock, Small","category":"Natural","recipe":"rock","params":{"size":Vector3(4,3,4),"variant":"small","seed":101}},
	{"id":"reach_rock_flat","name":"Rock, Flat","category":"Natural","recipe":"rock","params":{"size":Vector3(8,1.5,6),"variant":"flat","seed":102}},
	{"id":"reach_rock_medium_1","name":"Rock, Medium 1","category":"Natural","recipe":"rock","params":{"size":Vector3(8,6,8),"variant":"medium_1","seed":103}},
	{"id":"reach_rock_medium_2","name":"Rock, Medium 2","category":"Natural","recipe":"rock","params":{"size":Vector3(10,6,6),"variant":"medium_2","seed":104}},
	{"id":"reach_rock_spire_1","name":"Rock, Spire 1","category":"Natural","recipe":"rock","params":{"size":Vector3(5,12,5),"variant":"spire_1","seed":105}},
	{"id":"reach_rock_spire_2","name":"Rock, Spire 2","category":"Natural","recipe":"rock","params":{"size":Vector3(7,15,6),"variant":"spire_2","seed":106}},
	{"id":"reach_rock_seastack","name":"Rock, Seastack","category":"Natural","recipe":"rock","params":{"size":Vector3(16,30,14),"variant":"seastack","seed":107,"source_map":"Forge World"}},
	{"id":"reach_rock_arch","name":"Rock, Arch","category":"Natural","recipe":"rock","params":{"size":Vector3(20,12,6),"variant":"arch","seed":108,"segments":12}},
	{"id":"reach_rock_small_1","name":"Rock, Small 1","category":"Natural","recipe":"rock","params":{"size":Vector3(2,1.5,2),"variant":"small_1","seed":109,"source_map":"Tempest"}},
	{"id":"reach_rock_spire_3","name":"Rock, Spire 3","category":"Natural","recipe":"rock","params":{"size":Vector3(12,18,7),"variant":"spire_3","seed":110,"source_map":"Tempest"}},
	# Miscellaneous. The original Structure root's alignment grid.
	{"id":"reach_grid","name":"Grid","category":"Miscellaneous","recipe":"grid","params":{"size":Vector3(160,.12,160),"variant":"standard","spacing":4.0,"grid":true}},
]

static func names() -> Dictionary:
	var result={}
	for entry in ENTRIES:result[entry.id]=entry.name
	return result

static func find(id: String) -> Dictionary:
	for entry in ENTRIES:
		if entry.id==id:return entry
	return {}
