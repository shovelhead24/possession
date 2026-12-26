shader_type spatial;
render_mode diffuse_burley, specular_disabled;
// Real ground for flying over, drawn from one page of flyover_ground.gd.
#define HOLES 8
uniform sampler2D photo : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D tilts : filter_linear_mipmap, repeat_disable;
uniform sampler2D ownership : filter_nearest, repeat_disable;
uniform vec2 ownership_origin;
uniform sampler2D grass : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D breakup : filter_linear_mipmap, repeat_enable;
uniform vec2 page_start;
uniform float page_size=12500.0;
uniform float home_end;
// Mountain regions and landscapes draw their own ground: start and end of each.
uniform vec4 holes[HOLES];
uniform int hole_count=0;
uniform float last_arc;
varying vec3 up_view;
varying vec3 world_point;
varying float home_side;
void vertex(){
 vec3 at=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
 float away=distance(at,CAMERA_POSITION_WORLD);
 // Take the next coarser shape before it replaces this one: UV2 holds the
 // difference in height and the distance where that happens.
 float change=UV2.x*smoothstep(UV2.y*.72,UV2.y*.97,away);
 // Loaded driving tiles stand on top of this at home.
 home_side=home_end-(UV.x+page_start.x);
 change-=3.0*smoothstep(100.0,700.0,home_side)*(1.0-smoothstep(2500.0,4000.0,away));
 VERTEX+=NORMAL*change;
 world_point=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
 up_view=(VIEW_MATRIX*vec4(NORMAL,0.0)).xyz;
}
void fragment(){
 // Taken before anything is discarded, after which they cannot be trusted.
 vec2 dx=dFdx(UV);vec2 dy=dFdy(UV);
 vec2 place=UV+page_start;
 // The old distant ground lies in the same place here and shows through more and more.
 if(fract(52.9829189*fract(dot(FRAGCOORD.xy,vec2(.06711056,.00583715))))<(place.x-last_arc+560.0)/520.0){discard;}
 for(int i=0;i<HOLES;i++){
  if(i>=hole_count){break;}
  if(all(greaterThan(place,holes[i].xy))&&all(lessThan(place,holes[i].zw))){discard;}
 }
 vec2 tile=place/200.0-ownership_origin;
 if(home_side>0.0&&all(greaterThanEqual(tile,vec2(0.0)))&&all(lessThan(tile,vec2(512.0)))&&texture(ownership,tile/512.0).r>.5){discard;}
 float size=float(textureSize(tilts,0).x);
 vec2 tilt=texture(tilts,(UV/page_size*(size-1.0)+.5)/size).rg;
 float up=sqrt(max(1.0-dot(tilt,tilt),.0025));
 vec3 ring_up=normalize(up_view);
 vec3 side=(VIEW_MATRIX*vec4(0.0,0.0,1.0,0.0)).xyz;
 vec3 along=cross(ring_up,side);
 vec3 shape=normalize(along*tilt.x+ring_up*up+side*tilt.y);
 float away=distance(world_point,CAMERA_POSITION_WORLD);
 float photo_size=float(textureSize(photo,0).x);
 vec3 soil=texture(photo,(UV/page_size*(photo_size-1.0)+.5)/photo_size).rgb;
 // The photograph has a texel every 16 m. Close up, blades and stone carry on from there.
 float near=1.0-smoothstep(250.0,1400.0,away);
 if(near>0.0){
  // Satellite fields are far brighter and greener than grass is underfoot.
  float light=dot(soil,vec3(.299,.587,.114));
  soil=mix(soil,vec3(1.02,1.08,.62)*light*1.4,(1.0-smoothstep(150.0,700.0,away))*.6);
  // The mask has no matching edges, so each repeat is a reflection.
  vec2 spread=vec2(UV.x*.8-UV.y*.6,UV.x*.6+UV.y*.8)/820.0;
  vec3 patches=texture(breakup,1.0-abs(1.0-2.0*fract(spread))).rgb;
  // Each picture is judged against its own average, its smallest mip.
  float usual=max(dot(textureLod(grass,vec2(.5),11.0).rgb,vec3(.299,.587,.114)),.02);
  float value=dot(textureGrad(grass,vec2(UV.x*.96+UV.y*.28,UV.y*.96-UV.x*.28)/31.0,dx/31.0,dy/31.0).rgb,vec3(.299,.587,.114))/usual;
  float blades=1.0-smoothstep(18.0,120.0,away);
  soil*=mix(1.0,mix(clamp(value,.5,1.7),1.0,blades)*mix(.78,1.22,patches.g),near*.8);
  if(blades>0.0){soil*=mix(1.0,clamp(dot(textureGrad(grass,UV/4.0,dx/4.0,dy/4.0).rgb,vec3(.299,.587,.114))/usual,.35,2.0),blades);}
 }
 float stone=smoothstep(.62,1.15,length(tilt)/up);
 if(stone>0.0){
  vec3 crag=vec3(.235,.23,.215);
  if(near>0.0){crag*=mix(1.0,clamp(dot(textureGrad(rock,UV/23.0,dx/23.0,dy/23.0).rgb,vec3(.333))/max(dot(textureLod(rock,vec2(.5),11.0).rgb,vec3(.333)),.02),.5,1.5),near);}
  soil=mix(soil,crag,stone*.75);
 }
 // Driving tiles are lit brighter than the old distant ground. Next to them this
 // matches the tiles, and the distant ground everywhere else.
 float bright=smoothstep(-1500.0,0.0,home_side)*(1.0-smoothstep(2000.0,12000.0,away));
 soil=mix(vec3(dot(soil,vec3(.299,.587,.114))),soil,mix(.8,1.0,bright));
 ALBEDO=soil*mix(.64,1.0,bright);
 NORMAL=shape;
 ROUGHNESS=1.0;
}
