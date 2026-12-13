// 以各自的 960 × 600 待機原畫定位。預警時收掉閒動，讓剪影先交代出手方向。
#if defined(WOLF_KING)
void pose(vec2 p, inout vec2 uv, inout vec3 glow, inout float light) {
	float t = clock_s * 2.45;
	float idle = movement * (1.0 - warning);
	float lift = sin(t) * idle;
	float crouch = 0.043 * warning - 0.014 * pulse;
	// 左爪釘住地面，右手抓住斷門；手臂與門框一起提起。
	float shoulder = oval(p, vec2(0.25, 0.425), vec2(0.242, 0.30));
	float gate = oval(p, vec2(0.88, 0.27), vec2(0.305, 0.47));
	uv.y += shoulder * (0.013 * lift - 0.6 * crouch);
	uv.y += gate * smoothstep(0.0, 0.11, p.y) * (0.016 * lift + 0.023 * warning - 0.008 * pulse);
	// 鏈端的擺幅隨長度增加，右鏈先動，左鏈略晚才跟上。
	float far_chain = soft_oval(p, vec2(0.927, 0.825), vec2(0.080, 0.362));
	float near_chain = soft_oval(p, vec2(0.77, 0.695), vec2(0.060, 0.245));
	float swing = idle * sin(t - 1.2) + 1.4 * warning;
	uv.x += smoothstep(0.46, 0.90, p.y) * (0.019 * far_chain * swing
			+ 0.024 * near_chain * (idle * sin(t - 1.8) - warning));
	// 鼻尖先壓低，嘴角露齒，咬下前停止吐息。
	float head = soft_oval(p, vec2(0.527, 0.46), vec2(0.228, 0.39));
	uv.y += head * (0.009 * sin(t - 0.54) * idle - crouch);
	uv.y -= soft_oval(uv, vec2(0.530, 0.718), vec2(0.076, 0.061))
			* (0.007 * idle * (1.0 + cos(t)) + 0.018 * warning);
	float side = step(0.523, uv.x);
	vec2 eye = vec2(mix(0.467, 0.580, side), 0.433);
	glow += vec3(1.0, 0.43, 0.08) * (0.08 * lift + 0.76 * warning + 0.25 * pulse)
			* spot(uv, eye, vec2(0.022, 0.025));
	if (idle > 0.0 && uv.y > 0.60 && uv.y < 0.85) {
		float age = fract(t / 6.283185 - 0.30);
		float vapor = smoothstep(0.0, 0.10, age) * (1.0 - smoothstep(0.18, 0.60, age));
		vec2 plume = vec2(abs(uv.x - 0.530), uv.y) - vec2(0.014, 0.624);
		plume -= age * vec2(0.164, 0.248);
		float fog = spot(plume, vec2(0.0), vec2(0.008, 0.014) + age * vec2(0.064, 0.082));
		fog += 0.42 * spot(plume, vec2(0.014, -0.011), vec2(0.008, 0.015) + age * 0.04);
		glow += vec3(0.36, 0.51, 0.61) * fog * vapor * idle * 0.55;
	}
}

#elif defined(COUNTESS) || defined(BLOOD_DUKE)
// 只合成描過輪廓的前景零件。圖層沿用原畫的像素座標，SVG 只存 y=100..250。
uniform sampler2D joint_map : filter_linear, repeat_disable;
// 直接綁定待機原畫，避免無視窗編譯器把內建 TEXTURE 當作自訂取樣器傳入函式。
uniform sampler2D art : source_color, filter_linear, repeat_disable;
const vec2 STANCE_SIZE = vec2(960.0, 600.0);

vec4 joint_weights(vec2 pixel) {
	vec3 rgb = texture(joint_map, (pixel - vec2(0.0, 100.0)) / vec2(960.0, 150.0)).rgb;
	// 紅、綠、藍、白依序代表四指。黑色的掌心、指縫和衣料不參與變換。
	float white = min(rgb.r, min(rgb.g, rgb.b));
	return vec4(rgb - white, white);
}

vec2 hinge_sample(vec2 pixel, vec2 joint, float angle) {
	float s = sin(angle);
	float c = cos(angle);
	vec2 d = pixel - joint;
	return joint + vec2(c*d.x + s*d.y, -s*d.x + c*d.y);
}

#if defined(COUNTESS)
// 從掌側到指尖，先反算近端指節，再反算末節。根部固定，戒指不被拉長。
vec2 finger_sample(vec2 pixel, vec2 joint, vec2 knuckle, float angle) {
	vec2 axis = normalize(knuckle - joint);
	float distance_px = dot(pixel - joint, axis);
	vec2 first = hinge_sample(pixel, joint, angle * smoothstep(0.0, 10.0, distance_px));
	float bend = smoothstep(-4.0, 6.0, dot(first - knuckle, axis));
	return hinge_sample(first, knuckle, 0.78 * angle * bend);
}

vec3 articulated_ink(vec2 uv, vec3 base) {
	vec2 p = uv * STANCE_SIZE;
	float edge = min(p.x, STANCE_SIZE.x - p.x);
	if (edge < 124.0 || edge > 278.0 || p.y < 105.0 || p.y > 246.0) {
		return base;
	}
	float right = step(480.0, p.x);
	float t = clock_s * 2.08 + right * 2.38;
	// 依序屈指，預警時收攏，完成一字時反向鬆開。
	vec4 wave = sin(vec4(t) - vec4(0.0, 0.61, 1.15, 1.72));
	vec4 angles = movement * (1.0 - 2.0 * right) * vec4(0.060, 0.055, 0.049, 0.052)
			* ((1.0 - warning) * wave + 1.33 * warning - 0.92 * pulse);
	vec2 a = finger_sample(p, mix(vec2(192,132), vec2(758,147), right),
			mix(vec2(232,133), vec2(717,154), right), angles.x);
	vec2 b = finger_sample(p, mix(vec2(194,153), vec2(759,165), right),
			mix(vec2(224,176), vec2(731,190), right), angles.y);
	vec2 c = finger_sample(p, mix(vec2(170,159), vec2(783,172), right),
			mix(vec2(195,198), vec2(762,207), right), angles.z);
	vec2 d = finger_sample(p, mix(vec2(151,174), vec2(803,179), right),
			mix(vec2(170,203), vec2(789,208), right), angles.w);

	vec4 rest = joint_weights(p);
	vec4 cover = vec4(joint_weights(a).r, joint_weights(b).g, joint_weights(c).b, joint_weights(d).a);
	if (dot(rest + cover, vec4(1.0)) == 0.0) {
		return base;
	}
	// 原位置露出的窄縫，從同一條垂直窗柱取色。其他背景像素逐一保留。
	float row = rest.r > 0.0 ? 110.5 : 237.5;
	vec3 behind = texture(art, vec2(p.x, row) / STANCE_SIZE).rgb;
	vec3 ink = mix(base, behind, min(1.0, dot(rest, vec4(1.0))));
	ink = mix(ink, texture(art, a / STANCE_SIZE).rgb, cover.r);
	ink = mix(ink, texture(art, b / STANCE_SIZE).rgb, cover.g);
	ink = mix(ink, texture(art, c / STANCE_SIZE).rgb, cover.b);
	return mix(ink, texture(art, d / STANCE_SIZE).rgb, cover.a);
}

void pose(vec2 p, inout vec2 uv, inout vec3 glow, inout float light) {
	float side = step(0.5, p.x);
	float sign_x = 1.0 - 2.0 * side;
	float t = clock_s * 1.95;
	float idle = movement * (1.0 - warning);
	vec2 jewel = mix(vec2(0.186, 0.209), vec2(0.803, 0.237), side);
	float gleam = max(0.0, sin(t + side * 2.3));
	float flash = idle * pow(gleam, 12.0) + movement * pulse;
	float facets = spot(p, jewel, vec2(0.002, 0.020)) + spot(p, jewel, vec2(0.012, 0.003));
	glow += vec3(1.0, 0.78, 0.43) * flash * facets;
	vec2 earring = mix(vec2(0.441, 0.300), vec2(0.558, 0.300), side);
	glow += vec3(0.60, 0.21, 0.11) * idle * pow(max(0.0, sin(t - 0.52)), 6.0)
			* spot(p, earring, vec2(0.003, 0.009));
	vec2 eye = vec2(mix(0.470, 0.530, side), 0.245);
	glow += vec3(0.92, 0.39, 0.065) * warning * spot(p, eye, vec2(0.010, 0.007));
	// 燭光逐句熄去，只改明暗，不搬動領口與餐桌。
	if (p.y > 0.51 && p.y < 0.69) {
		float distance_x = abs(p.x - 0.505);
		float flame = oval(p, vec2(0.505 - sign_x * 0.188, 0.607), vec2(0.060, 0.068));
		float wind = sin(clock_s * 6.8 + distance_x * 51.0 + side);
		float snuff = smoothstep(0.242, 0.249, distance_x + damage * 0.023 + warning * 0.038);
		light *= 1.0 - flame * snuff * 0.77;
		glow += vec3(0.14, 0.064, 0.012) * flame * idle * (1.0 - snuff) * (0.9 + 0.8 * wind);
	}
}
#else
vec3 articulated_ink(vec2 uv, vec3 base) {
	vec2 p = uv * STANCE_SIZE;
	// 暖色沿月海原有的紅色亮脈往上流動，暗部、雲和前景的取樣位置不動。
	if (p.y < 246.0) {
		float edge = min(p.x, STANCE_SIZE.x - p.x);
		float inner = 332.0 - 0.49 * p.y;
		float sky = smoothstep(102.0, 123.0, edge) * (1.0 - smoothstep(inner - 33.0, inner, edge))
				* (1.0 - smoothstep(203.0, 246.0, p.y));
		sky *= 1.0 - smoothstep(373.0, 380.0, length(p - vec2(479.0, 199.0)));
		float vein = smoothstep(0.68, 0.98, base.r) * smoothstep(0.40, 0.59, base.r - max(base.g, base.b));
		float phase = clock_s * 1.67 + p.y * 0.021 - edge * 0.013 + 0.65 * sin(p.x * 0.027 + p.y * 0.014);
		float wave = smoothstep(-0.88, 0.92, sin(phase));
		base += vec3(0.105, 0.255, 0.102) * movement * sky * vein * wave;
	}
	if (p.y < 101.0 || p.y > 178.0 || min(p.x, STANCE_SIZE.x - p.x) > 224.0) {
		return base;
	}
	float right = step(480.0, p.x);
	vec2 pivot = mix(vec2(93,151), vec2(855,151), right);
	float reach = (p.x - pivot.x) * (1.0 - 2.0 * right);
	float flap = sin(clock_s * 1.72 - right * 0.84);
	float angle = movement * (1.0 - 2.0 * right) * smoothstep(0.0, 28.0, reach)
			* (0.075 * (1.0 - warning) * flap - 0.145 * warning + 0.070 * pulse);
	vec2 from = hinge_sample(p, pivot, angle);
	float rest = joint_weights(p).r;
	float cover = joint_weights(from).r;
	// 只有金色翼尖離開原處時才補上月面，兩側耳根與髮際均取原圖。
	vec3 moon = texture(art, (p + vec2(mix(37.0, -37.0, right), -43.0)) / STANCE_SIZE).rgb;
	return mix(mix(base, moon, rest), texture(art, from / STANCE_SIZE).rgb, cover);
}

void pose(vec2 p, inout vec2 uv, inout vec3 glow, inout float light) {
	float side = step(0.5, p.x);
	float sign_x = 1.0 - 2.0 * side;
	float idle = movement * (1.0 - warning);
	float flap = sin(clock_s * 1.72 - side * 0.84) * idle;
	// 翼扣固定在原畫的轉軸。指針隨打字進度前進。
	vec2 hub = mix(vec2(0.072, 0.311), vec2(0.909, 0.314), side);
	float angle = sign_x * (progress * 4.71239 + 0.26 * flap + warning * 0.52);
	vec2 pointer = hub + vec2(0.020 * sin(angle), -0.032 * cos(angle));
	float hand = stroke(p, hub, pointer, 0.0019) + spot(p, hub, vec2(0.004, 0.006));
	glow += vec3(0.93, 0.62, 0.27) * hand * (0.75 + pulse);
	vec2 eye = vec2(mix(0.448, 0.547, side), 0.194);
	glow += vec3(0.87, 0.09, 0.027) * spot(p, eye, vec2(0.024, 0.013))
			* (0.17 * idle * (1.0 + cos(clock_s * 1.72)) + 0.70 * warning);
	// 胸針的亮邊沿上方切面掠過，再由下方折射出緋紅餘光。金框與衣領不位移。
	vec2 gem = p * STANCE_SIZE - vec2(493.0, 423.0);
	if (abs(gem.x) < 29.0 && abs(gem.y) < 38.0 && movement > 0.0) {
		float phase = mod(clock_s + 0.06, 3.35);
		float shine = smoothstep(0.66, 1.13, phase) * (1.0 - smoothstep(1.22, 1.78, phase));
		float sweep = (phase - 1.16) * 65.0;
		float face = 1.0 - smoothstep(0.87, 1.0, length(gem / vec2(20.0, 30.0)));
		float ray = spot(gem, vec2(sweep, -11.0), vec2(5.4, 13.0))
				+ 0.6 * spot(gem, vec2(-sweep - 3.0, 17.0), vec2(7.0, 8.0));
		float spark = spot(gem, vec2(-4.0, -15.0), vec2(1.3, 18.0))
				+ spot(gem, vec2(-4.0, -15.0), vec2(15.0, 1.2));
		float fire = 0.34 * shine + 0.49 * pulse + 0.39 * warning;
		glow += movement * (vec3(1.0, 0.10, 0.055) * fire * face
				+ vec3(1.0, 0.76, 0.48) * (shine * ray * face * 0.82
				+ spark * (pow(shine, 4.0) + 0.67 * pulse + 0.50 * warning)));
	}
}
#endif
#endif
