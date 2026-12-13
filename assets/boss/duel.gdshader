shader_type canvas_item;
render_mode unshaded;

// 每位首領獨立編譯，所有計時來自戰鬥或設定集。暫停時不採用 TIME。
#define TICKET_MAW
uniform float clock_s;
uniform float movement;
uniform float warning;
uniform float remaining;
uniform float pulse;
uniform float progress;
uniform float damage;
uniform float left_done;
uniform float right_done;
uniform float recoil;
uniform float lunge;
uniform bool posing;
#if defined(BLOOD_DUKE) || defined(LAMP_KEEPER)
uniform bool framed = false;
#endif

float spot(vec2 p, vec2 center, vec2 radii) {
	vec2 q = (p - center) / radii;
	return exp(-dot(q, q));
}

float oval(vec2 p, vec2 center, vec2 radii) {
	return 1.0 - smoothstep(0.65, 1.0, length((p - center) / radii));
}

float soft_oval(vec2 p, vec2 center, vec2 radii) {
	return 1.0 - smoothstep(0.34, 1.07, length((p - center) / radii));
}

float stroke(vec2 p, vec2 a, vec2 b, float width) {
	vec2 ab = b - a;
	vec2 d = p - a - ab * clamp(dot(p - a, ab) / max(dot(ab, ab), 0.0000001), 0.0, 1.0);
	return 1.0 - smoothstep(width * 0.55, width + 0.00065, length(d));
}

vec2 turn(vec2 p, vec2 pivot, float angle) {
	vec2 aspect = vec2(1.6, 1.0);
	vec2 d = (p - pivot) * aspect;
	float s = sin(angle);
	float c = cos(angle);
	return pivot + vec2(c*d.x - s*d.y, s*d.x + c*d.y) / aspect;
}

#include "res://assets/boss/station_motion.gdshaderinc"
#include "res://assets/boss/castle_motion.gdshaderinc"
#include "res://assets/boss/ocean_motion.gdshaderinc"
#include "res://assets/boss/printshop_motion.gdshaderinc"

varying vec4 tint;

void vertex() {
	tint = COLOR;
}

void fragment() {
	vec2 uv = UV;
	vec3 glow = vec3(0.0);
	float light = 1.0;
	if (posing) {
		pose(UV, uv, glow, light);
	} else {
		// 受擊與攻擊另有原畫，不能把待機的眼睛、指節畫在新姿勢上。
		float rim = smoothstep(0.19, 0.60, length((UV - vec2(0.5, 0.44)) * vec2(1.15, 1.0)));
		glow += vec3(0.32, 0.19, 0.07) * recoil * (1.0 - rim);
		glow += vec3(0.33, 0.044, 0.005) * lunge * rim;
	}
	vec2 edge = TEXTURE_PIXEL_SIZE * 0.5;
	vec4 ink = texture(TEXTURE, clamp(uv, edge, 1.0 - edge));
#if defined(TICKET_MAW) || defined(SIGNAL_CHIEF) || defined(COUNTESS) || defined(BLOOD_DUKE) || defined(TYPE_PICKER) || defined(FOUR_ARM) || defined(FINAL_PRESS)
	if (posing && movement > 0.0) {
		ink.rgb = articulated_ink(UV, ink.rgb);
	}
#endif
#if defined(BLOOD_DUKE) || defined(LAMP_KEEPER)
	if (framed) {
		// 只在實戰柔化畫框與舞台的交界，設定集保留原畫全幅。
		float border = min(min(UV.x, 1.0 - UV.x), min(UV.y, 1.0 - UV.y) * 0.50);
		ink.a *= smoothstep(0.0, 0.022, border);
	}
#endif
	COLOR = vec4(ink.rgb * light + glow, ink.a) * tint;
}
