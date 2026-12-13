// 以 960 × 600 待機原畫定位。時鐘來自戰鬥或設定集，暫停時停在當前畫格。
#if defined(ANCHOR_CAPTAIN)
// 左右兩片露天處的原畫雨絲每下降 16 px 向左約 3.5 px。雨尾各自淡去，不挪動背景。
float captain_rain(vec2 px, float t) {
	float line = (px.x + 0.219 * px.y) / 10.5;
	float lane = floor(line);
	float seed = fract(lane * (0.1511 * lane + 0.41));
	float row = (px.y - t * (192.0 + 73.0 * seed)) / 66.0 + seed * 4.83;
	float shift = fract(seed * 6.21 + floor(row) * 0.618);
	float dx = (fract(line) - 0.16 - 0.68 * shift) * 10.5;
	float tail = 47.0 - fract(row) * 66.0;
	float streak = (1.0 - smoothstep(0.12, 1.22, abs(dx))) * smoothstep(-1.0, 1.8, tail);
	return streak * (1.0 - smoothstep(0.0, 15.0 + 18.0 * shift, tail)) * (0.65 + 0.35 * seed);
}

// 水先聚在原圖的滴尖，離開後受重力加速；亮緣和陰影隨著水珠一起落下。
void captain_drop(vec2 d, float age, float distance_px, inout vec3 glow, inout float light) {
	float bead = smoothstep(0.0, 0.56, age);
	float fall = max(0.0, (age - 0.56) / 0.44);
	float amount = movement * bead * (1.0 - smoothstep(0.92, 1.0, age));
	d -= vec2(-5.0 * fall, 4.0 * bead + distance_px * fall * fall);
	d.x += 0.027 * d.y;
	vec2 q = d / vec2(1.6 + 1.4 * bead - fall, 3.0 + 2.0 * bead + 9.0 * fall);
	float r2 = dot(q, q);
	float wet = amount * (1.0 - smoothstep(0.57, 1.40, r2));
	float rim = smoothstep(0.20, 0.75, r2);
	float glint = spot(q, vec2(-0.32, -0.30), vec2(0.32, 0.51));
	light *= 1.0 - 0.60 * wet;
	glow += wet * vec3(0.51, 0.88, 0.98) * (0.16 + rim * 0.49 + glint);
}

void pose(vec2 p, inout vec2 uv, inout vec3 glow, inout float light) {
	if (movement <= 0.0) {
		return;
	}
	vec2 px = p * vec2(960.0, 600.0);
	float t = clock_s;
	// 在帽沿、桅杆和肩章之前收住；簡化模式只減淡雨絲。
	if (px.y < 108.0 && ((px.x > 62.0 && px.x < 218.0) || (px.x > 692.0 && px.x < 857.0))) {
		vec3 gap = px.x < 218.0 ? vec3(62.0, 218.0, 108.0) : vec3(692.0, 857.0, 67.0);
		float sky = smoothstep(0.0, 16.0, min(min(px.x - gap.x, gap.y - px.x), gap.z - px.y));
		glow += vec3(0.15, 0.25, 0.34) * movement * sky * captain_rain(px, t);
	}
	// 眼窩保持不動。預警時收束眼神，冷光沿著既有的錨臂銅環聚亮。
	if (px.y > 105.0 && px.y < 145.0 && abs(px.x - 480.0) < 65.0) {
		vec2 eye = vec2(px.x < 480.0 ? 448.0 : 512.0, 125.0);
		float glance = 3.1 * sin(1.78 * t - 1.1) * (1.0 - warning);
		float focus = 0.15 + 0.12 * sin(3.3 * t + 0.6) + 0.59 * warning + 0.28 * pulse;
		float haze = spot(px, eye, vec2(14.0, 6.2));
		float spark = spot(px, eye + vec2(glance, 0.0), vec2(2.3, 3.3));
		glow += movement * (vec3(0.06, 0.91, 0.86) * haze * focus + vec3(0.81, 1.0, 0.98) * spark * 0.73);
	}
	if (px.x > 700.0 && px.x < 880.0 && px.y > 185.0 && px.y < 289.0) {
		float dx = px.x - 813.0;
		float rim = px.y - (211.0 + 0.005 * dx * dx);
		float arc = smoothstep(704.0, 731.0, px.x) * (1.0 - smoothstep(844.0, 877.0, px.x));
		float center = mix(786.0 + 74.0 * sin(1.83 * t - 1.35), 800.0, warning);
		float sheen = spot(vec2(px.x - center, rim), vec2(23.0, 5.2), vec2(26.0, 8.0));
		float edge = spot(vec2(px.x - center, rim), vec2(0.0), vec2(12.0, 2.2));
		float charge = (0.48 * pulse + 0.60 * warning) * exp(-rim * rim / 115.0);
		glow += vec3(0.38, 0.83, 0.97) * movement * arc * (0.42 * sheen + 0.83 * edge + charge);
	}
	// 近處袖箍、鬍梢、指尖各自滴水，不移動手指或衣料的取樣座標。
	if (px.y > 338.0) {
		if (abs(px.x - 678.0) < 10.0 && px.y < 545.0) {
			captain_drop(px - vec2(680.0, 349.0), fract(t * 0.80 + 0.11), 166.0, glow, light);
		} else if (abs(px.x - 489.0) < 10.0 && px.y > 367.0 && px.y < 501.0) {
			captain_drop(px - vec2(492.0, 379.0), fract(t * 0.94 + 0.50), 97.0, glow, light);
		} else if (abs(px.x - 223.0) < 10.0 && px.y > 496.0) {
			captain_drop(px - vec2(225.0, 506.0), fract(t * 0.69 + 0.83), 102.0, glow, light);
		}
	}
	// 碼頭的暖燈和水面反光共用火光節奏，遠近亮紋錯開。
	if (px.x < 143.0 && px.y < 318.0) {
		float flame = 0.50 + 0.32 * sin(t * 3.9) + 0.18 * sin(t * 9.1);
		float lanterns = spot(px, vec2(108.0, 175.0), vec2(13.0, 14.0))
				+ spot(px, vec2(19.0, 107.0), vec2(21.0, 25.0));
		float water = oval(px, vec2(35.0, 287.0), vec2(31.0, 30.0));
		float ripple = smoothstep(0.30, 0.99, sin(0.71 * px.y + 0.12 * px.x - 4.6 * t));
		glow += vec3(1.0, 0.55, 0.16) * movement
				* (lanterns * 0.46 * flame + water * ripple * (0.12 + 0.24 * flame));
	}
}

#elif defined(TIDE_DIVA)
// 空心氣泡的弧形高光留在左上緣。氣泡上浮時擴大，到冠飾前消散。
float sea_bubble(vec2 p, vec2 origin, float age, float radius) {
	vec2 center = origin + vec2(0.025 * sin(age * 8.5 + origin.x * 26.0), -0.56 * age);
	vec2 q = (p - center) * vec2(1.6, 1.0) / (radius * (0.74 + age));
	float rim = 1.0 - smoothstep(0.04, 0.22, abs(length(q) - 1.0));
	float gleam = spot(q, vec2(-0.48, -0.56), vec2(0.29, 0.19));
	return (rim * (0.25 - 0.15 * q.y) + gleam) * smoothstep(0.0, 0.12, age)
			* (1.0 - smoothstep(0.81, 1.0, age));
}

void pose(vec2 p, inout vec2 uv, inout vec3 glow, inout float light) {
	float side = step(0.5, p.x);
	float sign_x = 1.0 - 2.0 * side;
	float t = clock_s * 1.83;
	float idle = movement * (1.0 - warning);
	// 手心捧潮，抬掌後才帶動觸鬚。雙手往中央收攏時留出臉部。
	float wave = sin(t + side * 1.43) * idle;
	float palm = soft_oval(p, vec2(0.487 - sign_x * 0.26, 0.802), vec2(0.211, 0.371));
	uv.x -= sign_x * palm * (0.018 * wave + 0.047 * warning - 0.016 * pulse);
	uv.y += palm * smoothstep(0.0, 0.18, 1.0 - p.y)
			* (0.026 * wave + 0.044 * warning - 0.024 * pulse);
	float outer = smoothstep(0.097, 0.331, abs(p.x - 0.524));
	float tendrils = outer * (1.0 - palm) * soft_oval(p, vec2(0.5, 0.378), vec2(0.798, 0.27));
	uv.y += tendrils * (0.023 * idle * sin(t * 1.82 + 16.0 * p.x) + 0.024 * warning);
	uv.x += tendrils * idle * 0.012 * cos(t * 1.35 + 12.0 * p.y)
			* smoothstep(0.0, 0.06, min(p.x, 1.0 - p.x));
	// 張口吸氣，耳墜向外飄；收聲時寶石閃一下。
	float inhale = 0.5 + 0.5 * sin(1.37 * t);
	uv.y -= spot(p, vec2(0.527, 0.526), vec2(0.032, 0.020))
			* (0.007 * idle * inhale + 0.012 * warning);
	uv.x += spot(p, vec2(0.526 - sign_x * 0.099, 0.493), vec2(0.017, 0.044))
			* sign_x * (0.007 * wave + 0.009 * warning);
	glow += vec3(0.24, 0.80, 0.98) * (pulse * 0.73 + 0.35 * warning + idle * inhale * 0.20)
			* spot(uv, vec2(0.529, 0.117), vec2(0.032, 0.045));
	if (idle > 0.0 && abs(p.x - 0.50) < 0.25) {
		float age = clock_s * 0.33 + side * 0.46;
		vec2 source = vec2(0.50 - sign_x * 0.175, 0.735);
		float bubbles = sea_bubble(p, source, fract(age), 0.013);
		bubbles += sea_bubble(p, source + vec2(sign_x * 0.029, -0.023), fract(age + 0.19), 0.007);
		glow += vec3(0.44, 0.94, 1.0) * bubbles * idle;
	}
}

#elif defined(LAMP_KEEPER)
// 油衣裡的眼睛分別追視，再從外向內眨眼。保留最小的幾顆眼睛不動。
void coat_eye(vec2 p, vec2 center, float delay, float idle, inout vec2 uv, inout float light) {
	vec2 q = (p - center) / vec2(0.024, 0.033);
	if (dot(q, q) < 1.0) {
		float t = clock_s - delay;
		float gaze = smoothstep(-0.59, 0.59, sin(t * 1.36)) * 2.0 - 1.0;
		float blink = 1.0 - smoothstep(0.0, 0.165, abs(mod(t, 4.62) - 2.17));
		float eye = 1.0 - smoothstep(0.41, 1.0, dot(q, q));
		uv.x -= 0.005 * idle * gaze * eye;
		float lid = smoothstep(0.80 - 0.92 * blink, 0.94 - 0.92 * blink, abs(q.y));
		light *= 1.0 - lid * eye * blink * idle * 0.96;
	}
}

// 塔燈位於右上角。只在舊光束覆蓋的水域補回海色，讓新光錐從原燈口掃過。
void beacon_sweep(vec2 px, inout vec3 glow, inout float light) {
	float dx = 904.0 - px.x;
	float end_y = 58.0 + 0.281 * dx;
	float sea = smoothstep(616.0, 678.0, px.x) * smoothstep(0.0, 4.0, dx)
			* (1.0 - smoothstep(104.0, 116.0, px.y));
	// 兩顆原畫氣泡留在光束前方。最右側燈塔和下方礁石不參與合成。
	sea *= 1.0 - oval(px, vec2(653.0, 67.0), vec2(12.0, 12.0));
	sea *= 1.0 - oval(px, vec2(720.0, 108.0), vec2(9.0, 9.0));
	float painted = sea * smoothstep(37.0, 42.0, px.y) * (1.0 - smoothstep(end_y, end_y + 6.0, px.y));
	vec3 water = vec3(0.016, 0.234, 0.318) + vec3(0.33, 0.145, 0.004)
			* spot(px, vec2(913.0, 51.0), vec2(53.0, 39.0));
	light *= 1.0 - painted;
	glow += painted * water;
	float slope = 0.116 + 0.197 * movement * (1.0 - warning) * sin(1.47 * clock_s - 0.91);
	float radius = 5.6 + 0.119 * dx;
	float across = abs(px.y - 51.0 - dx * slope) / radius;
	float cone = 1.0 - smoothstep(0.69, 1.07, across);
	float falloff = 1.0 - smoothstep(0.0, 305.0, dx);
	float beam = sea * cone * falloff * falloff * (0.81 + 0.27 * warning);
	light *= 1.0 - 0.40 * beam;
	glow += vec3(1.0, 0.71, 0.12) * beam
			+ vec3(0.04, 0.19, 0.33) * beam * (1.0 - smoothstep(0.0, 57.0, dx));
}

void pose(vec2 p, inout vec2 uv, inout vec3 glow, inout float light) {
	if (movement <= 0.0) {
		return;
	}
	vec2 px = p * vec2(960.0, 600.0);
	if (px.x > 616.0 && px.x < 904.0 && px.y < 116.0) {
		beacon_sweep(px, glow, light);
	} else if (px.x > 122.0 && px.x < 248.0 && px.y > 269.0 && px.y < 341.0) {
		// 眼白內側才允許取樣偏移。眼瞼、銅框和握把維持原位，完成一字時收瞳。
		vec2 q = px - vec2(185.0, 305.0);
		float eye = (1.0 - smoothstep(39.0, 62.0, abs(q.x)))
				* (1.0 - smoothstep(21.0, 35.0, abs(q.y) + 0.0034 * q.x * q.x));
		float look = 2.0 * smoothstep(-0.58, 0.58, sin(1.73 * clock_s - 1.01)) - 1.0;
		vec2 gaze = vec2(9.0 * look, 1.7 * sin(2.21 * clock_s)) * (1.0 - warning);
		vec2 local = q - gaze * movement;
		float pupil = spot(local, vec2(0.0), vec2(17.0, 26.0));
		vec2 focus = vec2(local.x * pupil * (0.38 * pulse + 0.25 * warning), 0.0);
		uv += (focus - gaze) * movement * eye / vec2(960.0, 600.0);
		float iris = 1.0 - smoothstep(27.0, 36.0, length(local));
		glow += vec3(0.51, 0.95, 0.27) * movement * eye * (iris - pupil * iris)
				* (0.46 * warning + 0.20 * pulse);
	} else if (px.y > 326.0 && px.y < 435.0 && px.x > 327.0 && px.x < 695.0) {
		float idle = movement * (1.0 - warning);
		coat_eye(p, vec2(0.365, 0.577), 0.21, idle, uv, light);
		coat_eye(p, vec2(0.397, 0.664), 0.46, idle, uv, light);
		coat_eye(p, vec2(0.699, 0.621), 0.71, idle, uv, light);
		coat_eye(p, vec2(0.656, 0.691), 0.92, idle, uv, light);
	}
}
#endif
