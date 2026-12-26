shader_type spatial;
render_mode diffuse_burley;
uniform sampler2D grass : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grass_height : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D dry_straw : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D dry_tussocks : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D landscape_character : filter_linear_mipmap, repeat_disable;
uniform sampler2D landscape_variation : filter_linear_mipmap, repeat_disable;
uniform sampler2D ground_breakup : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D track_mask : filter_linear_mipmap_anisotropic, repeat_disable;
uniform bool tracks_enabled=false;
uniform float tile_metres=1.0;
// Per-site phase changes the secondary field without changing the saved masks.
uniform vec2 regional_phase=vec2(0.0);
uniform int grass_sample=0;
uniform float snow_start=900.0;
uniform float snow_full=1050.0;
// Rock turned and shifted differently from place to place, so large walls show
// no repeats. A smooth field picks a number per place, and neighbouring numbers
// cross-fade where they meet. Only the sides of the triplanar blend that show
// are read.
uniform bool scatter_rock=true;
vec3 turned_rock(vec2 at,vec2 dx,vec2 dy,float pick){
 float angle=pick*2.399;float c=cos(angle);float s=sin(angle);mat2 turn=mat2(vec2(c,s),vec2(-s,c));
 return textureGrad(rock,turn*at+fract(vec2(pick*.7549,pick*.5698)),turn*dx,turn*dy).rgb;
}
vec3 scattered_rock(vec2 at,vec2 dx,vec2 dy,float field){
 if(!scatter_rock){return textureGrad(rock,at,dx,dy).rgb;}
 float first=floor(field);float blend=field-first;
 // Only where two places meet is it read twice.
 if(blend<.27){return turned_rock(at,dx,dy,first);}
 if(blend>.73){return turned_rock(at,dx,dy,first+1.0);}
 vec3 a=turned_rock(at,dx,dy,first);vec3 b=turned_rock(at,dx,dy,first+1.0);
 // Stones win over gaps at the join, so it reads as rock rather than a fade.
 return mix(a,b,smoothstep(.38,.62,blend+.33*dot(b-a,vec3(.333))*(1.0-abs(blend*2.0-1.0)/.46)));
}
global uniform vec3 ring_origin_offset;
// The rock picture's own bumps: red and green are the measured slope, blue the
// roughness. Returns the slope along the picture's axes, turned as the colour is.
uniform sampler2D rock_bump : filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool rock_bumps=false;
vec3 turned_bump(vec2 at,vec2 dx,vec2 dy,float pick){
 float angle=pick*2.399;float c=cos(angle);float s=sin(angle);mat2 turn=mat2(vec2(c,s),vec2(-s,c));
 vec3 read=textureGrad(rock_bump,turn*at+fract(vec2(pick*.7549,pick*.5698)),turn*dx,turn*dy).rgb;
 vec2 tilt=read.rg*2.0-1.0;
 return vec3((vec2(-tilt.x,tilt.y)/sqrt(max(1.0-dot(tilt,tilt),.05)))*turn,read.b);
}
vec3 scattered_bump(vec2 at,vec2 dx,vec2 dy,float field){
 float first=floor(field);float blend=field-first;
 if(blend<.35){return turned_bump(at,dx,dy,first);}
 if(blend>.65){return turned_bump(at,dx,dy,first+1.0);}
 return mix(turned_bump(at,dx,dy,first),turned_bump(at,dx,dy,first+1.0),smoothstep(.35,.65,blend));
}
// The same for the 512 m field of clumps and stains.
vec3 turned_stain(vec2 at,vec2 dx,vec2 dy,float pick){
 float angle=pick*2.399;float c=cos(angle);float s=sin(angle);mat2 turn=mat2(vec2(c,s),vec2(-s,c));
 return textureGrad(ground_breakup,turn*at+fract(vec2(pick*.7549,pick*.5698)),turn*dx,turn*dy).rgb;
}
vec3 scattered_stain(vec2 at,vec2 dx,vec2 dy,float field){
 float first=floor(field);float blend=field-first;
 if(blend<.25){return turned_stain(at,dx,dy,first);}
 if(blend>.75){return turned_stain(at,dx,dy,first+1.0);}
 return mix(turned_stain(at,dx,dy,first),turned_stain(at,dx,dy,first+1.0),smoothstep(.25,.75,blend));
}
varying vec3 p;
varying float terrain_height;
void vertex(){p=VERTEX;terrain_height=UV2.x;}
void fragment(){
 float d=length(VERTEX);
 float fine=1.0-smoothstep(8.0,35.0,d);
 vec3 patches=texture(landscape_variation,UV/4800.0+vec2(.5)).rgb;
 vec3 clumps;
 // A second, rotated sampling of the same reproducible noise field breaks up
 // the aligned repetition. The macro mask controls its contribution gradually.
 vec2 rotated=vec2(UV.x*.866-UV.y*.5,UV.x*.5+UV.y*.866);
 float scatter_field=(patches.r+patches.b)*9.0+terrain_height/170.0;
 if(scatter_rock){clumps=scattered_stain(UV/512.0+regional_phase,dFdx(UV)/512.0,dFdy(UV)/512.0,scatter_field);}
 else{
  vec3 alternate=texture(ground_breakup,rotated/512.0+regional_phase).rgb;
  clumps=mix(texture(ground_breakup,UV/512.0).rgb,alternate,smoothstep(.22,.78,patches.b)*.45);
 }
 // Patches under 40 m are only for nearby ground. Across a valley, many of one
 // size read as splodges, so the broad ones take over.
 float close=scatter_rock?1.0-smoothstep(120.0,700.0,d):1.0;
 vec4 character=texture(landscape_character,UV/4800.0+vec2(.5));
 float dry=clamp(1.0-smoothstep(.25,.7,character.g)+(clumps.g-.5)*.25*mix(.25,1.0,close),0.0,1.0);
 if(grass_sample==1){dry=1.0;}
 if(grass_sample==2){dry=0.0;}
 // Compute gradients before the varying branch: the same anisotropic detail
 // is retained at the fade boundary, while invisible far detail is not read.
 vec2 detail_uv=UV/tile_metres;
 vec2 detail_dx=dFdx(detail_uv);vec2 detail_dy=dFdy(detail_uv);
 float blade_contrast=1.0;
 if(fine>0.0){
  vec3 straw=textureGrad(dry_straw,detail_uv,detail_dx,detail_dy).rgb;
  vec3 tussocks=textureGrad(dry_tussocks,detail_uv,detail_dx,detail_dy).rgb;
  // Coarsest mip supplies the actual asset's mean colour, not enlarged blades.
  vec3 mean_straw=textureLod(dry_straw,vec2(.5),10.0).rgb;
  vec3 mean_tussocks=textureLod(dry_tussocks,vec2(.5),10.0).rgb;
  vec3 mean_colour=mix(mean_tussocks,mean_straw,dry);
  vec3 close_colour=mix(tussocks,straw,dry);
  blade_contrast=clamp(dot(close_colour,vec3(.299,.587,.114))/max(dot(mean_colour,vec3(.299,.587,.114)),.02),.35,2.2);
 }
 // Muted meadow palette; preserve strand contrast without the luminous yellow.
 vec3 palette=mix(vec3(.055,.16,.045),vec3(.32,.255,.135),dry);
 float damp=character.r;
 palette=mix(palette,vec3(.057,.079,.036),damp*.75);
 // One blob size with hard edges reads as a leopard print from a vehicle. Mix
 // sizes from 2 to 300 m, and let whole areas be plain or strongly mottled.
 vec2 leaning=vec2(UV.x*.545+UV.y*.839,UV.y*.545-UV.x*.839);
 vec3 wide=texture(ground_breakup,leaning/1733.0+regional_phase*.7).rgb;
 float small_patch=texture(ground_breakup,(scatter_rock?rotated+(wide.gb-.5)*36.0:UV)/217.0+vec2(.17,.63)).r;
 float mottled=smoothstep(.36,.68,wide.g*.6+clumps.b*.4);
 float straw_patch=smoothstep(.48,.66,small_patch);float pale_patch=smoothstep(.51,.7,clumps.r);
 if(scatter_rock){
  float mixed=.5+((clumps.r-.5)*.55+(small_patch-.5)*.3)*close+((wide.r-.5)*.8+(clumps.g-.5)*.75)*mix(.15,1.0,close)+(wide.g-.5)*.7;
  straw_patch=smoothstep(.36,.78,mixed)*mix(.45,.9,mottled);
  pale_patch=smoothstep(.42,.86,1.0-mixed+(wide.b-.5)*.8)*mix(.25,.9,mottled);
 }
 float bare=(scatter_rock?smoothstep(.45,.85,.5+(clumps.g-.5)*mix(.1,.7,close)+(wide.g-.5)*.7+(wide.b-.5)*.5):smoothstep(.38,.7,clumps.g))*(.4+.6*(1.0-character.a));
 palette=mix(palette,vec3(.115,.092,.062),bare*.65);
 palette=mix(palette,vec3(.18,.135,.075),straw_patch*dry*.5);
 palette=mix(palette,vec3(.38,.32,.19),pale_patch*dry*.45);
 vec3 vegetation=palette*mix(1.0,blade_contrast,fine);
 // Clumps and bare patches bridge individual blades and landscape-scale colour.
 float middle=1.0+(clumps.r-.5)*(scatter_rock?mix(.06,.3,mottled):.35)+(scatter_rock?(wide.r-.5)*.3*close+(wide.g-.5)*.3:0.0)+(clumps.g-.5)*.4*mix(.2,1.0,close)+(clumps.b-.5)*.2;
 vegetation*=middle*mix(.82,1.12,character.a);
 // Broad patches are present near and far so the blend has no moving colour ring.
 float patch_value=clamp((patches.r-.5)*.7+(patches.g-.5)*.7+(patches.b-.5)*.5,-.45,.4);
 vegetation*=1.0+patch_value;
 vegetation*=mix(vec3(.82,.92,.72),vec3(1.08,1.0,.89),smoothstep(.3,.7,patches.g));
 vegetation*=mix(.88,1.12,COLOR.a);
 vec3 n=normalize(NORMAL);
 // Choose projections from the actual surface, avoiding stretched cliff bands.
 vec3 terrain_point=vec3(UV.x,terrain_height,UV.y);
 vec3 terrain_dx=dFdx(terrain_point);vec3 terrain_dy=dFdy(terrain_point);
 vec3 face=abs(normalize(cross(terrain_dx,terrain_dy)));
 vec3 weights=pow(face,vec3(4.0));weights/=max(dot(weights,vec3(1.0)),.0001);
 float rock_weight=clamp(max(COLOR.g,character.b)+(clumps.g-.5)*.32*smoothstep(.1,.6,character.b),0.0,1.0);
 // Most ground in view is meadow. Rock is read only where some of it shows.
 bool rocky=rock_weight>.004||!scatter_rock;
 float sv=.23;
 // The bumps' slope along the ring, up and across it, straight from the picture.
 // Differences between pixels turned every rounding step into a black dash.
 vec3 bump_tilt=vec3(0.0);float rock_rough=.87;
 vec3 sides=max(weights-.12,0.0);sides/=max(dot(sides,vec3(1.0)),.0001);
 if(fine>0.0&&rocky){
  float near_field=(clumps.r+clumps.g*1.7)*24.0;vec3 stone=vec3(0.0);
  if(weights.x>.02){stone+=scattered_rock(terrain_point.yz/4.0,terrain_dx.yz/4.0,terrain_dy.yz/4.0,near_field)*weights.x;}
  if(weights.y>.02){stone+=scattered_rock(terrain_point.xz/4.0,terrain_dx.xz/4.0,terrain_dy.xz/4.0,near_field)*weights.y;}
  if(weights.z>.02){stone+=scattered_rock(terrain_point.xy/4.0,terrain_dx.xy/4.0,terrain_dy.xy/4.0,near_field)*weights.z;}
  sv=dot(stone,vec3(.299,.587,.114));
  if(rock_bumps){
   vec3 bump;rock_rough=0.0;
   if(sides.x>0.0){bump=scattered_bump(terrain_point.yz/4.0,terrain_dx.yz/4.0,terrain_dy.yz/4.0,near_field)*sides.x;bump_tilt.yz+=bump.xy;rock_rough+=bump.z;}
   if(sides.y>0.0){bump=scattered_bump(terrain_point.xz/4.0,terrain_dx.xz/4.0,terrain_dy.xz/4.0,near_field)*sides.y;bump_tilt.xz+=bump.xy;rock_rough+=bump.z;}
   if(sides.z>0.0){bump=scattered_bump(terrain_point.xy/4.0,terrain_dx.xy/4.0,terrain_dy.xy/4.0,near_field)*sides.z;bump_tilt.xy+=bump.xy;rock_rough+=bump.z;}
   bump_tilt*=fine;
   rock_rough=mix(.87,clamp(rock_rough+.2,.6,1.0),fine);
  }
 }
 // Slow, irregular coordinate warping breaks repeated rows without a moving pattern.
 vec3 warped=terrain_point+(patches.gbr-.5)*140.0+(clumps.bgb-.5)*18.0;
 vec2 side_x=vec2(warped.y*.8+warped.z*.6,warped.z*.8-warped.y*.6)/53.0;
 vec2 side_y=vec2(warped.x*.6-warped.z*.8,warped.x*.8+warped.z*.6)/71.0;
 vec2 side_z=vec2(warped.x*.8+warped.y*.6,warped.y*.8-warped.x*.6)/61.0+vec2(.31,.57);
 vec2 xx=dFdx(side_x);vec2 xy=dFdy(side_x);vec2 yx=dFdx(side_y);vec2 yy=dFdy(side_y);vec2 zx=dFdx(side_z);vec2 zy=dFdy(side_z);
 // Each side of a wall gets its stains on its own face. Seen from above only,
 // they ran down every wall in stripes.
 // Beds run level, so stains are wider than they are tall.
 if(scatter_rock){warped.y*=1.7;}
 vec3 warped_dx=dFdx(warped);vec3 warped_dy=dFdy(warped);
 vec3 broad_stone=vec3(0.0);vec3 stain=vec3(0.0);
 if(!rocky){
  stain=clumps;broad_stone=vec3(.23);
 }else if(scatter_rock){
  bool stones_seen=d<2200.0;if(!stones_seen){broad_stone=vec3(.23);}
  if(weights.x>.02){
   vec3 mark=mix(scattered_stain(warped.yz/512.0,warped_dx.yz/512.0,warped_dy.yz/512.0,scatter_field),turned_stain(warped.yz/139.0,warped_dx.yz/139.0,warped_dy.yz/139.0,3.0),.4);
   stain+=mark*weights.x;if(stones_seen){broad_stone+=scattered_rock(side_x,xx,xy,scatter_field+mark.g*7.0)*weights.x;}
  }
  if(weights.y>.02){stain+=clumps*weights.y;if(stones_seen){broad_stone+=scattered_rock(side_y,yx,yy,scatter_field+clumps.g*7.0)*weights.y;}}
  if(weights.z>.02){
   vec3 mark=mix(scattered_stain(warped.xy/512.0,warped_dx.xy/512.0,warped_dy.xy/512.0,scatter_field),turned_stain(warped.xy/139.0,warped_dx.xy/139.0,warped_dy.xy/139.0,5.0),.4);
   stain+=mark*weights.z;if(stones_seen){broad_stone+=scattered_rock(side_z,zx,zy,scatter_field+mark.g*7.0)*weights.z;}
  }
 }else{
  broad_stone=texture(rock,side_x).rgb*weights.x+texture(rock,side_y).rgb*weights.y+texture(rock,side_z).rgb*weights.z;
  stain=vec3(0.0,texture(ground_breakup,warped.xy/512.0).g*weights.z+texture(ground_breakup,warped.yz/512.0).g*weights.x+clumps.g*weights.y,clumps.b);
 }
 // The same bumps at the size of whole crags, for walls across a valley.
 float bold=1.6*(1.0-smoothstep(700.0,1800.0,d));
 if(rock_bumps&&rocky&&bold>0.0){
  // Unbent coordinates: the bend moves in half-metre steps. Each side is turned
  // against its 4 m picture, so its slope is turned back.
  vec2 crag_at;
  if(sides.x>0.0){crag_at=scattered_bump(mat2(vec2(.8,-.6),vec2(.6,.8))*terrain_point.yz/53.0,terrain_dx.yz/53.0,terrain_dy.yz/53.0,scatter_field+3.0).xy*sides.x*bold;bump_tilt.yz+=vec2(.8*crag_at.x-.6*crag_at.y,.6*crag_at.x+.8*crag_at.y);}
  if(sides.y>0.0){crag_at=scattered_bump(mat2(vec2(.6,.8),vec2(-.8,.6))*terrain_point.xz/71.0,terrain_dx.xz/71.0,terrain_dy.xz/71.0,scatter_field+3.0).xy*sides.y*bold;bump_tilt.xz+=vec2(.6*crag_at.x+.8*crag_at.y,-.8*crag_at.x+.6*crag_at.y);}
  if(sides.z>0.0){crag_at=scattered_bump(mat2(vec2(.8,-.6),vec2(.6,.8))*terrain_point.xy/61.0,terrain_dx.xy/61.0,terrain_dy.xy/61.0,scatter_field+3.0).xy*sides.z*bold;bump_tilt.xy+=vec2(.8*crag_at.x-.6*crag_at.y,.6*crag_at.x+.8*crag_at.y);}
 }
 float crags=stain.g;
 float broad_value=dot(broad_stone,vec3(.299,.587,.114));
 float strata=mix(stain.b,patches.r,.45);
 // Pale, grey and dark in equal shares everywhere looks painted. Whole faces lean
 // paler or darker, some streaked and some nearly plain.
 float lean_to=0.0;float streaked=.28;
 if(scatter_rock){
  lean_to=(patches.b-.5)*.75+(wide.b-.5)*.5;
  streaked=mix(.2,.46,smoothstep(.36,.64,patches.g));
 }
 vec3 rock_color=mix(vec3(.095,.105,.105),vec3(.26,.245,.205),smoothstep(.5-streaked,.5+streaked,strata+lean_to));
 if(scatter_rock){
  rock_color*=mix(.86,1.14,smoothstep(.34,.66,patches.g*.5+wide.b*.5));
  rock_color*=mix(vec3(.97,1.0,1.04),vec3(1.04,1.0,.94),smoothstep(.36,.64,patches.b*.6+wide.g*.4));
 }
 // Far off, single stones blur into blobs of one size. Large tones take over.
 float stones=clamp(broad_value/.23,.6,1.5);
 if(scatter_rock){stones=mix(stones,1.0,.6*smoothstep(300.0,1500.0,d)+.4*smoothstep(1500.0,2200.0,d))*mix(.8,1.2,smoothstep(.25,.75,wide.g*.5+wide.b*.5));}
 rock_color*=stones*mix(.8,1.2,crags);
 rock_color*=mix(1.0,clamp(sv/.23,.45,1.8),fine);
 vec3 soil=mix(vegetation,rock_color,rock_weight);
 float track=0.0;
 if(tracks_enabled){
  vec2 track_uv=(UV-vec2(-32.0,-900.0))/vec2(64.0,240.0);
  float inside=step(0.0,track_uv.x)*step(track_uv.x,1.0)*step(0.0,track_uv.y)*step(track_uv.y,1.0);
  track=texture(track_mask,track_uv).r*inside*(1.0-rock_weight);
 }
 soil=mix(soil,vec3(.08,.062,.038)*mix(.75,1.25,clumps.r),track*.72);
 float snow=COLOR.b*smoothstep(snow_start,snow_full,terrain_height);
 ALBEDO=mix(soil,vec3(.78,.82,.84),snow);
 // The new dry samples have no matching height maps: keep their colour intact.
 // Procedural clump/crag relief; this is not a height map recovered from the albedo.
 float middle_fade=1.0-smoothstep(100.0,450.0,d);
 float crag_fade=1.0-smoothstep(400.0,1600.0,d);
 float relief=((rock_bumps?0.0:sv*.025)*rock_weight*fine+clumps.r*.12*(1.0-rock_weight)*middle_fade+crags*(rock_bumps?0.0:.65)*rock_weight*crag_fade-track*.045*middle_fade)*(1.0-snow);
 vec3 q0=dFdx(VERTEX);vec3 q1=dFdy(VERTEX);
 vec3 r0=cross(q1,n);vec3 r1=cross(n,q0);
 float determinant=dot(q0,r0);
 vec3 gradient=(r0*dFdx(relief)+r1*dFdy(relief))*sign(determinant)/max(abs(determinant),.00001);
 if(rock_bumps){
  vec3 here=(INV_VIEW_MATRIX*vec4(VERTEX,1.0)).xyz+ring_origin_offset;
  vec3 bump_up=normalize(vec3(-here.x,477464.8293-here.y,0.0));
  vec3 bump_slope=mat3(VIEW_MATRIX)*(vec3(bump_up.y,-bump_up.x,0.0)*bump_tilt.x+bump_up*bump_tilt.y+vec3(0.0,0.0,bump_tilt.z))*rock_weight*(1.0-snow);
  gradient+=bump_slope-n*dot(bump_slope,n);
 }
 NORMAL=normalize(n-gradient);
 ROUGHNESS=mix(mix(.98,.64,damp),rock_rough,rock_weight);
 SPECULAR=mix(.06,.18,damp)*(1.0-snow);METALLIC=0.0;
}
