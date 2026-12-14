shader_type canvas_item;
// Darkens the edges of the screen. `amount` 0 = off, 1 = full.

uniform float amount : hint_range(0.0, 1.0) = 0.0;
uniform vec4 tint : source_color = vec4(0.0, 0.0, 0.0, 1.0);
// Distance from the center (0 = center, 1 = middle of a screen edge,
// about 1.41 = a corner) where darkening starts and where it's full.
uniform float inner_radius = 0.55;
uniform float outer_radius = 1.3;

void fragment() {
	float d = length((UV - vec2(0.5)) * 2.0);
	float edge = smoothstep(inner_radius, outer_radius, d);
	COLOR = vec4(tint.rgb, tint.a * edge * amount);
}
