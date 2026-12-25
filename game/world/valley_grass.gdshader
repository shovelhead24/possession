shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled;
// Solid blades: no transparency, and lit from above like the ground below.
uniform float wind_strength=0.0;
uniform float wind_gust=0.0;
uniform float reach=70.0;
uniform float full=16.0;
uniform float fewest=.25;
uniform float farthest=.1;
// 0 as a patch arrives, 1 soon after.
uniform float born=1.0;
#include "res://world/grass_ahead.gdshaderinc"
varying vec3 tint;
varying vec3 ground_up;
void vertex(){
 vec3 root=(MODEL_MATRIX*vec4(0.0,0.0,0.0,1.0)).xyz;
 float gap=distance(root,CAMERA_POSITION_WORLD);
 float tip=UV.y;
 float phase=INSTANCE_CUSTOM.y*6.283;
 float sway=sin(TIME*1.3+phase)*.05+sin(TIME*2.9+phase*2.3+UV.x*3.0)*.025;
 VERTEX.xz+=vec2(sway,sway*.6)*tip*tip*clamp(wind_strength*(1.0+wind_gust),0.0,2.0);
 // Fewer clumps further off, each shrinking away in its turn.
 float share=mix(mix(1.0,fewest,smoothstep(full,reach,gap)),farthest,clamp(gap/reach-1.0,0.0,1.0));
 float kept=clamp((share*1.1-INSTANCE_CUSTOM.z)/.1,0.0,1.0);
 // A new patch dissolves in blade by blade. Dithering pixels would slow every blade.
 float turn=fract(UV.x*7.0+INSTANCE_CUSTOM.y*5.0);
 kept*=clamp((born*1.25-turn)/.25,0.0,1.0);
 float limit=reach*grass_stretch(root-CAMERA_POSITION_WORLD);
 kept*=1.0-smoothstep(limit*.65,limit,gap);
 VERTEX.y*=kept;
 VERTEX*=step(.001,kept);
 vec3 dry=mix(vec3(.40,.31,.13),vec3(.25,.28,.10),INSTANCE_CUSTOM.x);
 tint=mix(dry*.5,dry*mix(.85,1.35,UV.x),tip);
 ground_up=normalize((MODELVIEW_MATRIX*vec4(0.0,1.0,0.0,0.0)).xyz);
}
void fragment(){
 ALBEDO=tint;ROUGHNESS=1.0;
 NORMAL=ground_up;
}
