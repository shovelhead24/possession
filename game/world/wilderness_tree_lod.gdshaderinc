uniform bool lod_fade_enabled=false;
uniform bool lod_far_surface=false;
uniform float lod_fade_start=90.0;
uniform float lod_fade_end=130.0;
uniform bool lod_normalize_height=true;
uniform bool lod_instance_fade=false;
varying vec3 lod_tree_root;
varying float lod_tree_height;
varying float lod_custom_fade;
float tree_lod_noise(vec2 pixel,vec3 root){
 vec3 anchored=root+ring_origin_offset;
 float phase=dot(floor(anchored*.25),vec3(.1031,.11369,.13787));
 return fract(52.9829189*fract(dot(floor(pixel),vec2(.06711056,.00583715))+phase));
}
void tree_lod_fragment(vec2 pixel,vec3 camera){
 if(!lod_fade_enabled){return;}
 float distance_m=distance(camera,lod_tree_root);
 if(lod_normalize_height){distance_m*=10.0/max(.001,lod_tree_height);}
 float blend=lod_instance_fade?clamp(lod_custom_fade,0.0,1.0):smoothstep(lod_fade_start,lod_fade_end,distance_m);
 float threshold=tree_lod_noise(pixel,lod_tree_root);
 if((lod_far_surface && threshold>=blend)||(!lod_far_surface && threshold<blend)){discard;}
}
