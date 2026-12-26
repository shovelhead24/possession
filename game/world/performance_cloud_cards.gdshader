shader_type spatial;
#include "res://world/performance_ring_light.gdshaderinc"
varying vec3 regional_tint;
global uniform vec3 ring_origin_offset;
render_mode unshaded,cull_disabled,shadows_disabled,blend_mix,depth_draw_never;
uniform sampler2D cloud_atlas:filter_linear_mipmap,repeat_disable;
uniform bool geometry_oriented=false;
uniform float cloud_brightness=1.0;
uniform float exclude_near=0.0;
uniform vec4 distance_fade=vec4(0);
uniform float cloud_time=0.0;
uniform bool drift_enabled=false;
uniform bool evolution_enabled=false;
uniform float card_fraction=1.0;
uniform float weather_darkness=1.0;
uniform vec3 cloud_tint=vec3(1.0);
varying vec2 evolution_offset;
varying float evolution_scale;
varying float tile_index;
varying float range_alpha;
varying vec4 card_haze;
varying float overhead;
varying float far_haze;
varying vec2 steady_uv;
varying vec2 upright_uv;
// Where the wind has carried each cloud round the mountains, and the ground it
// must rise over. Made by tools/terrain-lab/cloud_flow.py; rows follow the wind.
uniform sampler2D wind_map:filter_linear,repeat_disable;
uniform bool wind_mapped=false;
vec3 round_mountains(vec3 centre,float height){
 const float radius=477464.8293;
 vec3 place=centre+ring_origin_offset;
 vec2 inward=vec2(-place.x,radius-place.y);float altitude=radius-length(inward);inward=normalize(inward);
 float arc=atan(place.x,radius-place.y)*radius;
 vec2 wind=normalize(vec2(1.0,0.3));vec2 across=vec2(-wind.y,wind.x);
 vec2 cells=vec2(textureSize(wind_map,0));
 vec2 cell=(vec2(dot(vec2(arc,place.z),wind),dot(vec2(arc,place.z),across))-vec2(2040.0,-21560.0))/160.0;
 float row=floor(cell.y);
 float a=textureLod(wind_map,vec2(cell.x+0.5,row+0.5)/cells,0.0).r;
 float b=textureLod(wind_map,vec2(cell.x+0.5,row+1.5)/cells,0.0).r;
 // Where the wind splits, neighbours go opposite ways. A cloud between them
 // takes one way or the other, not the average, which is the mountain.
 float push=mix(a,b,clamp((cell.y-row-0.5)*(1.0+abs(b-a)/60.0)+0.5,0.0,1.0));
 float ground=textureLod(wind_map,vec2(cell.x+0.5,cell.y+push/160.0+0.5)/cells,0.0).g;
 float under=ground+height*0.35-altitude;
 float lift=0.5*(under+sqrt(under*under+22500.0));
 return centre+vec3(inward.y,-inward.x,0.0)*across.x*push+vec3(0.0,0.0,across.y*push)+vec3(inward,0.0)*lift;
}
// Clouds part round the great towers and close behind them. Each keeps to its
// own side of the wind's line through the tower, so none ever jumps across.
uniform vec4 spires[4]; // absolute position, half width at cloud height
uniform int spire_count=0;
vec3 part_round(vec3 centre,float width){
 const float radius=477464.8293;
 for(int i=0;i<spire_count;i++){
  vec3 away=centre+ring_origin_offset-spires[i].xyz;
  float span=length(away);
  if(span>9000.0){continue;}
  vec3 up=normalize(vec3(-spires[i].x,radius-spires[i].y,0.0));vec3 along=vec3(up.y,-up.x,0.0);
  vec2 wind=normalize(vec2(1.0,0.3));vec2 at=vec2(dot(away,along),away.z);
  float down=dot(at,wind);float side=dot(at,vec2(-wind.y,wind.x));
  float room=spires[i].w+width*0.45;
  float near=1.0/(1.0+down*down/(4.8*room*room));
  float pushed=sqrt(side*side+room*room*near*near*(1.0-smoothstep(5000.0,9000.0,span)))-abs(side);
  vec2 shift=vec2(-wind.y,wind.x)*pushed*(side<0.0?-1.0:1.0);
  centre+=along*shift.x+vec3(0.0,0.0,shift.y);
 }
 return centre;
}
void vertex(){
 vec3 centre=MODEL_MATRIX[3].xyz;
 float wrap_alpha=1.0;
 if(drift_enabled){
  // Each card crosses a finite wind cell. Fade out before recycling, staggered
  // by its persisted seed. No geometry regeneration or unbounded world offsets.
  float cycle=fract(cloud_time*3.0/4096.0+INSTANCE_CUSTOM.a);
  float travel=(cycle-0.5)*4096.0;
  wrap_alpha=smoothstep(0.0,0.04,cycle)*(1.0-smoothstep(0.96,1.0,cycle));
  float angle=travel/477464.8293;
  vec2 radial=centre.xy+ring_origin_offset.xy-vec2(0.0,477464.8293);
  centre.xy=vec2(cos(angle)*radial.x-sin(angle)*radial.y,sin(angle)*radial.x+cos(angle)*radial.y)+vec2(0.0,477464.8293)-ring_origin_offset.xy;
  centre.z+=travel*0.3;
 }
 if(wind_mapped){centre=round_mountains(centre,length(MODEL_MATRIX[1].xyz));}
 centre=part_round(centre,length(MODEL_MATRIX[0].xyz));
 MODELVIEW_MATRIX[3]=VIEW_MATRIX*vec4(centre,1.0);
 regional_tint=ring_cycle_enabled?ring_cloud_light(ring_sun_height(centre)):cloud_tint;
 float phase=cloud_time*0.025+INSTANCE_CUSTOM.a*6.283185;
 evolution_offset=evolution_enabled?vec2(sin(phase),cos(phase*0.7))*0.018:vec2(0.0);
 evolution_scale=evolution_enabled?1.0+sin(phase*0.83)*0.035:1.0;
 overhead=0.0;steady_uv=UV;upright_uv=UV;
 vec3 delta=CAMERA_POSITION_WORLD-centre;
 float dist=length(delta);
 card_haze=ring_fog(centre,CAMERA_POSITION_WORLD);
 // As the high deck: cloud shows through haze that hides the ground.
 far_haze=mix(1.0,0.55,smoothstep(20000.0,70000.0,dist));
 if(!geometry_oriented || drift_enabled){
  vec3 local_up=drift_enabled?normalize(vec3(-centre.x-ring_origin_offset.x,477464.8293-centre.y-ring_origin_offset.y,0.0)):normalize(MODEL_MATRIX[1].xyz);
  vec3 front=dist>0.01?delta/dist:-local_up;
  vec3 right=cross(local_up,front);
  float level=length(right);
  if(level<0.001){right=MODEL_MATRIX[0].xyz;}
  right=normalize(right-front*dot(right,front));vec3 up=normalize(cross(front,right));
  vec2 size=vec2(length(MODEL_MATRIX[0].xyz),length(MODEL_MATRIX[1].xyz));
  // "Upright" has no meaning straight overhead: cards swung round as they passed.
  // There each card keeps a direction of its own, and its upright picture fades
  // out before it can turn.
  overhead=1.0-smoothstep(0.55,0.88,level);
  if(overhead>0.0){
   vec3 across=normalize(vec3(0,0,1)-front*front.z);
   float yaw=INSTANCE_CUSTOM.a*37.7;
   vec3 own_right=across*cos(yaw)+cross(front,across)*sin(yaw);
   vec3 own_up=cross(front,own_right);
   float reach=length(size);
   vec2 at=VERTEX.xy*reach;
   steady_uv=vec2(at.x,-at.y)/size+0.5;
   vec3 offset=own_right*at.x+own_up*at.y;
   upright_uv=vec2(dot(offset,right),-dot(offset,up))/size+0.5;
   right=own_right;up=own_up;size=vec2(reach);
  }
  MODELVIEW_MATRIX[0]=VIEW_MATRIX*vec4(right*size.x,0);
  MODELVIEW_MATRIX[1]=VIEW_MATRIX*vec4(up*size.y,0);
  MODELVIEW_MATRIX[2]=VIEW_MATRIX*vec4(front,0);
 }
 tile_index=min(63.0,floor(INSTANCE_CUSTOM.a*64.0));range_alpha=wrap_alpha;
 if(fract(INSTANCE_CUSTOM.a*97.13+0.17)>=card_fraction){VERTEX=vec3(0.0);range_alpha=0.0;}
 if(distance_fade.y>distance_fade.x){range_alpha*=smoothstep(distance_fade.x,distance_fade.y,dist);}
 if(distance_fade.w>distance_fade.z){range_alpha*=1.0-smoothstep(distance_fade.z,distance_fade.w,dist);}
 if(exclude_near>0.0){range_alpha*=smoothstep(exclude_near-200.0,exclude_near+200.0,dist);}
}
vec4 cloud_picture(vec2 at,vec2 cell){
 vec2 shape_uv=clamp((at-0.5)*evolution_scale+0.5+evolution_offset,vec2(0.0),vec2(1.0));
 vec2 inside=step(vec2(0.0),at)*step(at,vec2(1.0));
 vec4 tex=textureLod(cloud_atlas,(cell+(shape_uv*255.0+0.5)/256.0)/8.0,0.0);
 return tex*inside.x*inside.y;
}
void fragment(){
 if(range_alpha<0.001){discard;}
 vec2 cell=vec2(mod(tile_index,8.0),floor(tile_index/8.0));
 vec2 shape_uv=clamp((UV-0.5)*evolution_scale+0.5+evolution_offset,vec2(0.0),vec2(1.0));
 vec2 uv=(cell+(shape_uv*255.0+0.5)/256.0)/8.0;
 vec4 tex;
 if(overhead>0.0){
  // Colour is weighted by cover, so a clear part of one picture adds no tint.
  vec4 a=cloud_picture(upright_uv,cell);vec4 b=cloud_picture(steady_uv,cell);
  float cover=mix(a.a,b.a,overhead);
  tex=vec4(mix(a.rgb*a.a,b.rgb*b.a,overhead)/max(cover,0.001),cover);
 }else{tex=texture(cloud_atlas,uv);}
 if(tex.a<0.008){discard;}
 ALBEDO=tex.rgb*vec3(0.94,0.96,1.0)*cloud_brightness*regional_tint*weather_darkness;
 ALPHA=tex.a*range_alpha;
 FOG=card_haze;
 FOG.a*=far_haze;
}
