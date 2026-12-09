shader_type spatial;
uniform vec4 base_color : source_color = vec4(0.35, 0.39, 0.40, 1.0);
uniform vec3 emissive_color : source_color = vec3(0.0);
uniform float material_metallic = 0.0;
uniform float material_roughness = 0.68;
uniform vec3 haze_color : source_color = vec3(0.62, 0.7, 0.78);
uniform float haze_density = 0.0;
uniform float haze_cap = 1.0;
void fragment() {
	ALBEDO = base_color.rgb;
	METALLIC = material_metallic;
	ROUGHNESS = material_roughness;
	EMISSION = emissive_color;
	float haze = min(1.0 - exp(-haze_density * length(VERTEX)), haze_cap);
	FOG = vec4(haze_color, haze);
}
