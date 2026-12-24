extends Node3D
## Real light cast by plasma bolts, the player's and the reptiles'. A few
## shadowless lamps are shared out among the bolts nearest the camera, so a long
## fight costs no more than a short one. The loading warm-up already draws every
## material under a lamp of this kind, so the first shot costs no stall.
const LAMPS := 6
const FAR := 90.0
const RANGE := 8.0
const ENERGY := 5.0
const FLASH_RANGE := 10.0
const FLASH_ENERGY := 9.0
const FLASH_TIME := .22
## Bluer than the bolt itself: brown grass turns a paler blue grey or green.
const PLAYER := Color(.08,.37,1)
const PLAYER_BOOST := 2.4
var arena: Node3D
var lamps: Array[OmniLight3D]=[]
## Where enemy bolts have just struck. The player's own strikes are plasma.bursts.
var flashes: Array=[]
var enabled := true

func setup(owner_arena: Node3D) -> void:
	arena=owner_arena
	# After the bolts have been drawn for this frame.
	process_priority=110
	for i in LAMPS:
		var lamp=OmniLight3D.new();lamp.shadow_enabled=false;lamp.light_specular=.4;lamp.omni_attenuation=1.1
		lamp.physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF;lamp.visible=false
		add_child(lamp);lamps.append(lamp)
	if arena.aliens:arena.aliens.bolts.struck.connect(func(point,color):flashes.append({"point":point,"color":color,"age":0.0}))

func origin_shifted(delta: Vector3) -> void:
	for flash in flashes:flash.point-=delta

func sources() -> Array:
	var found: Array=[]
	var plasma=arena.weapons.plasma if arena.weapons else null
	if plasma:
		var part: float=Engine.get_physics_interpolation_fraction()
		for bolt in plasma.bolts:found.append([bolt.previous.lerp(bolt.point,part),PLAYER,PLAYER_BOOST,false])
		for burst in plasma.bursts:found.append([burst.point,PLAYER,PLAYER_BOOST*(1.0-burst.age/FLASH_TIME),true])
	if arena.aliens:
		for bolt in arena.aliens.bolts.bolts:found.append([bolt.point,bolt.color,1.0,false])
	if arena.get("friendlies"):found.append_array(arena.friendlies.rounds.lights())
	for flash in flashes:found.append([flash.point,flash.color,1.0-flash.age/FLASH_TIME,true])
	return found

func _process(delta: float) -> void:
	for flash in flashes:flash.age+=delta
	if not flashes.is_empty():flashes=flashes.filter(func(f):return f.age<FLASH_TIME)
	var found: Array=sources() if enabled else []
	if found.is_empty() and not lamps[0].visible:return
	var eye: Vector3=arena.get_viewport().get_camera_3d().global_position
	for item in found:item.append(eye.distance_to(item[0]))
	found=found.filter(func(item):return item[4]<FAR)
	found.sort_custom(func(a,b):return a[4]<b[4])
	# The furthest lit bolt is dimmed towards the first unlit one, so a lamp that
	# changes hands does not blink.
	var edge: float=found[LAMPS][4] if found.size()>LAMPS else FAR
	for i in LAMPS:
		var lamp=lamps[i];lamp.visible=i<found.size()
		if not lamp.visible:continue
		var item: Array=found[i]
		var power: float=maxf(item[2],0)*clampf((edge-item[4])/(edge*.25),0,1)
		lamp.global_position=item[0];lamp.light_color=item[1]
		lamp.omni_range=FLASH_RANGE if item[3] else RANGE
		lamp.light_energy=(FLASH_ENERGY if item[3] else ENERGY)*power
