// Shared body of the sprite outline shaders (sprite_outline.gdshader for smooth
// pictures, sprite_outline_nearest.gdshader for pixel art). Each defines its
// own `sprite_texture` sampler (the filtering differs) and then includes this.
uniform vec2 quad_size = vec2(1.0);   // the sprite's size in meters
uniform float pad = 0.0;              // extra margin in meters (= outline width)
uniform float outline_texels = 4.0;   // outline thickness in picture pixels
uniform vec4 outline_color : source_color = vec4(1.0);
uniform bool outline_on = false;
uniform float alpha_cut = 0.5;

varying vec2 picture_uv;

void vertex() {
	// Push each corner outward by `pad`. A Sprite3D's quad lies in its local
	// XY plane, with UV.y = 0 at the top.
	vec2 corner = UV * 2.0 - 1.0;  // -1..1
	VERTEX.x += corner.x * pad;
	VERTEX.y -= corner.y * pad;
	// Map the grown quad back so the picture keeps its size and place.
	vec2 grow = (quad_size + 2.0 * pad) / quad_size;
	picture_uv = (UV - 0.5) * grow + 0.5;
}

float alpha_at(vec2 uv) {
	if (uv.x < 0.0 || uv.y < 0.0 || uv.x > 1.0 || uv.y > 1.0) {
		return 0.0;  // outside the picture: see-through
	}
	return texture(sprite_texture, uv).a;
}

void fragment() {
	vec4 picture = vec4(0.0);
	if (picture_uv.x >= 0.0 && picture_uv.y >= 0.0 && picture_uv.x <= 1.0 && picture_uv.y <= 1.0) {
		picture = texture(sprite_texture, picture_uv) * COLOR;  // COLOR = the sprite's modulate
	}
	if (picture.a >= alpha_cut) {
		ALBEDO = picture.rgb;
	} else if (outline_on) {
		// See-through pixel: outline it if any solid pixel is within reach.
		vec2 step_uv = outline_texels / vec2(textureSize(sprite_texture, 0));
		float near = 0.0;
		for (int i = 0; i < 16; i++) {
			float angle = float(i) * 6.2831853 / 16.0;
			vec2 dir = vec2(cos(angle), sin(angle));
			near = max(near, alpha_at(picture_uv + dir * step_uv));
			near = max(near, alpha_at(picture_uv + dir * step_uv * 0.5));
		}
		if (near < alpha_cut) {
			discard;
		}
		ALBEDO = outline_color.rgb;
	} else {
		discard;
	}
}
