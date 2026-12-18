shader_type canvas_item;
// Danger glow around the screen's edges (EdgeWarning: the Counter is On Fire).

uniform vec4 glow : source_color = vec4(0.95, 0.12, 0.08, 1.0);
uniform float alpha = 0.0;
// How far the glow reaches in from the edge, as a share of the screen height.
uniform float reach = 0.16;
uniform vec2 size = vec2(1920.0, 1080.0);

void fragment() {
	vec2 p = UV * size;
	float edge = min(min(p.x, size.x - p.x), min(p.y, size.y - p.y)) / size.y;
	float m = 1.0 - smoothstep(0.0, reach, edge);
	COLOR = vec4(glow.rgb, alpha * m * m);
}
