shader_type canvas_item;
// The game's one backdrop (GDD §7): a checkered tablecloth with kitchen icons that drifts diagonally, one whole
// drawn pixel at a time. Every screen uses it in its own color (`base`). The screen wipe (ScreenWipe) is the
// same cloth laid over the screen square by square: `cover` 0→1 lays it, `reveal` 0→1 takes it away again.
// The squares line up with the cloth below, because both follow TIME. Sizes are in stage px.

uniform sampler2D icons : filter_nearest, repeat_enable; // white icons on dark, one tile
uniform vec3 base : source_color = vec3(0.141, 0.255, 0.247);
uniform vec2 drift = vec2(10.0, -10.0); // drawn pixels per second; whole numbers loop without a jump
uniform float cell = 40.0; // drawn pixels per checker cell
uniform float tile = 160.0; // drawn pixels per icon tile
uniform float grid = 3.0; // stage px per drawn pixel
uniform float cover : hint_range(0.0, 1.0) = 1.0;
uniform float reveal : hint_range(0.0, 1.0) = 0.0;
uniform float from_right : hint_range(0.0, 1.0) = 0.0; // 1 = the wipe runs the other way (going back)
uniform float spread = 0.5; // share of the wipe in which one square grows

varying vec2 pos;

void vertex() {
	pos = VERTEX;
}

// 0..1: how far the square that waits `d` has grown when the wipe is at `t`.
float grown(float t, float d) {
	return clamp((t - d * (1.0 - spread)) / spread, 0.0, 1.0);
}

void fragment() {
	vec2 moved = floor(drift * TIME);
	vec2 p = floor(pos / grid) - moved;
	vec2 c = floor(p / cell);
	bool odd = mod(c.x + c.y, 2.0) > 0.5;
	float ink = odd ? 0.0 : step(0.5, textureLod(icons, (p + 0.5) / tile, 0.0).r);
	vec3 col = mix(odd ? base * 0.87 : base, base * 1.28, ink);
	float a = 1.0;
	if (cover < 1.0 || reveal > 0.0) {
		vec2 at = (c + 0.5) * cell + moved; // the square's centre on the screen, drawn pixels
		float d = clamp((at.x + at.y) / 1000.0, 0.0, 1.0);
		d = mix(d, 1.0 - d, from_right);
		vec2 f = abs(p + 0.5 - (c + 0.5) * cell) / (cell * 0.5);
		float r = max(f.x, f.y);
		float in_ = grown(cover, d);
		float out_ = 1.0 - grown(reveal, d);
		float g = min(in_, out_);
		a = step(r, g) * step(0.001, g);
		// A bright hem while a square is growing or shrinking.
		if (g < 1.0 && r > g - 0.1) {
			col = base * 1.7;
		}
	}
	COLOR = vec4(col, a);
}
