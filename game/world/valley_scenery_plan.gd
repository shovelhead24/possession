extends RefCounted
## Trees and boulders of the Tatra valley, in the form corridor_scenery expects.
## Places come from the bake, which keeps the track clear.
var trees: Array = []
var rocks: Array = []

func build(land: RefCounted) -> void:
	trees.clear();rocks.clear()
	for t in land.info.trees: trees.append({"p":Vector2(t[0],t[1]),"scale":t[2],"yaw":t[3],"shade":t[4]})
	for r in land.info.rocks: rocks.append({"p":Vector2(r[0],r[1]),"radius":r[2],"yaw":r[3],"shape":int(r[4]),"sink":r[5]})
