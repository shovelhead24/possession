extends Node
## Attaches the corridor to the running Wilderness: height source, ground
## material and a far view for the time before detailed tiles stream in.
const Ring = preload("res://world/terrain_drive_ring.gd")
const Terrain = preload("res://world/corridor_terrain.gd")
const FAR_STEP := 40.0
## The far view stays below the detailed ground it stands in for.
const FAR_SINK := 2.0
var terrain: RefCounted
var material: Material
var far_view: MeshInstance3D
var scenery: Node

func setup(arena: Node3D) -> bool:
	var found := {}
	for site in arena.showcase_edits.sites: found[site.info.id]=site.source
	if not found.has("autumn") or not found.has("alpine"): return false
	var next := Terrain.new()
	if not next.configure(arena.source,found.autumn,found.alpine):
		push_error("Corridor disabled: the landscapes do not line up with the tile grid");return false
	terrain=next
	material=ground_material(arena)
	arena.source.attach(terrain)
	if arena.streamer.cold_source: arena.streamer.cold_source.attach(terrain)
	far_view=MeshInstance3D.new();far_view.name="CorridorFarView"
	far_view.mesh=far_mesh();far_view.material_override=material
	far_view.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	arena.add_child(far_view)
	# Vertices are relative to the gap centre so distant origins keep precision.
	far_view.position=far_origin()-Ring.offset()
	scenery=preload("res://world/corridor_scenery.gd").new();add_child(scenery);scenery.setup(arena,terrain)
	return true

func far_origin() -> Vector3:
	var c := terrain.gap.get_center() as Vector2
	return Ring.Frame.position(c.x,0,c.y).round()

## The landscapes' own ground, so colour carries across both borders. Tiles have
## no landscape attributes: derive them from ring position and surface slope.
func ground_material(arena: Node3D) -> Material:
	var landscape: ShaderMaterial=arena.showcase_edits.sites[0].chunks[0].material
	var home: ShaderMaterial=arena.material
	var result := landscape.duplicate() as ShaderMaterial
	var shader := Shader.new()
	var code: String=landscape.shader.code
	var changes := [
		["void vertex(){p=VERTEX;terrain_height=UV2.x;}",VERTEX_CODE],
		["texture(landscape_variation,UV/4800.0+vec2(.5)).rgb","both_sites(landscape_variation,UV).rgb"],
		["texture(landscape_character,UV/4800.0+vec2(.5))","ground_character(UV)"],
		["ALBEDO=mix(soil,vec3(.78,.82,.84),snow);",BLEND_CODE],
	]
	for change in changes:
		if code.count(change[0])!=1:
			push_error("Corridor ground no longer matches the landscape shader: "+change[0]);return home
		code=code.replace(change[0],change[1])
	shader.code=code;result.shader=shader
	var west: Dictionary=terrain.sites[0].site;var east: Dictionary=terrain.sites[1].site
	result.set_shader_parameter("site_centre",Vector2(west.arc,west.lateral))
	result.set_shader_parameter("site_base",float(west.base))
	result.set_shader_parameter("site_spacing",float(east.arc)-float(west.arc))
	result.set_shader_parameter("apron",Terrain.APRON)
	result.set_shader_parameter("regional_phase",Vector2(.13,.27)) # as autumn
	for name in ["satellite","home_origin","home_span","ring_radius"]: result.set_shader_parameter(name,home.get_shader_parameter(name))
	# Shares the live ground texture controls in the landscape review panel.
	arena.showcases.terrain_materials.append(result)
	return result

const VERTEX_CODE := """
global uniform vec3 ring_origin_offset;
uniform sampler2D satellite : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec2 home_origin;
uniform vec2 home_span;
uniform float ring_radius;
uniform vec2 site_centre;
uniform float site_base;
uniform float site_spacing;
uniform float apron;
void vertex(){
 p=VERTEX;
 vec3 at=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz+ring_origin_offset;
 float angle=atan(at.x,ring_radius-at.y);
 UV=vec2(angle*ring_radius,at.z)-site_centre;
 terrain_height=ring_radius-length(at.xy-vec2(0.0,ring_radius))-site_base;
 float up=clamp(dot(normalize((MODEL_MATRIX*vec4(NORMAL,0.0)).xyz),vec3(-sin(angle),cos(angle),0.0)),.05,1.0);
 // The landscapes store rock from slope, no snow this low, neutral variation.
 COLOR=vec4(.5,smoothstep(.45,1.15,sqrt(1.0-up*up)/up),0.0,.5);
}
vec2 mirrored(vec2 local){vec2 t=local/9600.0+vec2(.25);return 1.0-abs(1.0-2.0*fract(t));}
vec4 both_sites(sampler2D field,vec2 local){
 float east=smoothstep(2400.0,site_spacing-2400.0,local.x);
 return mix(texture(field,mirrored(local)),texture(field,mirrored(local-vec2(site_spacing,0.0))),east);
}
vec4 ground_character(vec2 local){
 // The mirrored mask soon reaches the mountains. Away from a border only the
 // actual slope decides where rock shows.
 float away=min(length(max(abs(local)-2400.0,0.0)),length(max(abs(local-vec2(site_spacing,0.0))-2400.0,0.0)));
 vec4 result=both_sites(landscape_character,local);
 result.b*=1.0-smoothstep(20.0,260.0,away);
 return result;
}
"""
const BLEND_CODE := """
 vec2 outside=max(max(vec2(-2400.0)-UV,UV-vec2(site_spacing+2400.0,2400.0)),vec2(0.0));
 float to_home=smoothstep(apron*.5,apron*.95,length(outside));
 vec2 ground=UV+site_centre;
 ALBEDO=mix(mix(soil,vec3(.78,.82,.84),snow),texture(satellite,home_origin+vec2(ground.x,-ground.y)/home_span).rgb,to_home);
"""

func far_mesh() -> ArrayMesh:
	var gap: Rect2=terrain.gap
	var half := FAR_STEP*.5
	var fine_x := roundi(gap.size.x/half)+1;var fine_z := roundi(gap.size.y/half)+1
	var heights := PackedFloat32Array();heights.resize(fine_x*fine_z)
	for z in fine_z:
		for x in fine_x: heights[z*fine_x+x]=terrain.surface_height(gap.position+Vector2(x,z)*half)
	var nx := (fine_x-1)/2;var nz := (fine_z-1)/2
	var tool := SurfaceTool.new();tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var origin := far_origin()
	for z in nz+1:
		for x in nx+1:
			var low := INF
			for dz in [-1,0,1]:
				for dx in [-1,0,1]:
					low=minf(low,heights[clampi(z*2+dz,0,fine_z-1)*fine_x+clampi(x*2+dx,0,fine_x-1)])
			tool.add_vertex(Ring.Frame.position(gap.position.x+x*FAR_STEP,low-FAR_SINK,gap.position.y+z*FAR_STEP)-origin)
	for z in nz:
		for x in nx:
			var a := z*(nx+1)+x;var b := a+nx+1
			for i in [a,a+1,b,a+1,b+1,b]: tool.add_index(i)
	tool.generate_normals()
	return tool.commit()
