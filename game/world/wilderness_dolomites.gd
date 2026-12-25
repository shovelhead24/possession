extends "res://world/wilderness_valley.gd"
## The Dolomites round the nearest great tower: the Ansiei valley under the
## Marmarole, with a road through it past the tower's foot. Everything it does
## is in wilderness_valley.gd; only the place differs.

func describe() -> void:
	title="Dolomites";button_name="DriveDolomites";button_text="Drive the Dolomites"
	snow=Vector2(1520,1900)
	# Pale limestone, in beds.
	rock_tint=Vector3(1.38,1.29,1.17);strata=1.0
	terrain=preload("res://world/region_terrain.gd").new()
	terrain.folder="res://assets/terrain/dolomites/"

func viewpoints() -> Array:
	var foot := Vector2(terrain.info.pad.arc,terrain.info.pad.lateral)
	var tower := Vector3(foot.x,terrain.surface_height(foot)+900.0,foot.y)
	return [["Wilderness / Dolomites, the tower",above_track(30,0.0,60.0),tower],
		["Wilderness / Dolomites, the tower's foot",above_track(int(terrain.track.size()*.36),0.0,25.0),tower-Vector3(0,650,0)],
		["Wilderness / Dolomites, the Marmarole",Vector3(24300,700,2600),Vector3(25600,900,-3400)]]
