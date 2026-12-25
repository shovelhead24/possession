extends RefCounted
## Dissolves new grass patches in. Patches that arrive together share a fading
## copy of their material, then go back to the usual one. (Per-patch shader
## values run out at a few hundred patches on this renderer.)
const SECONDS := .7
const COHORT := .15
const SLOTS := 6
## Per slot: seconds since it opened, its patches, and a copy per base material.
var slots: Array[Dictionary] = []
var current := 0

func setup(arena: Node3D, bases: Array) -> void:
	for i in SLOTS:
		var copies := {}
		for base in bases:
			var copy: ShaderMaterial=base.duplicate();arena.showcases.register_wind(copy);copies[base]=copy
			for name in ["wind_strength","wind_gust"]: copy.set_shader_parameter(name,arena.showcases.wind_materials[0].get_shader_parameter(name))
		slots.append({"age":SECONDS,"patches":[],"copies":copies})

func add(patch: GeometryInstance3D, base: Material) -> void:
	if slots.is_empty(): return # Not set up: grass simply appears.
	if slots[current].age>COHORT:
		for i in SLOTS:
			if slots[i].age>=SECONDS: current=i;slots[i].age=0.0;paint(slots[i]);break
	patch.material_override=slots[current].copies[base];slots[current].patches.append(patch)

func update(delta: float, ahead: Vector3) -> void:
	for slot in slots:
		if slot.age>=SECONDS and slot.patches.is_empty(): continue
		slot.age+=delta
		if slot.age<SECONDS: paint(slot,ahead);continue
		for patch in slot.patches:
			if is_instance_valid(patch): patch.material_override=null
		slot.patches.clear()

func paint(slot: Dictionary, ahead := Vector3.ZERO) -> void:
	for copy in slot.copies.values():
		copy.set_shader_parameter("born",slot.age/SECONDS)
		if ahead!=Vector3.ZERO or slot.age>0.0: copy.set_shader_parameter("ahead",ahead)
