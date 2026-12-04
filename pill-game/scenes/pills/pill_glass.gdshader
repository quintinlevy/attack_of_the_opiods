shader_type spatial;
// Colored glass marble look for a pill shown in its color (see Pill):
//   - a deep, saturated body color, with a little of the table showing
//     through, bent by the curve;
//   - a reflected "horizon": the upper half reflects a lighter sky and the
//     lower half a darker floor, with a crisp line between them;
//   - slightly lighter edges, and small, sharp highlight dots.

render_mode blend_mix, depth_draw_always, cull_back, specular_schlick_ggx;

uniform vec4 glass_color : source_color = vec4(0.1, 0.45, 0.85, 1.0);
uniform sampler2D screen_texture : hint_screen_texture, filter_linear_mipmap;

// How much of the table shows through the glass (0 = solid color).
uniform float see_through : hint_range(0.0, 1.0) = 0.25;
// How much the glass bends what's behind it.
uniform float refraction : hint_range(0.0, 0.2) = 0.05;
// Brightness of the body color.
uniform float body_brightness : hint_range(0.0, 2.0) = 0.85;
// Reflected horizon: how much lighter the top half and darker the bottom half look.
uniform float top_lighten : hint_range(0.0, 1.0) = 0.18;
uniform float bottom_darken : hint_range(0.0, 1.0) = 0.45;
// How sharp the line between them is (smaller = sharper).
uniform float horizon_softness : hint_range(0.001, 0.5) = 0.03;
// Lighter rim at the edges, and how thin it is.
uniform float edge_light : hint_range(0.0, 1.0) = 0.2;
uniform float fresnel_power = 3.0;
// Sharp highlights from the scene's lights.
uniform float roughness : hint_range(0.0, 1.0) = 0.02;
uniform float specular : hint_range(0.0, 1.0) = 0.8;
// Two small bright highlight dots, as if from lamps (directions in world space).
uniform float dot_strength : hint_range(0.0, 5.0) = 1.2;
uniform float dot_size : hint_range(50.0, 5000.0) = 350.0;
uniform vec3 dot_direction_1 = vec3(0.3, 0.9, 0.3);
uniform vec3 dot_direction_2 = vec3(-0.5, 0.35, 0.8);

void fragment() {
	vec3 world_normal = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec3 world_view = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	vec3 reflected = reflect(-world_view, world_normal);
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float fresnel = pow(1.0 - facing, fresnel_power);

	// Body: the glass color, with a bit of the (bent) table showing through.
	vec3 tint = glass_color.rgb;
	vec3 behind = textureLod(screen_texture, SCREEN_UV - NORMAL.xy * refraction, 0.0).rgb;
	vec3 body = tint * body_brightness;
	body = mix(body, behind * tint * 1.6, see_through);

	// Reflected horizon: lighter above, darker below.
	float above = smoothstep(-horizon_softness, horizon_softness, reflected.y);
	body = mix(body * (1.0 - bottom_darken), body + tint * top_lighten + vec3(top_lighten * 0.15), above);

	// Lighter edges.
	body += (tint * 0.6 + vec3(0.4)) * fresnel * edge_light;

	// Small sharp highlight dots.
	float dots = pow(max(dot(reflected, normalize(dot_direction_1)), 0.0), dot_size)
			+ pow(max(dot(reflected, normalize(dot_direction_2)), 0.0), dot_size);

	ALBEDO = vec3(0.0);
	ROUGHNESS = roughness;
	SPECULAR = specular;
	METALLIC = 0.0;
	EMISSION = body + vec3(dots * dot_strength);
	ALPHA = 1.0;
}
