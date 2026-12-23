extends SceneTree
## Re-centring the world must teleport walking bodies, not sweep them past every
## trunk on the way. Compares one soldier-sized body moved both ways among 8,000
## shapes. Headless, a few seconds.
## Diagonal, so the box around the whole move covers the groves.
const FAR := Vector3(200,0,2020)
var failures := 0
func expect(ok: bool, label: String):
	print("ORIGIN_TELEPORT ","PASS " if ok else "FAIL ",label);failures+=int(not ok)
func _initialize():run()
func shape(node: Node3D, form: Shape3D, at: Vector3):
	var c=CollisionShape3D.new();c.shape=form;c.position=at;node.add_child(c)
func run():
	var service=load("res://world/performance_floating_origin.gd").new()
	var world=Node3D.new();root.add_child(world)
	var trunk=CapsuleShape3D.new();trunk.height=6;trunk.radius=.3
	for i in 200:
		var grove=StaticBody3D.new()
		for j in 40:shape(grove,trunk,Vector3((j%8)*5+80,3,(j/8)*2))
		grove.position=Vector3(0,0,6+i*10);world.add_child(grove)
	var slab=BoxShape3D.new();slab.size=Vector3(60,1,6)
	for spot in [Vector3.ZERO,FAR]:
		var ground=StaticBody3D.new();shape(ground,slab,Vector3(0,-.5,0));ground.position=spot;world.add_child(ground)
	var unit=CharacterBody3D.new();var body=CapsuleShape3D.new();body.radius=.28;body.height=1.3
	shape(unit,body,Vector3(0,.65,0));world.add_child(unit);unit.collision_mask=7;unit.collision_layer=2;unit.platform_floor_layers=0
	unit.position.y=.05;await physics_frame;await physics_frame
	var worst={}
	for safe in [false,true]:
		worst[safe]=0
		for i in 6:
			await physics_frame
			var spot: Vector3=(FAR if i%2==0 else Vector3.ZERO)+Vector3(0,.02,0);unit.global_position=spot
			if safe:service.teleport(unit)
			for tick in 5:
				await physics_frame
				var began=Time.get_ticks_usec();unit.velocity=Vector3(0,-.5,0);unit.move_and_slide()
				worst[safe]=maxi(worst[safe],Time.get_ticks_usec()-began)
			expect(unit.is_on_floor() and unit.global_position.distance_to(spot)<.2,"stands where it was put, teleport %s"%safe)
	print("ORIGIN_TELEPORT slowest step usec: swept ",worst[false],", teleported ",worst[true])
	expect(worst[true]*4<worst[false],"teleporting avoids testing the trunks in between")
	service.free();world.free();quit(0 if failures==0 else 1)
