shader_type canvas_item;
// The duel's backdrop (the DuelBackdrop node in duel_ui.tscn, GDD §7): a checkered tablecloth with kitchen
// icons that drifts diagonally, one whole drawn pixel at a time. Works on any Control; sizes are in stage px.

uniform sampler2D icons : filter_nearest, repeat_enable; // white icons on dark, one tile
uniform vec3 check_a : source_color = vec3(0.141, 0.255, 0.247);
uniform vec3 check_b : source_color = vec3(0.122, 0.224, 0.216);
uniform vec3 icon_color : source_color = vec3(0.184, 0.318, 0.302);
uniform vec2 drift = vec2(10.0, -10.0); // drawn pixels per second; whole numbers loop without a jump
uniform float cell = 40.0; // drawn pixels per checker cell
uniform float tile = 160.0; // drawn pixels per icon tile
uniform float grid = 3.0; // stage px per drawn pixel

varying vec2 pos;

void vertex() {
	pos = VERTEX;
}

void fragment() {
	vec2 p = floor(pos / grid) - floor(drift * TIME);
	vec2 c = floor(p / cell);
	bool odd = mod(c.x + c.y, 2.0) > 0.5;
	float ink = odd ? 0.0 : step(0.5, textureLod(icons, (p + 0.5) / tile, 0.0).r);
	COLOR = vec4(mix(odd ? check_b : check_a, icon_color, ink), 1.0);
}
