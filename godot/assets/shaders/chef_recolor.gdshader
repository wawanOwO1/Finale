shader_type spatial;
// Chef model material with one color swapped (e.g. the player's apron brown → teal), so a GLB's
// baked texture can be recolored without editing the image. Texels close to `from_color` move to
// `to_color`, keeping their light/dark variation. Set up by Chef (scripts/stage/chef.gd).
render_mode diffuse_burley, specular_disabled;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform vec4 albedo_tint : source_color = vec4(1.0);
uniform vec4 from_color : source_color = vec4(0.627, 0.365, 0.188, 1.0);
uniform vec4 to_color : source_color = vec4(0.184, 0.435, 0.478, 1.0);
// RGB distance that is fully swapped / where the swap fades out.
uniform float tolerance : hint_range(0.0, 1.0) = 0.12;
uniform float softness : hint_range(0.001, 0.5) = 0.08;

float luma(vec3 c) {
	return dot(c, vec3(0.2126, 0.7152, 0.0722));
}

void fragment() {
	vec3 src = texture(albedo_tex, UV).rgb * albedo_tint.rgb;
	float d = distance(src, from_color.rgb);
	float mask = 1.0 - smoothstep(tolerance, tolerance + softness, d);
	vec3 swapped = to_color.rgb * (luma(src) / max(luma(from_color.rgb), 0.001));
	ALBEDO = mix(src, clamp(swapped, 0.0, 1.0), mask);
	ROUGHNESS = 1.0;
}
