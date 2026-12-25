// Independent of camera-local light energy; origin is supplied by the review.
uniform bool ring_cycle_enabled=false;
uniform vec3 cycle_origin=vec3(0.0);
uniform float cycle_radius=477464.8293;
uniform vec3 cycle_moon=vec3(0,1,0);
uniform float cycle_moon_gain=0.0;
uniform vec3 cycle_sun=vec3(0,1,0);
uniform float cycle_sun_gain=1.0;
uniform float cycle_ambient_gain=1.0;
// One haze for the ground, ring, walls and clouds. see .decisions/rendering.md#one-haze
// Air is densest at the floor and thins with height, so it gathers along the
// ring and lets the far side show through.
uniform float air_density=0.0;
uniform float air_height=2500.0;
uniform float air_far_clear=0.0;
uniform vec3 air_color=vec3(0.62,0.74,0.86); // as seen on screen, like the sky
float ring_height(vec3 position) {
 vec3 p=position+cycle_origin;
 return cycle_radius-length(vec2(p.x,cycle_radius-p.y));
}
float ring_haze(vec3 position, vec3 eye) {
 vec3 path=position-eye;
 float span=length(path);
 // A straight line between two places on the ring climbs out of the air.
 float air=span/(1.0+dot(path.xy,path.xy)/(4.0*cycle_radius*air_height));
 float a=max(ring_height(eye),0.0)/air_height;
 float b=max(ring_height(position),0.0)/air_height;
 air*=abs(b-a)>0.01 ? (exp(-a)-exp(-b))/(b-a) : exp(-a);
 air*=1.0-air_far_clear*smoothstep(40000.0,250000.0,span);
 return 1.0-exp(-min(air_density*air,20.0));
}
float ring_sun_height(vec3 position) {
 vec3 p=position+cycle_origin;
 return dot(normalize(vec3(-p.x,cycle_radius-p.y,0.0)),normalize(cycle_sun));
}
vec3 ring_cloud_light(float height) {
 float daylight=smoothstep(-0.12,0.30,height);
 float warm=(1.0-smoothstep(0.02,0.42,abs(height)))*smoothstep(-0.18,0.0,height);
 return mix(mix(vec3(0.12,0.16,0.27),vec3(1.0),daylight),vec3(1.0,0.53,0.30),warm*0.65);
}
// Half the air is at each end of the view. Remote air is lit by its own sun, so
// dusk shows along the ring, but thick air close by hides it.
vec3 ring_haze_color(vec3 position, float distance_to_camera, float fog) {
 if(!ring_cycle_enabled) return air_color;
 float daylight=smoothstep(-0.12,0.30,ring_sun_height(position));
 vec3 regional=mix(vec3(0.018,0.028,0.055),vec3(0.62,0.74,0.86),daylight);
 float through=sqrt(max(1.0-fog,0.0));
 return mix(air_color,regional,through/(1.0+through)*smoothstep(20000.0,120000.0,distance_to_camera));
}
// Mix as Godot's own fog does on the near ground, so the two meet unseen.
vec3 ring_air_mix(vec3 surface, vec3 haze, float fog) { return sqrt(mix(surface*surface,haze*haze,fog)); }
// The FOG output is converted for the screen and the ring's own colours are not.
vec4 ring_fog(vec3 position, vec3 eye) {
 float fog=ring_haze(position,eye);
 return vec4(pow(ring_haze_color(position,distance(position,eye),fog),vec3(2.2)),fog);
}
vec3 ring_surface_light(vec3 albedo, vec3 normal, vec3 position, float fog, float distance_to_camera) {
 float height=ring_sun_height(position);
 float daylight=smoothstep(-0.12,0.30,height);
 float warm=(1.0-smoothstep(0.02,0.42,abs(height)))*smoothstep(-0.18,0.0,height);
 vec3 sunlight=mix(vec3(1.0,0.96,0.90),vec3(1.0,0.39,0.15),warm);
 vec3 ambient=mix(vec3(0.018,0.025,0.045),vec3(0.20),daylight)*cycle_ambient_gain;
 vec3 lit=albedo*(ambient+0.8*max(dot(normal,normalize(cycle_sun)),0.0)*sunlight*cycle_sun_gain);
 vec3 absolute_position=position+cycle_origin;
 vec3 radial_up=normalize(vec3(-absolute_position.x,cycle_radius-absolute_position.y,0.0));
 float moon_above=smoothstep(-0.05,0.20,dot(radial_up,cycle_moon));
 lit+=albedo*vec3(.52,.66,1.0)*max(dot(normal,cycle_moon),0.0)*cycle_moon_gain*(1.0-daylight)*moon_above;
 return ring_air_mix(lit,ring_haze_color(position,distance_to_camera,fog),fog);
}
