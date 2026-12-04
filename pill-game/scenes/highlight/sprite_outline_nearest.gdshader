shader_type spatial;
// Pixel-art version of sprite_outline.gdshader (crisp, unfiltered pixels).
// Draws a Sprite3D's picture plus an optional outline around its solid shape.
// Used by Highlightable, which fills in the uniforms from the sprite.
//
// The quad is grown by `pad` meters on every side, so the outline is never cut
// off at the picture's edges, even when the art fills its whole square.

render_mode unshaded, cull_disabled, depth_draw_opaque;

uniform sampler2D sprite_texture : source_color, filter_nearest;

#include "res://scenes/highlight/sprite_outline.gdshaderinc"
