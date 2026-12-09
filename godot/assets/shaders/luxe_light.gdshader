shader_type canvas_item;
// LuxeFx light layer (art/canvas/lib/fx.js flowLight, duel_moments.html 4): a dim, gold rays
// round `center` and a warm glow, plus up to 3 halos behind the pick cards. Worked out per grid cell
// (640x360 grid, `cells` = node size / 3), so the rays stay pixel-stepped while they turn and the glow
// is banded. Rays turn with TIME * spin; glow and halos breathe with `pulse`.

uniform vec2 cells = vec2(640.0, 360.0);
uniform vec2 center = vec2(320.0, 190.0);
uniform float ray_length = 300.0;
uniform float glow_radius = 150.0;
uniform float spin = 0.12;
uniform float ray_alpha = 1.0;
uniform float glow_alpha = 0.55;
// Glow breathing: amount (share of the glow) and speed (radians per second).
uniform float pulse = 0.18;
uniform float pulse_speed = 2.2;
// Background dim under the light (0 = none, 0.8 = the Flow pick).
uniform float dim = 0.0;
// Glow steps (pixel banding instead of a smooth gradient); 0 = smooth.
uniform float bands = 12.0;
// Halos: xy = center (grid px), z = radius, w = strength.
uniform int halo_count = 0;
uniform vec4 halo0 = vec4(0.0);
uniform vec4 halo1 = vec4(0.0);
uniform vec4 halo2 = vec4(0.0);
uniform vec3 sky : source_color = vec3(0.086, 0.075, 0.071);
uniform vec3 warm : source_color = vec3(0.851, 0.635, 0.243);
uniform vec3 gold : source_color = vec3(0.941, 0.773, 0.416);

float halo(vec2 p, vec4 h) {
	float t = max(0.0, 1.0 - length(vec2((p.x - h.x) / 1.25, p.y - h.y)) / h.z);
	return t * t * h.w;
}

void fragment() {
	vec2 p = floor(UV * cells) + 0.5;
	float dx = (p.x - center.x) / 1.5;
	float dy = p.y - center.y;
	float r = length(vec2(dx, dy));
	float a = atan(dy, dx) + 0.05 + TIME * spin;
	float seg = (a + 3.14159265) / (3.14159265 / 12.0);
	float edge = abs(fract(seg) - 0.5);
	float ray = mod(floor(seg), 2.0) < 0.5 ? max(0.0, 1.0 - r / ray_length) * (edge < 0.32 ? 0.38 : 0.2) : 0.0;
	ray *= ray_alpha * (0.9 + 0.1 * sin(TIME * pulse_speed * 1.3 + 1.0));
	float breathe = 1.0 + pulse * sin(TIME * pulse_speed);
	float glow = pow(max(0.0, 1.0 - r / glow_radius), 2.0) * glow_alpha;
	if (halo_count > 0) glow += halo(p, halo0);
	if (halo_count > 1) glow += halo(p, halo1);
	if (halo_count > 2) glow += halo(p, halo2);
	glow = min(0.8, glow * breathe);
	if (bands > 0.0) glow = floor(glow * bands + 0.5) / bands;
	float A = 1.0 - (1.0 - dim) * (1.0 - ray) * (1.0 - glow);
	vec3 c = sky * dim * (1.0 - ray) * (1.0 - glow) + warm * ray * (1.0 - glow) + gold * glow;
	COLOR = A > 0.001 ? vec4(c / A, A) : vec4(0.0);
}
