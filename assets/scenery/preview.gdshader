shader_type canvas_item;
uniform sampler2D artwork : source_color, filter_linear_mipmap, repeat_disable;
#define SCENERY_ID 0
#include "res://assets/scenery/motion.gdshaderinc"

varying vec4 modulation;

void vertex() {
	modulation = COLOR;
}

void fragment() {
	COLOR = vec4(scenery_color(artwork, UV), 1.0) * modulation;
}
