shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_opaque, fog_disabled;
uniform sampler2D source_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool has_texture = false;
uniform bool foliage = true;
uniform bool two_sided = true;
uniform vec4 source_colour : source_color = vec4(1.0);
uniform vec3 source_tint : source_color = vec3(1.0);
uniform vec2 uv_scale = vec2(1.0);
uniform vec2 uv_offset = vec2(0.0);
uniform float cut = 0.5;
uniform float source_lod_bias = 0.0;
uniform int pass_mode = 0; // 0 neutral albedo, 1 encoded object normals, 2 type
varying vec3 object_normal;
vec3 decode_srgb(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c));
}
void vertex() { object_normal = NORMAL; }
void fragment() {
	if (!two_sided && !FRONT_FACING) discard;
	vec4 colour = has_texture ? texture(source_tex, UV * uv_scale + uv_offset, source_lod_bias) : vec4(1.0);
	if (foliage && colour.a < cut) discard;
	if (pass_mode == 0) {
		ALBEDO = colour.rgb * source_colour.rgb * (foliage ? source_tint : vec3(1.0));
	} else if (pass_mode == 1) {
		vec3 n = normalize(object_normal);
		if (foliage && !FRONT_FACING) n = -n;
		vec3 encoded = n * 0.5 + 0.5;
		// The atlas is data, not an sRGB colour texture. Neutralize the renderer's
		// final linear-to-sRGB conversion where that conversion is enabled.
		ALBEDO = OUTPUT_IS_SRGB ? encoded : decode_srgb(encoded);
	} else {
		ALBEDO = foliage ? vec3(1.0) : vec3(0.0);
	}
	// No ALPHA assignment: surviving fragments stay opaque and write depth.
	// The SubViewport's transparent clear provides the separate coverage mask.
}
