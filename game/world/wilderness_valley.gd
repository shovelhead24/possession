extends Node
## Attaches a baked mountain region to the running Wilderness, by default the
## Tatra valley (wilderness_dolomites.gd is another): height source, ground
## material, the mountains seen from afar, scenery and ways to get there.
const Ring = preload("res://world/terrain_drive_ring.gd")
const Terrain = preload("res://world/valley_terrain.gd")
## Grid cells per far triangle side, and triangle sides per far block.
const FAR_CELLS := 5
const FAR_BLOCK := 44
## The far view sits just below the detailed tiles and gives way to them.
const FAR_SINK := 1.0
## Beyond FAR_VIEW the same shape is drawn four times coarser, out to HORIZON.
const FAR_VIEW := 16000.0
const HORIZON := 45000.0
const HORIZON_CELLS := 20
var arena: Node3D
var terrain: RefCounted
var material: Material
var far_material: ShaderMaterial
var far_views: Array[MeshInstance3D] = []
var horizon_views: Array[MeshInstance3D] = []
## What sets one region apart from another; see describe().
var title := "Valley"
var button_name := "DriveValley"
var button_text := "Drive the Tatra valley"
## Heights where snow starts and where it covers everything level enough.
var snow := Vector2(980,1250)
var rock_tint := Vector3.ONE
var strata := 0.0

func describe() -> void:
	terrain=Terrain.new()

func folder() -> String:
	return terrain.folder if "folder" in terrain else Terrain.FOLDER
var scenery: Node
var water: Node
var grass: Node3D

func setup(owner_arena: Node3D) -> bool:
	var began := Time.get_ticks_msec()
	arena=owner_arena
	describe()
	var next := terrain;terrain=null
	if not next.configure(arena.source):
		push_error(title+" disabled: its height grid is missing or does not fit the tiles");return false
	terrain=next
	if not make_materials(next): terrain=null;return false
	arena.source.attach(terrain)
	if arena.streamer.cold_source: arena.streamer.cold_source.attach(terrain)
	make_far_view()
	scenery=preload("res://world/corridor_scenery.gd").new();scenery.name=title;add_child(scenery)
	scenery.setup(arena,terrain,preload("res://world/valley_scenery_plan.gd").new())
	water=preload("res://world/valley_water.gd").new();add_child(water);water.setup(arena,terrain)
	grass=preload("res://world/valley_grass.gd").new();add_child(grass);grass.setup(arena,terrain)
	add_viewpoints()
	print("VALLEY_READY ",title," ms ",Time.get_ticks_msec()-began)
	return true

func owns_point(point: Vector3) -> bool:
	return terrain!=null and terrain.owns(arena.streamer.key_at(point))

func _process(_delta: float) -> void:
	if far_material and arena.backdrop:
		far_material.set_shader_parameter("ownership",arena.backdrop.ownership_texture)

## The landscapes' own ground shader, fed from ring position, slope and height.
func make_materials(land: RefCounted) -> bool:
	var landscape: ShaderMaterial=arena.showcase_edits.sites[1].chunks[0].material
	var code: String=landscape.shader.code
	var changes := [
		["void vertex(){p=VERTEX;terrain_height=UV2.x;}",VERTEX_CODE],
		["void fragment(){\n",FRAGMENT_CODE],
		["texture(landscape_variation,UV/4800.0+vec2(.5)).rgb","texture(landscape_variation,mirrored(UV)).rgb"],
		["texture(landscape_character,UV/4800.0+vec2(.5));","texture(landscape_character,mirrored(UV));character.b=0.0;"],
		["mix(vegetation,rock_color,rock_weight)","mix(vegetation,rock_color*rock_tint*(1.0+rock_beds*.09*smoothstep(.35,.75,patches.g)*sin(terrain_height*.045+patches.r*9.0+clumps.g*2.0)),rock_weight)"],
		[" vec3 n=normalize(NORMAL);"," vec3 n=shape_normal;"],
		[" float snow=COLOR.b*smoothstep(snow_start,snow_full,terrain_height);\n ALBEDO=mix(soil,vec3(.78,.82,.84),snow);",BLEND_CODE],
	]
	for change in changes:
		if code.count(change[0])!=1:
			push_error("Valley ground no longer matches the landscape shader: "+change[0]);return false
		code=code.replace(change[0],change[1])
	# Vertex colour carries rock and snow in the landscapes.
	code=code.replace("COLOR.g","ground.g").replace("COLOR.a","ground.a")
	var picture := Image.load_from_file(folder()+"ground.png")
	picture.generate_mipmaps()
	var texture := ImageTexture.create_from_image(picture)
	var made: Array[ShaderMaterial]=[]
	for far in [false,true]:
		var result := landscape.duplicate() as ShaderMaterial
		var shader := Shader.new()
		shader.code=code.replace("shader_type spatial;","shader_type spatial;\n#define FAR_VIEW" if far else "shader_type spatial;")
		result.shader=shader
		result.set_shader_parameter("valley_ground",texture)
		result.set_shader_parameter("rock_tint",rock_tint);result.set_shader_parameter("rock_beds",strata)
		result.set_shader_parameter("snow_start",snow.x);result.set_shader_parameter("snow_full",snow.y)
		result.set_shader_parameter("valley_start",land.area.position)
		result.set_shader_parameter("valley_size",land.area.size)
		result.set_shader_parameter("regional_phase",Vector2(.31,.52))
		result.set_shader_parameter("tracks_enabled",false)
		for name in ["satellite","home_origin","home_span","ring_radius"]: result.set_shader_parameter(name,arena.material.get_shader_parameter(name))
		result.set_shader_parameter("ownership_origin",Vector2(arena.backdrop.ownership_origin))
		arena.showcases.terrain_materials.append(result)
		made.append(result)
	material=made[0];far_material=made[1]
	return true

const VERTEX_CODE := """
uniform sampler2D satellite : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec2 home_origin;
uniform vec2 home_span;
uniform float ring_radius;
uniform sampler2D valley_ground : filter_linear_mipmap, repeat_disable;
uniform vec2 valley_start;
uniform vec2 valley_size;
uniform sampler2D ownership : filter_nearest, repeat_disable;
uniform vec2 ownership_origin;
uniform vec3 rock_tint=vec3(1.0);
uniform float rock_beds=0.0;
varying float slope;
varying vec3 ring_up;
void vertex(){
 p=VERTEX;
 vec3 at=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz+ring_origin_offset;
 float angle=atan(at.x,ring_radius-at.y);
 UV=vec2(angle*ring_radius,at.z)-valley_start;
 terrain_height=ring_radius-length(at.xy-vec2(0.0,ring_radius));
 ring_up=vec3(-sin(angle),cos(angle),0.0);
 float up=clamp(dot(normalize((MODEL_MATRIX*vec4(NORMAL,0.0)).xyz),ring_up),.05,1.0);
 slope=sqrt(1.0-up*up)/up;
}
vec2 mirrored(vec2 local){vec2 t=local/9600.0;return 1.0-abs(1.0-2.0*fract(t));}
"""
const FRAGMENT_CODE := """void fragment(){
 vec3 shape_normal=normalize(NORMAL);
 // Texel centres lie on grid points.
 vec2 grid=(UV/valley_size*(vec2(textureSize(valley_ground,0))-1.0)+.5)/vec2(textureSize(valley_ground,0));
 vec4 shape=texture(valley_ground,grid);
 // -1 on gully floors, +1 on the spurs between them.
 float spur=shape.a*2.0-1.0;
 float steep=slope;
#ifdef FAR_VIEW
 // Loaded tiles own their ground. Overlap a little so no gap can open, but only
 // against ground that is not loaded: these large triangles bridge gullies and
 // would look like solid ground above the real one.
 vec2 tile=(UV+valley_start)/200.0;
 vec2 nearest=sign(fract(tile)-.5)*step(vec2(.44),abs(fract(tile)-.5));
 vec2 owner=(floor(tile)-ownership_origin+.5)/512.0;
 if(texture(ownership,owner).r>.5&&texture(ownership,owner+vec2(nearest.x,0.0)/512.0).r>.5&&texture(ownership,owner+vec2(0.0,nearest.y)/512.0).r>.5&&texture(ownership,owner+nearest/512.0).r>.5){discard;}
 vec2 tilt=shape.rg*2.0-1.0;
 float up=sqrt(max(1.0-dot(tilt,tilt),.0025));
 steep=length(tilt)/up;
 vec3 along=vec3(ring_up.y,-ring_up.x,0.0);
 shape_normal=normalize((VIEW_MATRIX*vec4(along*tilt.x+ring_up*up+vec3(0.0,0.0,tilt.y),0.0)).xyz);
#endif
 // Level ledges run across stepped walls at even heights. Judged alone each is
 // meadow, which striped the walls green. Judge them by the wall they are on,
 // and let grass hold in scattered patches instead.
 float wall=steep;
 if(rock_beds>0.0){
  vec2 lean=textureLod(valley_ground,grid,4.5).rg*2.0-1.0;
  float broad=length(lean)/sqrt(max(1.0-dot(lean,lean),.0025));
  vec3 hold=texture(ground_breakup,vec2(UV.x*.8-UV.y*.6,UV.x*.6+UV.y*.8)/890.0).rgb;
  wall=max(steep,broad*rock_beds*mix(1.25,.45,smoothstep(.46,.7,hold.g*.55+hold.b*.45)));
 }
 vec4 ground=vec4(.5,smoothstep(.5,1.1,wall+spur*.28),0.0,.5);
"""
## Snow lies on the gentler high ground, dirt on the track, and the outer
## border fades into the home satellite picture.
const BLEND_CODE := """
 // Gullies darken and spurs lighten more on some faces than on others.
 soil*=1.0+spur*mix(.16,.42*mix(.45,1.15,smoothstep(.36,.64,patches.g)),rock_weight);
 float dirt=smoothstep(.52,.78,shape.b+(clumps.r-.5)*.25);
 soil=mix(soil,vec3(.20,.17,.125)*mix(.8,1.2,clumps.b)*mix(1.0,blade_contrast,fine*.35),dirt*.8);
 float snow=smoothstep(snow_start,snow_full,terrain_height+(clumps.g-.5)*220.0)*(1.0-smoothstep(.75,1.25,steep+(patches.g-.5)*.4));
 vec2 rim=min(UV,valley_size-UV);
 float to_home=1.0-smoothstep(150.0,900.0,min(rim.x,rim.y));
 vec2 place=UV+valley_start;
 ALBEDO=mix(mix(soil,vec3(.74,.78,.82),snow),texture(satellite,home_origin+vec2(place.x,-place.y)/home_span).rgb,to_home);
"""

func far_point(x: int, z: int) -> Vector3:
	return Ring.Frame.position(terrain.area.position.x+x*Terrain.STEP,terrain.stored(x,z)-FAR_SINK,terrain.area.position.y+z*Terrain.STEP)

func make_far_view() -> void:
	far_views=add_far_view(FAR_CELLS,FAR_BLOCK,0.0,FAR_VIEW)
	# The same blocks, so each one swaps for its coarser self in place.
	horizon_views=add_far_view(HORIZON_CELLS,FAR_BLOCK*FAR_CELLS/HORIZON_CELLS,FAR_VIEW,HORIZON)

func add_far_view(cells: int, block: int, from: float, to: float) -> Array[MeshInstance3D]:
	var made: Array[MeshInstance3D]=[]
	var nx: int=(terrain.columns-1)/cells;var nz: int=(terrain.rows-1)/cells
	for bz in range(0,nz,block):
		for bx in range(0,nx,block):
			var w := mini(block,nx-bx);var d := mini(block,nz-bz)
			var origin: Vector3=far_point((bx+w/2)*cells,(bz+d/2)*cells).round()
			var vertices := PackedVector3Array();var normals := PackedVector3Array();var indices := PackedInt32Array()
			for z in d+1:
				for x in w+1:
					var at := far_point((bx+x)*cells,(bz+z)*cells)
					vertices.append(at-origin);normals.append(Ring.Frame.up(terrain.area.position.x+(bx+x)*cells*Terrain.STEP))
			for z in d:
				for x in w:
					var a := z*(w+1)+x;var b := a+w+1
					indices.append_array([a,a+1,b,a+1,b+1,b])
			var arrays := [];arrays.resize(Mesh.ARRAY_MAX)
			arrays[Mesh.ARRAY_VERTEX]=vertices;arrays[Mesh.ARRAY_NORMAL]=normals;arrays[Mesh.ARRAY_INDEX]=indices
			var mesh := ArrayMesh.new();mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
			var view := MeshInstance3D.new();view.name="ValleyFarView";view.mesh=mesh;view.material_override=far_material
			view.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			view.visibility_range_begin=from;view.visibility_range_end=to
			view.set_meta("floating_origin_root",true)
			arena.add_child(view);view.position=origin-Ring.offset();made.append(view)
	return made

## Lets the landing tool click the mountains before their tiles have loaded.
func make_pickers() -> Array:
	var made := []
	for view in far_views:
		var body := StaticBody3D.new();body.collision_layer=128;body.collision_mask=0
		var shape := CollisionShape3D.new();var faces := ConcavePolygonShape3D.new()
		faces.backface_collision=true;faces.set_faces(view.mesh.get_faces())
		shape.shape=faces;body.add_child(shape);view.add_child(body);made.append(body)
	return made

func above_track(index: int, side: float, height: float) -> Vector3:
	var p: Vector2=terrain.track[index]
	p.x+=side
	return Vector3(p.x,terrain.surface_height(p)+height,p.y)

func add_viewpoints() -> void:
	var tour: Node=arena.cloud_review.viewpoints
	for item in viewpoints():
		tour.entries.append({"name":item[0],"kind":"place","eye":item[1],"target":item[2]})
		tour.picker.add_item(item[0])
	var button := Button.new();button.name=button_name;button.text=button_text
	button.tooltip_text="Moves the original Warthog to the start of the valley track."
	button.pressed.connect(drive)
	tour.picker.get_parent().add_child(button)

## Name, eye and target of each, as arc, height and lateral.
func viewpoints() -> Array:
	var last: int=terrain.track.size()-1
	return [["Wilderness / Tatra valley, mouth",above_track(50,0.0,45.0),above_track(130,0.0,60.0)],
		["Wilderness / Tatra valley, middle",above_track(int(last*.55),0.0,45.0),above_track(int(last*.8),0.0,60.0)]]

## Track position the drive starts from, and its heading.
func start_pose() -> Array:
	var p: Vector2=terrain.track[40];var way: Vector2=terrain.track[44]-p
	return [p,atan2(way.x,way.y)]

func drive() -> void:
	var tour: Node=arena.cloud_review.viewpoints
	if tour.active: tour.finish()
	if arena.editor.opened: arena.editor.toggle()
	var pose := start_pose()
	var kit: Node=arena.vehicle_kit
	arena.on_foot.deactivate();kit.select_vehicle(kit.original_car)
	var car: RigidBody3D=kit.car
	kit.relocating=true;car.set_stream_ready(false)
	await get_tree().physics_frame
	# The car hangs frozen above the track until its ground has streamed in.
	var point := Ring.point(pose[0].x,terrain.surface_height(pose[0])+0.8,pose[0].y)
	car.global_transform=Transform3D(Ring.tangent_basis(point,pose[1]),point)
	car.linear_velocity=Vector3.ZERO;car.angular_velocity=Vector3.ZERO
	car.stream_velocity=Vector3.ZERO;car.stream_angular=Vector3.ZERO
	for corner in car.corners: corner.omega=0.0
	arena.camera.global_position=point+Ring.up_at(point)*4.0
	car.reset_physics_interpolation();kit.relocating=false
	kit.driving=true;kit.driver_look=Vector2.ZERO
	arena.cloud_review.dialog.hide();Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
