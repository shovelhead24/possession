shader_type spatial;
render_mode cull_disabled,skip_vertex_transform;
#include "res://world/showcase_tree_bend.gdshaderinc"
#include "res://world/wilderness_tree_lod.gdshaderinc"
uniform sampler2D albedo_atlas:source_color,filter_linear_mipmap,repeat_disable;
uniform sampler2D normal_atlas:filter_linear_mipmap,repeat_disable;
uniform vec3 frame_center=vec3(0.0,.5,0.0);
uniform float frame_size=1.0;
uniform bool wind_enabled=false;
uniform float tile_size=128.0;
uniform float max_mip_level=5.0;
uniform vec4 view_bounds[24];
uniform float foliage_wrap=.55;
uniform float foliage_sun_gain=.85;
uniform float cut=.45;
varying vec2 atlas_tile;
varying vec3 normal_axis_x;
varying vec3 normal_axis_y;
varying vec3 normal_axis_z;
varying float foliage_type;
varying float impostor_hidden;
void vertex(){
 lod_tree_root=MODEL_MATRIX[3].xyz;lod_tree_height=length(MODEL_MATRIX[1].xyz);lod_custom_fade=INSTANCE_CUSTOM.a;
 vec3 root=MODEL_MATRIX[3].xyz;
 vec3 ax=MODEL_MATRIX[0].xyz;vec3 ay=MODEL_MATRIX[1].xyz;vec3 az=MODEL_MATRIX[2].xyz;
 impostor_hidden=min(dot(ax,ax),min(dot(ay,ay),dot(az,az)))<1e-10?1.0:0.0;
 if(impostor_hidden>.5){
  atlas_tile=vec2(0.0);normal_axis_x=vec3(1.0,0.0,0.0);normal_axis_y=vec3(0.0,1.0,0.0);normal_axis_z=vec3(0.0,0.0,1.0);
  VERTEX=(VIEW_MATRIX*vec4(root,1.0)).xyz;
 }else{
 vec3 center=(MODEL_MATRIX*vec4(frame_center,1.0)).xyz;
 vec3 camera_delta=CAMERA_POSITION_WORLD-center;
 vec3 local_delta=vec3(dot(camera_delta,ax)/max(dot(ax,ax),1e-8),dot(camera_delta,ay)/max(dot(ay,ay),1e-8),dot(camera_delta,az)/max(dot(az,az),1e-8));
 vec3 local_camera=length(local_delta)>.0001?normalize(local_delta):vec3(0.0,0.0,1.0);
 float angle=atan(local_camera.x,local_camera.z);
 float column=mod(floor(angle*8.0/6.28318530718+.5)+8.0,8.0);
 float elevation=degrees(asin(clamp(local_camera.y,-1.0,1.0)));
 float row=elevation<17.5?0.0:(elevation<52.5?1.0:2.0);
 atlas_tile=vec2(column,row);
 float bake_az=column*6.28318530718/8.0;
 float bake_el=radians(row*35.0);
 vec3 bake_right=vec3(cos(bake_az),0.0,-sin(bake_az));
 vec3 bake_up=vec3(-sin(bake_az)*sin(bake_el),cos(bake_el),-cos(bake_az)*sin(bake_el));
 vec3 view_dir=length(camera_delta)>.0001?normalize(camera_delta):normalize(az);
 vec3 tree_up=normalize(ay);
 vec3 right=cross(tree_up,view_dir);
 right=length(right)>.001?normalize(right):normalize(ax);
 vec3 up=normalize(cross(view_dir,right));
 float width_scale=length(mat3(MODEL_MATRIX)*bake_right);
 float height_scale=length(mat3(MODEL_MATRIX)*bake_up);
 vec2 baked_root=vec2(dot(-frame_center,bake_right),dot(-frame_center,bake_up));
 // The selected tile's projected root is exactly on the authored instance root,
 // including angles between elevation rows and arbitrary ring/yaw orientation.
 vec3 plane_center=root-right*baked_root.x*width_scale-up*baked_root.y*height_scale;
 vec4 crop=view_bounds[int(column+row*8.0)];
 UV=mix(crop.xy,crop.zw,UV);
 vec2 offset=vec2(UV.x-.5,.5-UV.y)*frame_size;
 vec3 world=plane_center+right*offset.x*width_scale+up*offset.y*height_scale;
 if(wind_enabled && wind_strength>0.0){
  float far_fade=1.0-smoothstep(650.0,1600.0,distance(root,CAMERA_POSITION_WORLD));
  vec3 bend=wind_displacement(MODEL_MATRIX,TIME,1.0,.10,0.0,INSTANCE_CUSTOM.x)*tree_bend_gain*far_fade;
  bend.y=0.0;
  // A shear about the baked root keeps that point fixed on a single quad.
  float h=(offset.y-baked_root.y)/max(.25,cos(bake_el));
  world+=mat3(MODEL_MATRIX)*bend*h;
 }
 VERTEX=(VIEW_MATRIX*vec4(world,1.0)).xyz;
 normal_axis_x=(VIEW_MATRIX*vec4(ax/max(dot(ax,ax),1e-8),0.0)).xyz;
 normal_axis_y=(VIEW_MATRIX*vec4(ay/max(dot(ay,ay),1e-8),0.0)).xyz;
 normal_axis_z=(VIEW_MATRIX*vec4(az/max(dot(az,az),1e-8),0.0)).xyz;
 }
}
void fragment(){
 if(impostor_hidden>.5){discard;}
 tree_lod_fragment(FRAGCOORD.xy,CAMERA_POSITION_WORLD);
 vec2 pixels=vec2(textureSize(albedo_atlas,0));
 vec2 raw_uv=(atlas_tile+UV)/vec2(8.0,3.0);
 float footprint=max(length(dFdx(raw_uv)*pixels),length(dFdy(raw_uv)*pixels));
 float level=clamp(log2(max(1.0,footprint)),0.0,max_mip_level);
 float inset=.5*exp2(level);
 vec2 tile_uv=clamp(UV*tile_size,vec2(inset),vec2(tile_size-inset));
 vec2 atlas_uv=(atlas_tile*tile_size+tile_uv)/pixels;
 vec4 albedo=textureLod(albedo_atlas,atlas_uv,level);
 if(albedo.a<cut){discard;}
 vec4 data=textureLod(normal_atlas,atlas_uv,level);
 vec3 object_normal=normalize(data.rgb*2.0-1.0);
 NORMAL=normalize(normal_axis_x*object_normal.x+normal_axis_y*object_normal.y+normal_axis_z*object_normal.z);
 foliage_type=step(.5,data.a);
 ALBEDO=albedo.rgb;ROUGHNESS=1.0;SPECULAR=0.0;
}
void light(){
 float ndl=dot(normalize(NORMAL),normalize(LIGHT));
 float canopy=clamp(ndl*(1.0-foliage_wrap)+foliage_wrap,0.0,1.0)*foliage_sun_gain;
 DIFFUSE_LIGHT+=LIGHT_COLOR*ATTENUATION*mix(vec3(max(ndl,0.0)/3.14159265359),ALBEDO*canopy,foliage_type);
}
