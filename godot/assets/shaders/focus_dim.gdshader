shader_type canvas_item;
// Coach focus (GDD §7): darkens the screen around a tip, with a soft hole over the thing the tip points at.

uniform vec4 tint : source_color = vec4(0.05, 0.03, 0.04, 1.0);
uniform float alpha = 0.0;
// The hole in the rect's own pixels: x, y, width, height. Width 0 = no hole.
uniform vec4 hole = vec4(0.0);
uniform vec2 size = vec2(1920.0, 1080.0);
// Feather of the hole's edge, px.
uniform float soft = 28.0;

void fragment() {
	float m = 1.0;
	if (hole.z > 0.0) {
		vec2 p = UV * size;
		vec2 d = abs(p - (hole.xy + hole.zw * 0.5)) - hole.zw * 0.5;
		float dist = length(max(d, vec2(0.0))) + min(max(d.x, d.y), 0.0);
		m = smoothstep(0.0, soft, dist);
	}
	COLOR = vec4(tint.rgb, alpha * m);
}
