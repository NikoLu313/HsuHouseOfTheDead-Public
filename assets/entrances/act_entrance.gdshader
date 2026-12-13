shader_type canvas_item;
render_mode unshaded;

uniform sampler2D panel_art : source_color, filter_linear, repeat_disable;
uniform bool sliding;
uniform bool ferry;
uniform bool round_hatch;
uniform float progress : hint_range(0.0, 1.0);

// Dimensions refer to the closed-door artwork, before camera or hinge motion.
float rounded_box(vec2 uv, vec2 center, vec2 half_size, float radius) {
	vec2 q = abs(uv - center) - half_size + radius;
	return length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - radius;
}

float aperture(vec2 uv) {
	if (sliding) {
		return rounded_box(uv, vec2(0.502, 0.481), vec2(0.420, 0.438), 0.025);
	}
	if (round_hatch) {
		return (length((uv - vec2(0.495, 0.472)) / vec2(0.270, 0.370)) - 1.0) * 0.27;
	}
	return rounded_box(uv, vec2(0.536, 0.505), vec2(0.216, 0.449), 0.012);
}

vec4 leaf_paint(vec2 uv) {
	float glass;
	if (sliding) {
		glass = rounded_box(vec2(abs(uv.x - 0.502), uv.y), vec2(0.20, 0.33), vec2(0.133, 0.182), 0.023);
	} else if (round_hatch) {
		glass = length((uv - vec2(0.503, 0.270)) * vec2(1.337, 1.0)) - 0.076;
		// Unlock the wheel before moving its supporting hatch.
		vec2 wheel = (uv - vec2(0.503, 0.551)) * vec2(1.337, 1.0);
		float angle = -1.2 * smoothstep(0.015, 0.27, progress) * (1.0 - smoothstep(0.126, 0.15, length(wheel)));
		uv = vec2(0.503, 0.551) + mat2(vec2(cos(angle), sin(angle)), vec2(-sin(angle), cos(angle))) * wheel / vec2(1.337, 1.0);
	} else {
		glass = rounded_box(uv, vec2(0.539, 0.296), vec2(0.150, 0.146), 0.012);
	}
	vec4 paint = texture(panel_art, uv);
	float pane = 1.0 - smoothstep(-0.003, 0.003, glass);
	vec3 tint = round_hatch ? vec3(0.12, 0.47, 0.66) : vec3(0.56, 0.70, 0.72);
	return mix(paint, vec4(tint, 0.18), pane);
}

vec4 open_door(vec2 uv, float opening) {
	vec2 source = uv;
	if (sliding) {
		float side = sign(uv.x - 0.502);
		source.x -= side * 0.424 * opening;
		if ((source.x - 0.502) * side < 0.0) {
			return vec4(0.0);
		}
	} else {
		// Invert the perspective projection of a leaf rotating away about its hinge.
		float hinge = round_hatch ? 0.765 : 0.320;
		float width = round_hatch ? -0.540 : 0.432;
		float pivot_y = round_hatch ? 0.472 : 0.505;
		float angle = opening * 1.566;
		float q = (uv.x - hinge) / width;
		float denominator = cos(angle) - q * 0.50 * sin(angle);
		if (denominator <= 0.0 || q < 0.0 || q > denominator) {
			return vec4(0.0);
		}
		float along_leaf = q / denominator;
		source.x = hinge + width * along_leaf;
		source.y = pivot_y + (uv.y - pivot_y) * (1.0 + 0.50 * along_leaf * sin(angle));
	}
	vec4 paint = leaf_paint(source);
	paint.a *= 1.0 - smoothstep(-0.002, 0.002, aperture(source));
	if (!sliding) {
		paint.rgb *= 1.0 - 0.28 * opening;
	}
	return paint;
}

void fragment() {
	float leave = smoothstep(0.73, 1.0, progress);
	float aspect = SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x;
	vec2 uv = (UV - 0.5) / mix(1.0, 1.45, leave);
	// Preserve the circular hatch and fill wider windows with the dark cabin sides.
	uv.x *= aspect / (sliding ? 1.55 : 1.337);
	uv += 0.5;
	vec2 cabin_uv = vec2(1.0 - abs(mod(uv.x, 2.0) - 1.0), uv.y);
	vec4 cabin = texture(panel_art, cabin_uv);
	float opening = smoothstep(round_hatch ? 0.24 : 0.09, 0.70, progress);
	float frame = smoothstep(-0.002, 0.002, aperture(uv));
	vec4 panel = mix(open_door(uv, opening), cabin, frame);
	panel.a *= 1.0 - leave;
	if (ferry) {
		// 船門兩扇從中央分開。銅閂先退入右側扣環，門框最後退出視野。
		vec2 p = UV;
		p.x = (p.x - 0.5) * aspect / 1.6 + 0.5;
		float gap = smoothstep(0.19, 0.86, progress) * 0.51;
		float side = p.x < 0.5 ? -1.0 : 1.0;
		p.x -= side * gap;
		vec4 door = texture(panel_art, clamp(p, vec2(0.0), vec2(1.0)));
		float pin = smoothstep(0.01, 0.18, progress);
		vec2 bolt = p - vec2(0.5 + 0.077 * pin, 0.564);
		if (abs(bolt.x) < 0.071 && abs(bolt.y) < 0.009) {
			door.rgb = mix(vec3(0.16,0.085,0.04), vec3(0.86,0.66,0.33), 1.0 - smoothstep(0.0, 0.012, abs(bolt.y + 0.003)));
		}
		float grain = fract(sin(dot(floor(p * vec2(1450.0,900.0)),vec2(12.9898,78.233))) * 43758.5453);
		door.rgb *= 0.9 + grain * 0.16 - 0.41 * length(UV - 0.5);
		door.a *= step(0.0,(p.x - 0.5) * side) * (1.0 - leave);
		panel = door;
	}
	COLOR = panel;
}
