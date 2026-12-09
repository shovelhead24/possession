extends RefCounted
## Ten structurally authored evergreens, not copies differentiated by transforms.
## The current firs keep their exact saved IDs, meshes and original LODs. Seven
## distinct pine source meshes are occasional accents, with their own authored
## LOD0..2 geometry and matching billboard textures. Source assets are unchanged.
## Weights are relative frequencies; cluster selection is owned by placement.
const DEFINITIONS: Array[Dictionary]=[
	{"id":"Christmas tree","name":"Full fir","source":"Christmas tree","weight":38.0,"profile":{"shape":"dense layered crown","pack":"fir","tint":Vector3.ONE}},
	{"id":"Christmas tree_2","name":"Needle fir","source":"Christmas tree_2","weight":24.0,"profile":{"shape":"narrow pointed crown","pack":"fir","tint":Vector3.ONE}},
	{"id":"Christmas tree_3","name":"Broad fir","source":"Christmas tree_3","weight":13.0,"profile":{"shape":"wide low boughs","pack":"fir","tint":Vector3.ONE}},
	{"id":"wilderness_pine_umbrella","name":"Umbrella pine","source":"Pine_big_2","weight":6.0,"profile":{"shape":"broad raised crown","pack":"pine","tint":Vector3(.76,.84,.74)}},
	{"id":"wilderness_pine_sparse","name":"Sparse tiered pine","source":"Pine_big_3","weight":5.0,"profile":{"shape":"exposed trunk and separated branch tiers","pack":"pine","tint":Vector3(.76,.84,.74)}},
	{"id":"wilderness_pine_irregular","name":"Irregular pine","source":"Pine_medium_1","weight":4.0,"profile":{"shape":"uneven open boughs","pack":"pine","tint":Vector3(.76,.84,.74)}},
	{"id":"wilderness_pine_layered","name":"Open crown pine","source":"Pine_medium_2","weight":3.0,"profile":{"shape":"broad separated upper branches","pack":"pine","tint":Vector3(.76,.84,.74)}},
	{"id":"wilderness_pine_young","name":"Young cone pine","source":"Pine_small_1","weight":3.0,"profile":{"shape":"short trunk and triangular young crown","pack":"pine","tint":Vector3(.76,.84,.74)}},
	{"id":"wilderness_pine_low","name":"Low branched pine","source":"Pine_sapling_1","weight":2.0,"profile":{"shape":"wide asymmetric lower branches","pack":"pine","tint":Vector3(.76,.84,.74)}},
	{"id":"wilderness_pine_bushy","name":"Bushy young pine","source":"Pine_sapling_3","weight":2.0,"profile":{"shape":"dense low crown and upright growing tip","pack":"pine","tint":Vector3(.76,.84,.74)}},
]
