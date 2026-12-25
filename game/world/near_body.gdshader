shader_type spatial;
// The player's own body, seen from inside it. The camera cannot draw anything
// nearer than its near plane, and that cannot come closer without losing the far
// side of the ring. Whatever is nearer is drawn where it is, at a depth just past
// that plane, so an arm is never cut open.
uniform sampler2D albedo_map : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_map : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D surface_map : hint_default_white, filter_linear_mipmap;
uniform sampler2D glow_map : source_color, hint_default_black, filter_linear_mipmap;
uniform float metal = 0.5;
uniform float near = 0.5;

void vertex() {
	vec4 seen = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	POSITION = PROJECTION_MATRIX * seen;
	float away = -seen.z;
	if (away < near * 1.1) {
		vec4 there = PROJECTION_MATRIX * vec4(0.0, 0.0, -(near * 1.002 + max(away, 0.0) * 0.089), 1.0);
		POSITION.z = there.z / there.w * POSITION.w;
	}
}

void fragment() {
	vec4 surface = texture(surface_map, UV);
	ALBEDO = texture(albedo_map, UV).rgb;
	NORMAL_MAP = texture(normal_map, UV).rgb;
	METALLIC = surface.b * metal;
	ROUGHNESS = surface.g;
	EMISSION = texture(glow_map, UV).rgb;
}
