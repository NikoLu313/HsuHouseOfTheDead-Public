shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
uniform sampler2D artwork : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 eye;
uniform vec3 forward_axis;
uniform vec3 up_axis;
uniform vec2 frame_span;
uniform float brightness = 1.0;
#define SCENERY_ID 0
#include "res://assets/scenery/motion.gdshaderinc"
varying vec3 world_point;

void vertex() {
	world_point = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 ray = world_point - eye;
	float depth = max(dot(ray, forward_axis), 0.001);
	vec2 uv = vec2(0.5) + vec2(ray.x, -dot(ray, up_axis)) / (depth * frame_span);
	// 中央沿用原畫投影與地坪落點。超出原畫的周邊以漸暗的反射延伸，避免拉寬站台。
	vec2 outside = max(abs(uv - 0.5) - 0.5, vec2(0.0));
	float border = max(outside.x, outside.y);
	vec2 art_uv = clamp(uv, vec2(0.0), vec2(1.0)) - sign(uv - 0.5) * min(outside * 0.45, vec2(0.12));
	vec3 ink = scenery_color(artwork, art_uv);
	float shade = 0.75 * smoothstep(0.0, 0.045, border) + 0.25 * smoothstep(0.045, 0.27, border);
	ALBEDO = mix(ink, vec3(0.011, 0.016, 0.018), shade) * brightness;
}
