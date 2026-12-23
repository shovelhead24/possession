shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, diffuse_lambert, specular_schlick_ggx;
// River and lakes of the Tatra valley. Two texture reads instead of the
// landscape lake's layered noise, so it stays cheap when it fills the view.
// COLOR: r depth / 4 m, g flow speed / 4 m/s, b rapids, a fade at river ends.
// UV: metres along and across the river, or metres on the ring for a lake.
uniform sampler2D ripples : filter_linear_mipmap, repeat_enable;
uniform vec3 light_tint=vec3(1.0);
uniform vec3 sun_color=vec3(1.0);
uniform vec3 sun_direction=vec3(0.3,0.9,0.2);
uniform vec3 shallow : source_color=vec3(.20,.31,.29);
uniform vec3 deep : source_color=vec3(.035,.12,.15);
varying vec3 sun_view;
varying vec3 ahead_view;
varying vec3 sky_view;
void vertex(){
 sun_view=(VIEW_MATRIX*vec4(sun_direction,0.0)).xyz;
 sky_view=(MODELVIEW_MATRIX*vec4(NORMAL,0.0)).xyz;
 ahead_view=(VIEW_MATRIX*vec4(1.0,0.0,0.0,0.0)).xyz;
}
void fragment(){
 float speed=COLOR.g*4.0;
 // Two layers that fade into each other, so the pattern flows without sliding away.
 float clock=TIME*.25;
 float a=fract(clock);float b=fract(clock+.5);
 float mixing=abs(a-.5)*2.0;
 vec2 at=UV*vec2(.035,.075);
 vec2 drift=vec2(speed*.14+.02,.012);
 vec3 one=texture(ripples,at-drift*(a-.5)).rgb;
 vec3 two=texture(ripples,at+vec2(.37,.61)-drift*(b-.5)).rgb;
 vec3 wave=mix(one,two,mixing);
 float depth=COLOR.r*4.0;
 vec3 view=normalize(VIEW);
 // Always the upper side, whichever way a piece is wound.
 vec3 up=normalize(FRONT_FACING?NORMAL:-NORMAL);
 if(dot(up,sky_view)<0.0){up=-up;}
 float near=1.0-smoothstep(40.0,260.0,length(VERTEX));
 vec3 side=normalize(cross(up,ahead_view));
 vec3 n=normalize(up+(cross(side,up)*(wave.g-.5)+side*(wave.r-.5))*(.25+COLOR.b*.6)*mix(.25,1.0,near));
 float fresnel=pow(1.0-clamp(dot(n,view),0.0,1.0),4.0);
 vec3 water=mix(shallow,deep,smoothstep(.2,2.4,depth));
 water=mix(water,vec3(.37,.47,.55),clamp(fresnel*.85+.06,0.0,.8));
 float edge=1.0-smoothstep(.05,.45,depth);
 float foam=smoothstep(.50,.72,wave.g+COLOR.b*.34+edge*.10)*clamp(COLOR.b*1.5+edge*.25*min(speed,1.0),0.0,1.0);
 ALBEDO=mix(water,vec3(.82,.87,.88),foam)*light_tint;
 float glint=pow(max(dot(n,normalize(normalize(sun_view)+view)),0.0),160.0);
 EMISSION=sun_color*glint*.5*light_tint;
 NORMAL=n;ROUGHNESS=.25;SPECULAR=.35;
 ALPHA=clamp(smoothstep(.0,.35,depth)*mix(.72,.94,smoothstep(.3,2.0,depth))+foam*.3+fresnel*.2,0.0,1.0)*COLOR.a*smoothstep(-.02,.08,depth);
}
