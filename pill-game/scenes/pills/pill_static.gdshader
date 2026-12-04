shader_type spatial;
// "TV static" look for a pill you can't make out: flickering blocky noise over
// grey, a few scrolling scanline bands, and a gentle wobble of the surface.
// Used on the grey pills during the player's peek (see Pill.set_static).

render_mode unshaded;

uniform vec4 base_color : source_color = vec4(0.25, 0.25, 0.25, 1.0);
uniform vec4 static_color : source_color = vec4(0.85, 0.85, 0.85, 1.0);
// How much of the noise shows over the grey (0 = plain grey).
uniform float noise_strength : hint_range(0.0, 1.0) = 0.7;
// Noise cells across the pill's surface (higher = finer static).
uniform float noise_cells = 24.0;
// How many times per second the static changes.
uniform float flicker_fps = 24.0;
// Scanline bands: how many, how fast they scroll, how strong.
uniform float band_count = 6.0;
uniform float band_speed = 1.5;
uniform float band_strength : hint_range(0.0, 1.0) = 0.35;
// Surface wobble, in meters, and how fast / how wavy it is.
uniform float wave_amplitude = 0.002;
uniform float wave_speed = 6.0;
uniform float wave_frequency = 120.0;
// Different per pill, so neighbours don't flicker in sync.
instance uniform float seed = 0.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void vertex() {
	float wave = sin(VERTEX.y * wave_frequency + TIME * wave_speed + seed * 6.2831);
	VERTEX += NORMAL * wave * wave_amplitude;
}

void fragment() {
	float frame = floor(TIME * flicker_fps);
	vec2 cell = floor(UV * noise_cells);
	float n = hash(cell + vec2(frame * 1.37, seed * 91.7));
	float band = 0.5 + 0.5 * sin((UV.y * band_count + TIME * band_speed) * 6.2831);
	vec3 color = mix(base_color.rgb, static_color.rgb * n, noise_strength);
	color = mix(color, color * 0.4, band * band_strength);
	ALBEDO = color;
}
