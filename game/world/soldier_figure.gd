extends Node3D
## The human figure: on foot with a rifle, seated, or standing at the Warthog's
## gun. Faces -Z with its feet at the origin. The source figure is 1.89 m tall;
## 1.75 m matches the player's own eye height and fits the Warthog.
const SIZE := .925
const HIPS := 1.033
const CLIPS := {"idle":"rifle aiming idle","walk":"walking","run":"rifle run","fire":"firing rifle","hit":"hit reaction"}
## Turns a body-space hip track into this skeleton's own space, which lies on its back.
const UPRIGHT := Basis(Vector3(1,0,0),Vector3(0,0,-1),Vector3(0,1,0))
static var clips := {}
var body: Node3D
var skeleton: Skeleton3D
var animation: AnimationPlayer
var rifle: Node3D
var rifle_grip: BoneAttachment3D
var bones := {}

func setup(model: Node3D) -> void:
	body=model;add_child(body);body.rotation.y=PI;scale=Vector3.ONE*SIZE
	for player in body.find_children("*","AnimationPlayer",true,false): player.free()
	skeleton=body.find_children("*","Skeleton3D",true,false)[0]
	for i in skeleton.get_bone_count(): bones[skeleton.get_bone_name(i).trim_prefix("mixamorig_")]=i

static func clip(name: String) -> Animation:
	if clips.has(name): return clips[name]
	var library: AnimationLibrary=load("res://shooter animation/"+CLIPS[name]+".fbx")
	var made: Animation=library.get_animation("mixamo_com").duplicate(true)
	for track in range(made.get_track_count()-1,-1,-1):
		if made.track_get_type(track)==Animation.TYPE_POSITION_3D:
			if not String(made.track_get_path(track)).ends_with("Hips"): made.remove_track(track);continue
			# Keep the bob, drop the travel: the soldier's body does the moving.
			for key in made.track_get_key_count(track):
				var at: Vector3=made.track_get_key_value(track,key)
				made.track_set_key_value(track,key,UPRIGHT*Vector3(0,at.y,0)*100.0)
		elif made.track_get_type(track)==Animation.TYPE_ROTATION_3D and String(made.track_get_path(track)).ends_with("Hips"):
			for key in made.track_get_key_count(track): made.track_set_key_value(track,key,Quaternion(UPRIGHT)*made.track_get_key_value(track,key))
	made.loop_mode=Animation.LOOP_LINEAR if name in ["idle","walk","run"] else Animation.LOOP_NONE
	clips[name]=made;return made

func arm(weapon: Node3D) -> void:
	animation=AnimationPlayer.new();skeleton.get_parent().add_child(animation)
	var library := AnimationLibrary.new()
	for name in CLIPS: library.add_animation(name,clip(name))
	animation.add_animation_library("",library)
	rifle=weapon
	play("idle");animation.seek(.5,true)
	# In the aiming pose the rifle points straight ahead; keep it to the hand from there.
	rifle_grip=BoneAttachment3D.new();rifle_grip.bone_name="mixamorig_RightHand";skeleton.add_child(rifle_grip)
	rifle_grip.add_child(rifle)
	var hand := joint("RightHand");var ahead := joint("LeftHand")-hand;ahead.y*=.35
	rifle.global_transform=global_transform*Transform3D(Basis.looking_at(Vector3(ahead.x*.35,ahead.y,ahead.z)),hand+Vector3(0,.05,-.07))
	rifle_grip.set_meta("held",rifle.transform)

func play(name: String,speed := 1.0) -> void:
	if animation.current_animation!=name: animation.play(name,.18)
	animation.speed_scale=speed

func held() -> void:
	if rifle.get_parent()!=rifle_grip: rifle.reparent(rifle_grip,false)
	rifle.transform=rifle_grip.get_meta("held");rifle.show()

func muzzle() -> Vector3: return rifle.global_transform*Vector3(0,.02,-.62)

## Joint position in this figure's own space.
func joint(name: String) -> Vector3:
	return global_transform.affine_inverse()*(skeleton.global_transform*skeleton.get_bone_global_pose(bones[name]).origin)

func to_bones(point: Vector3) -> Vector3: return skeleton.global_transform.affine_inverse()*(global_transform*point)

func aim(name: String,target: Vector3) -> void:
	var pose := skeleton.get_bone_global_pose(bones[name]);var way := to_bones(target)-pose.origin
	if way.length_squared()<.0001: return
	var turn := Quaternion(pose.basis.y.normalized(),way.normalized())
	skeleton.set_bone_global_pose(bones[name],Transform3D(Basis(turn)*pose.basis,pose.origin))

## Bend a limb so its end reaches the target, with the middle joint towards the pole.
func reach(upper: String,lower: String,tip: String,target: Vector3,pole: Vector3) -> void:
	var from := joint(upper);var middle := joint(lower)
	var first := from.distance_to(middle);var second := middle.distance_to(joint(tip))
	var axis := (target-from).normalized();var gap := minf(from.distance_to(target),first+second-.005)
	var along := (first*first-second*second+gap*gap)/(2.0*gap)
	var bend := (pole-axis*pole.dot(axis)).normalized()
	aim(upper,from+axis*along+bend*sqrt(maxf(0,first*first-along*along)))
	aim(lower,target)

func hands(right: Vector3,left: Vector3,ahead: Vector3) -> void:
	for side in [["Right",right,1.0],["Left",left,-1.0]]:
		reach(side[0]+"Arm",side[0]+"ForeArm",side[0]+"Hand",side[1],Vector3(side[2],-.9,.7))
		aim(side[0]+"Hand",side[1]+ahead)
		for finger in ["Index","Middle","Ring","Pinky"]:
			for part in ["1","2","3"]:
				var i: int=bones[side[0]+"Hand"+finger+part]
				skeleton.set_bone_pose_rotation(i,skeleton.get_bone_rest(i).basis.get_rotation_quaternion()*Quaternion(Vector3.RIGHT,-.7))

func rest(drop: float,lean: float) -> void:
	if animation: animation.stop(true)
	skeleton.reset_bone_poses()
	var hips := skeleton.get_bone_global_pose(bones.Hips);hips.origin=to_bones(Vector3(0,HIPS-drop,0));skeleton.set_bone_global_pose(bones.Hips,hips)
	var i: int=bones.Spine
	skeleton.set_bone_pose_rotation(i,skeleton.get_bone_rest(i).basis.get_rotation_quaternion()*Quaternion(Vector3.RIGHT,lean))

func sit() -> void:
	rest(0,-.08)
	for side in [["Right",1.0],["Left",-1.0]]:
		var hip := joint(side[0]+"UpLeg")
		reach(side[0]+"UpLeg",side[0]+"Leg",side[0]+"Foot",hip+Vector3(side[1]*.03,-.33,-.66),Vector3(side[1]*.15,1,-.2))
		aim(side[0]+"Foot",joint(side[0]+"Foot")+Vector3(side[1]*.04,-.05,-1))

## Hands on a wheel, given in world space.
func drive(wheel: Vector3,across: Vector3) -> void:
	sit()
	if rifle: rifle.hide()
	var middle := to_local(wheel);var side := (global_basis.orthonormalized().inverse()*across).normalized()*.13
	hands(middle+side+Vector3(0,0,.05),middle-side+Vector3(0,0,.05),Vector3(0,.12,-.1))

## Seated with the rifle up, pointing along a direction in this figure's space.
func ride(way: Vector3) -> void:
	sit()
	var i: int=bones.Spine1
	skeleton.set_bone_pose_rotation(i,skeleton.get_bone_rest(i).basis.get_rotation_quaternion()*Quaternion(Vector3.UP,atan2(-way.x,-way.z)*.6))
	var shoulder := joint("RightArm")
	var pose := Transform3D(Basis.looking_at(way,Vector3.UP),shoulder+Vector3(-.03,-.06,0)+way*.32)
	if rifle:
		if rifle.get_parent()!=self: rifle.reparent(self,false)
		rifle.show();rifle.transform=pose.scaled_local(Vector3.ONE/SIZE)
	hands(pose*Vector3(.02,-.09,.02),pose*Vector3(-.02,-.07,-.3),way*.1)

## Standing with bent knees and both hands on grips given in world space.
func man_gun(right: Vector3,left: Vector3,ahead: Vector3) -> void:
	rest(.17,.24)
	if rifle: rifle.hide()
	for side in [["Right",1.0,-.10],["Left",-1.0,.12]]:
		reach(side[0]+"UpLeg",side[0]+"Leg",side[0]+"Foot",Vector3(side[1]*.2,.10,side[2]),Vector3(side[1]*.2,0,-1))
		aim(side[0]+"Foot",joint(side[0]+"Foot")+Vector3(side[1]*.06,-.1,-.16))
	hands(to_local(right),to_local(left),(global_basis.orthonormalized().inverse()*ahead).normalized()*.1)
