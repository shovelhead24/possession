extends "res://benchmarks/check_showcase_explosives.gd"
## Exercise both live projectiles on every accepted showcase base.
func run():
	var sites: Array=JSON.parse_string(FileAccess.get_file_as_string("res://assets/showcases/manifest.json"))
	assert(sites.size()==4)
	for site in sites:
		Ring.reset_origin()
		var arena=ArenaFixture.new();root.add_child(arena)
		arena.destruction=DestructionFixture.new()
		arena.destruction.save_path=ProjectSettings.globalize_path("res://../../sky-test/all-showcase-explosives-"+str(Time.get_ticks_usec())+".json")
		arena.showcases=ShowcaseFixture.new();arena.add_child(arena.showcases);arena.showcases.sites=[site]
		var showcase=(load("res://assets/showcases/"+site.id+".scn") as PackedScene).instantiate()
		arena.add_child(showcase);showcase.position=Ring.point(site.arc,site.base,site.lateral);arena.showcases.instances=[showcase]
		arena.showcase_edits=load("res://world/showcase_sdf_edits.gd").new();arena.add_child(arena.showcase_edits);arena.showcase_edits.setup(arena)
		var weapon=WeaponFixture.new();weapon.arena=arena;arena.add_child(weapon)
		await physics_frame;await physics_frame
		var arc=float(site.arc)+float(site.landing[0])+5.3
		var lateral=float(site.lateral)+float(site.landing[2])+5.7
		var source=arena.showcase_edits.sites[0].source
		var point=Ring.point(arc,source.surface_height(Vector2(arc,lateral)),lateral)
		var before=probe(arena,point);assert(not before.is_empty(),"No ground for "+str(site.id))
		var up=Ring.up_at(before.position)
		var grenade=Grenade.new();grenade.arena=arena;grenade.radial_gravity=true;arena.add_child(grenade)
		grenade.global_position=before.position+up*.13;grenade.remaining=.01;grenade.resting=true
		await wait_for_cut(arena.showcase_edits,1)
		var after=probe(arena,point);assert(not after.is_empty(),"Missing crater floor on "+str(site.id))
		var grenade_depth=(before.position-after.position).dot(up)
		assert(grenade_depth>.1,"Grenade failed on "+str(site.id))
		arc+=30;point=Ring.point(arc,source.surface_height(Vector2(arc,lateral)),lateral)
		before=probe(arena,point);assert(not before.is_empty());up=Ring.up_at(before.position)
		var rocket=Rocket.new();rocket.weapon=weapon;rocket.velocity=-up*Rocket.SPEED;rocket.origin=before.position+up*4
		arena.add_child(rocket);rocket.global_position=rocket.origin
		await wait_for_cut(arena.showcase_edits,2)
		after=probe(arena,point);assert(not after.is_empty())
		var rocket_depth=(before.position-after.position).dot(up)
		assert(rocket_depth>.1,"Rocket failed on "+str(site.id))
		print("SHOWCASE_PROJECTILES ",site.id," grenade_depth=",grenade_depth," rocket_depth=",rocket_depth)
		arena.queue_free();await process_frame
	print("ALL_SHOWCASE_EXPLOSIVES_PASS")
	quit()
