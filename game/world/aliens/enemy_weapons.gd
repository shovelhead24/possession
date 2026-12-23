extends RefCounted
## What the reptile soldiers fire. Add a weapon here, not in the soldier.
## kind: "bolt" flies in bolts.gd, "rocket" in enemy_rocket.gd.
## windup: seconds of warning before the shot. interval: seconds after it.
const RIFLE={"name":"Plasma rifle","kind":"bolt","damage":8,"speed":28,"range":110.0,"windup":.65,"interval":1.9,"color":Color(.12,1,.65)}
const CAPTAIN_RIFLE={"name":"Captain's rifle","kind":"bolt","damage":12,"speed":40,"range":110.0,"windup":.2,"interval":.4,"color":Color(1,.07,.035)}
## lock: the aim stops following this long before launch.
## cover_share: part of the blast that reaches someone behind a rock.
const ROCKET={"name":"Rocket","kind":"rocket","damage":70.0,"speed":21.0,"range":90.0,"windup":1.7,"lock":.5,"interval":7.0,"radius":7.0,"cover_share":.5,"closest":11.0,"color":Color(1,.42,.06)}

static func issue(elite: bool,rocketeer: bool) -> Dictionary:
	if elite:return CAPTAIN_RIFLE
	return ROCKET if rocketeer else RIFLE
