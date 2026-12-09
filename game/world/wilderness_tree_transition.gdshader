shader_type spatial;
render_mode cull_disabled;
#include "res://world/showcase_tree_bend.gdshaderinc"
#include "res://world/wilderness_tree_lod.gdshaderinc"
uniform bool wind_enabled=false;
uniform bool foliage=true;
uniform sampler2D tex:source_color,filter_linear_mipmap_anisotropic,repeat_disable;
uniform float cut=.5;
uniform vec3 tint:source_color=vec3(1.0);
uniform float wrap=.55;
uniform float sun_gain=.85;
uniform sampler2D bark_tex:source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform bool bark_has_texture=false;
uniform vec4 bark_colour:source_color=vec4(1.0);
uniform vec3 bark_uv_scale=vec3(1.0);
uniform vec3 bark_uv_offset=vec3(0.0);
void vertex(){
 lod_tree_root=MODEL_MATRIX[3].xyz;lod_tree_height=length(MODEL_MATRIX[1].xyz);lod_custom_fade=INSTANCE_CUSTOM.a;
 if(wind_enabled){bend_tree(VERTEX,NORMAL,MODEL_MATRIX,TIME,INSTANCE_CUSTOM.x,distance(MODEL_MATRIX[3].xyz,CAMERA_POSITION_WORLD));}
}
void fragment(){
 tree_lod_fragment(FRAGCOORD.xy,CAMERA_POSITION_WORLD);
 if(foliage){
  vec4 colour=texture(tex,UV);if(colour.a<cut){discard;}
  ALBEDO=colour.rgb*tint;if(!FRONT_FACING){NORMAL=-NORMAL;}
 }else{
  ALBEDO=bark_colour.rgb;
  if(bark_has_texture){ALBEDO*=texture(bark_tex,UV*bark_uv_scale.xy+bark_uv_offset.xy).rgb;}
 }
 ROUGHNESS=1.0;SPECULAR=0.0;
}
void light(){
 float ndl=dot(normalize(NORMAL),normalize(LIGHT));
 float canopy=clamp(ndl*(1.0-wrap)+wrap,0.0,1.0)*sun_gain;
 DIFFUSE_LIGHT+=LIGHT_COLOR*ATTENUATION*(foliage?ALBEDO*canopy:vec3(max(ndl,0.0)/3.14159265359));
}
