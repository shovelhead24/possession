extends SceneTree
## Headless check of the Warthog ride buttons and saved setups. Uses its own
## folder and deletes it afterwards.
class Kit extends Node:
	var vehicles: Array=[]
	var driver_look=Vector2.ZERO
	var shared=0
	func share_tuning(_from):shared+=1
var failures=0
func expect(ok: bool,label: String):
	print("PASS " if ok else "FAIL ",label)
	if not ok:failures+=1
func menu_for(kit: Node,folder: String):
	var menu=preload("res://world/vehicle_menu.gd").new();menu.config_path=folder.path_join("vehicle_tuning.cfg");kit.add_child(menu);return menu
func _initialize():run.call_deferred()
func run():
	var folder=OS.get_user_data_dir().path_join("warthog-setup-check")
	if OS.get_user_data_dir().ends_with("app_userdata/Possession"):
		printerr("refusing the player's profile");quit(1);return
	DirAccess.make_dir_recursive_absolute(folder)
	# A setup from before weight existed must load exactly as it was.
	var old=ConfigFile.new()
	for pair in [["spring_rate",35000.0],["damping",5400.0],["travel_limit",.18],["grip",2.0]]:old.set_value("vehicle",pair[0],pair[1])
	old.save(folder.path_join("vehicle_tuning.cfg"))
	var kit=Kit.new();root.add_child(kit);var car=preload("res://world/wishbone_vehicle.gd").new();kit.add_child(car);car.freeze=true;kit.vehicles=[car]
	var menu=menu_for(kit,folder);await process_frame
	expect(car.spring_rate==35000 and car.damping==5400 and car.mass==800 and car.bump_damping_percent==100 and car.air_steady==0,"an old setup loads unchanged at the old weight")
	menu.save_slot(1);menu.apply_values(menu.RIDES.Heavy)
	var heavy=true
	for key in menu.RIDES.Heavy:heavy=heavy and is_equal_approx(car.get(key),menu.RIDES.Heavy[key])
	expect(heavy and car.grip==2.0,"the heavy ride sets every value and leaves grip alone")
	expect(kit.shared>0,"other Warthogs are told about the change")
	menu.load_slot(1)
	expect(car.spring_rate==35000 and car.damping==5400 and is_equal_approx(car.travel_limit,.18) and car.mass==800,"my setup 1 brings the old values back")
	# The centre of mass moves by the slider from wherever the vehicle was built with it.
	car.center_of_mass=Vector3(0,.54,0)
	menu.apply_values({"balance_side":10.0,"balance_height":-20.0,"balance_forward":30.0})
	expect(car.center_of_mass.is_equal_approx(Vector3(.1,.34,-.3)),"the centre of mass moves right, down and forward")
	menu.save_slot(3);menu.apply_values({"balance_side":0.0,"balance_height":0.0,"balance_forward":0.0})
	expect(car.center_of_mass.is_equal_approx(Vector3(0,.54,0)),"back to standard puts it where it was")
	menu.load_slot(3)
	menu.apply_values(menu.RIDES.Heavy);menu.free();car.free()
	car=preload("res://world/wishbone_vehicle.gd").new();kit.add_child(car);car.freeze=true;kit.vehicles=[car]
	menu=menu_for(kit,folder);await process_frame
	expect(car.mass==2400 and car.damping==13000 and car.stop_damping==9000,"the heavy ride survives a restart")
	expect(car.balance_side==10 and car.center_of_mass.is_equal_approx(Vector3(.1,.4,-.3)),"the centre of mass survives a restart")
	expect(FileAccess.file_exists(menu.slot_path(1)) and not FileAccess.file_exists(menu.slot_path(2)),"only the saved slot exists")
	kit.free()
	for file in DirAccess.get_files_at(folder):DirAccess.remove_absolute(folder.path_join(file))
	DirAccess.remove_absolute(folder)
	print("SETUP_RESULT failures ",failures);quit(0 if failures==0 else 1)
