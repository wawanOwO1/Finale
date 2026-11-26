shader_type spatial;
// Inverted-hull outline (ART_DIRECTION §2 fallback): the mesh is drawn again, grown along its
// normals, back faces only, in flat ink. Used on chef models so they read against the stage even
// where the depth-based outline in pixel_post finds no depth jump (top-down camera, chef on floor).
// The hull grows in screen space, so the line keeps the same pixel width in wide shots and close-ups.
render_mode unshaded, cull_front, shadows_disabled, depth_draw_opaque;

uniform vec4 color : source_color = vec4(0.231, 0.141, 0.078, 1.0);
// Line width in pixels of the rendered viewport.
uniform float thickness_px : hint_range(0.0, 8.0, 0.1) = 1.5;

void vertex() {
	vec4 clip = PROJECTION_MATRIX * (MODELVIEW_MATRIX * vec4(VERTEX, 1.0));
	vec3 view_n = normalize((MODELVIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec2 dir = (PROJECTION_MATRIX * vec4(view_n, 0.0)).xy;
	if (length(dir) > 0.0001) {
		clip.xy += normalize(dir) * thickness_px * 2.0 / VIEWPORT_SIZE * clip.w;
	}
	POSITION = clip;
}

void fragment() {
	ALBEDO = color.rgb;
}
