shader_type spatial;
#include "res://world/performance_ring_light.gdshaderinc"
varying vec3 place;
uniform vec4 base_color : source_color = vec4(0.35, 0.39, 0.40, 1.0);
uniform vec3 emissive_color : source_color = vec3(0.0);
uniform float material_metallic = 0.0;
uniform float material_roughness = 0.68;
void vertex() { place=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz; }
void fragment() {
	ALBEDO = base_color.rgb;
	METALLIC = material_metallic;
	ROUGHNESS = material_roughness;
	EMISSION = emissive_color;
	FOG = ring_fog(place,CAMERA_POSITION_WORLD);
}
