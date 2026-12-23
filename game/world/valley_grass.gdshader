shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled;
// Solid blades: no transparency, and lit from above like the ground below.
uniform float wind_strength=0.0;
uniform float wind_gust=0.0;
uniform float reach=70.0;
varying vec3 tint;
varying vec3 ground_up;
void vertex(){
 vec3 root=(MODEL_MATRIX*vec4(0.0,0.0,0.0,1.0)).xyz;
 float gap=distance(root,CAMERA_POSITION_WORLD);
 float tip=UV.y;
 float phase=INSTANCE_CUSTOM.y*6.283;
 float sway=sin(TIME*1.3+phase)*.05+sin(TIME*2.9+phase*2.3+UV.x*3.0)*.025;
 VERTEX.xz+=vec2(sway,sway*.6)*tip*tip*clamp(wind_strength*(1.0+wind_gust),0.0,2.0);
 VERTEX.y*=1.0-smoothstep(reach*.65,reach,gap);
 vec3 dry=mix(vec3(.40,.31,.13),vec3(.25,.28,.10),INSTANCE_CUSTOM.x);
 tint=mix(dry*.5,dry*mix(.85,1.35,UV.x),tip);
 ground_up=normalize((MODELVIEW_MATRIX*vec4(0.0,1.0,0.0,0.0)).xyz);
}
void fragment(){
 ALBEDO=tint;ROUGHNESS=1.0;
 NORMAL=ground_up;
}
