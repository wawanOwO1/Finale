shader_type spatial;
// Inverted-hull outline (ART_DIRECTION §2 fallback): the mesh is drawn again, grown along its
// normals, back faces only, in flat ink. Used on chef models so they read against the stage even
// where the depth-based outline in pixel_post finds no depth jump (top-down camera, chef on floor).
render_mode unshaded, cull_front, shadows_disabled, depth_draw_opaque;

uniform vec4 color : source_color = vec4(0.231, 0.141, 0.078, 1.0);
// Thickness in world units (independent of the model's scale).
uniform float thickness : hint_range(0.0, 0.2, 0.001) = 0.035;

void vertex() {
	vec3 n = normalize(NORMAL);
	float s = length(MODEL_MATRIX[0].xyz);
	VERTEX += n * thickness / max(s, 0.0001);
}

void fragment() {
	ALBEDO = color.rgb;
}
