// 960 × 600 待機原畫。各零件只在各自的輪廓內送字、壓印，手、夾具與字架固定。
#if defined(TYPE_PICKER) || defined(FOUR_ARM) || defined(FINAL_PRESS)
const vec2 PRESS_SIZE = vec2(960.0, 600.0);

// 同一塊金屬全程共用位移向量。原畫上露出的細縫只補一次陰影，
// 即使回到原點，原輪廓與新輪廓重疊的地方也只會有一份邊線。
uniform sampler2D art : source_color, filter_linear, repeat_disable;
uniform sampler2D joint_map : filter_linear, repeat_disable;
vec3 press_layer(vec3 base, vec2 from_px, float old_edge, float new_edge, vec3 behind) {
	float rest = smoothstep(-0.55, 0.55, old_edge);
	float cover = smoothstep(-0.55, 0.55, new_edge);
	vec3 metal = texture(art, from_px / PRESS_SIZE).rgb;
	return mix(base, metal, cover) + (behind - base) * max(rest - cover, 0.0);
}

// 把反光限制在原畫的直線零件上。沿線以像素計算，兩端止於接頭之前。
float press_strip(vec2 q, vec2 a, vec2 b, float half_width) {
	vec2 axis = normalize(b - a);
	vec2 d = q - a;
	float along = dot(d, axis);
	float across = abs(dot(d, vec2(-axis.y, axis.x)));
	float ends = smoothstep(0.0, 3.0, min(along, length(b - a) - along));
	return ends * (1.0 - smoothstep(half_width * 0.48, half_width, across));
}
#endif

#if defined(TYPE_PICKER) || defined(FOUR_ARM)
// 遮罩多留兩像素，沿原圖紙色取出毛邊；繩頭、深藍窗底與紅柱不取色。
float flag_fiber(vec3 ink) {
	return smoothstep(0.035, 0.125, ink.r - ink.b) * smoothstep(-0.005, 0.085, ink.g - 0.34 * ink.r);
}

// 紙旗按原畫輪廓分色。短繫帶不在遮罩內，風從紙根傳到紙尾。
vec3 flag_layer(vec2 q, vec3 channel, float hang, float phase, float speed) {
	float t = clock_s * speed + phase - 0.84 * hang;
	float swing = sin(t) + 0.19 * sin(1.83 * t + phase);
	float tip = movement * hang * hang * (2.0 - hang);
	float dx = 3.8 * tip * swing;
	vec2 src = q + vec2(-dx, tip * (0.22 * swing * swing + 0.30 * sin(2.0 * t)));
	float opacity = dot(texture(joint_map, src / vec2(960.0, 160.0)).rgb, channel);
	return vec3(src, opacity);
}

vec3 press_flags(vec2 q, vec3 base) {
	float anchor;
	float span;
	float phase;
	vec2 window_px;
#if defined(TYPE_PICKER)
	if (q.x < 40.0) {
		anchor = 35.0 + 0.54 * q.x;
		span = 65.0;
		phase = 1.15;
		window_px = vec2(min(q.x, 15.0), 125.0 + 0.28 * (q.y - 105.0));
	} else if (q.x > 68.0 && q.x < 137.0) {
		anchor = 32.0 + 0.57 * q.x;
		span = 54.0;
		phase = -0.25;
		window_px = vec2(q.x, 150.0 + 0.38 * (q.x - 100.0));
	} else if (q.x > 813.0 && q.x < 930.0) {
		anchor = 47.0 - 0.54 * (q.x - 824.0);
		span = 55.0;
		phase = 0.38;
		window_px = vec2(q.x, 114.0 - 0.49 * (q.x - 830.0));
	} else {
		return base;
	}
#else
	if (q.x < 59.0) {
		anchor = 40.0 + 0.56 * q.x;
		span = 75.0;
		phase = 0.4;
		window_px = vec2(q.x, 142.0);
	} else if (q.x > 75.0 && q.x < 127.0) {
		anchor = -19.0 + 0.52 * (q.x - 85.0);
		span = 53.0;
		phase = 1.0;
		window_px = vec2(q.x, 66.0);
	} else if (q.x > 861.0) {
		anchor = max(-22.0, 17.0 - 0.62 * (q.x - 870.0));
		span = 69.0;
		phase = -0.76;
		window_px = vec2(q.x, 86.0);
	} else {
		return base;
	}
#endif
	float hang = clamp((q.y - anchor - 3.0) / (span - 3.0), 0.0, 1.0);
	if (hang <= 0.0) {
		return base;
	}
	vec3 fixed_mask = texture(joint_map, q / vec2(960.0, 160.0)).rgb;
	vec3 a = flag_layer(q, vec3(1.0, 0.0, 0.0), hang, phase, 2.33);
	vec3 b = flag_layer(q, vec3(0.0, 1.0, 0.0), hang, phase - 0.81, 2.16);
	vec3 c = flag_layer(q, vec3(0.0, 0.0, 1.0), hang, phase - 1.57, 2.53);
	vec3 sheet = a.z > b.z ? a : b;
	sheet = c.z > sheet.z ? c : sheet;
	float rest = max(fixed_mask.r, max(fixed_mask.g, fixed_mask.b));
	if (rest + sheet.z <= 0.0) {
		return base;
	}
	// 只在紙尾讓出的狹縫補上同一扇窗的底色，窗框、繩及掛鉤維持原位。
	vec3 gap = texture(art, window_px / PRESS_SIZE).rgb;
	vec3 paper = texture(art, sheet.xy / PRESS_SIZE).rgb;
	float cover = sheet.z * flag_fiber(paper);
	return mix(base, paper, cover) + (gap - base) * max(rest * flag_fiber(base) - cover, 0.0);
}
#endif

#if defined(TYPE_PICKER)
// 抬起鉛字稍停再落回拇指，字面、兩側倒角與字身一起升降。
float slug_lift() {
	float phase = fract(clock_s / 2.95);
	float lift = smoothstep(0.075, 0.375, phase) - smoothstep(0.465, 0.94, phase);
	return movement * mix(3.75 * mix(lift, 1.0, warning), 4.0, pulse);
}

float slug_base(float x) {
	return min(308.9 - 0.14 * (x - 388.0), 305.0 + 0.25 * (x - 372.0));
}

float slug_edge(vec2 q) {
	float top = max(250.7 + 0.18 * abs(q.x - 397.0), 258.0 - 0.30 * (q.x - 373.0));
	float right = 416.8 - 0.014 * (q.y - 255.0);
	return min(min(q.x - 372.3, right - q.x), min(q.y - top, slug_base(q.x) - q.y));
}

float finger_clearance(vec2 q) {
	float tip = max(q.x - 391.0, 0.0);
	return max(q.y - 258.2 + 0.34 * (q.x - 373.0) + 0.075 * tip * tip, q.x - 398.0);
}

vec3 articulated_ink(vec2 p, vec3 base) {
	vec2 q = p * PRESS_SIZE;
	if (q.y < 156.0) {
		return press_flags(q, base);
	}
	if (q.x < 371.0 || q.x > 418.0 || q.y < 245.0 || q.y > 310.0) {
		return base;
	}
	vec2 src = q + vec2(0.0, slug_lift());
	// 食指在鉛字前面。抬起後左下露出拇指，右下只露出鏡框前的暗縫。
	float fingers = finger_clearance(q);
	float bottom = slug_base(q.x);
	vec3 thumb = texture(art, vec2(q.x, bottom + 1.8) / PRESS_SIZE).rgb;
	vec3 gap = mix(thumb, texture(art, vec2(415.6, 298.0) / PRESS_SIZE).rgb,
			smoothstep(394.0, 399.0, q.x));
	gap *= mix(0.46, 0.92, smoothstep(0.0, 4.0, src.y - bottom));
	return press_layer(base, src, min(slug_edge(q), fingers), min(slug_edge(src), fingers), gap);
}

void pose(vec2 p, inout vec2 uv, inout vec3 glow, inout float light) {
	vec2 q = p * PRESS_SIZE;
	if (movement <= 0.0 || q.x < 390.0 || q.x > 557.0 || q.y < 250.0 || q.y > 322.0) {
		return;
	}

	// 兩片鏡內各映出一扇斜窗。倒數末段收光，窗格漸漸轉為爐火的紅色。
	float side = step(488.0, q.x);
	vec2 lens = q - vec2(mix(444.0, 533.0, side), 302.0);
	float glass = 1.0 - smoothstep(0.82, 1.0, length(lens / vec2(22.0, 17.5)));
	float pan = sin(clock_s * 1.93 - 1.05 + 0.22 * side);
	float offset = lens.x + lens.y * 0.58 - 15.0 * pan * (1.0 - warning);
	float pane = 1.0 - smoothstep(1.7, 8.5, abs(offset));
	pane += 0.62 * (1.0 - smoothstep(0.6, 2.3, abs(offset - 9.0)));
	vec3 reflection = mix(vec3(1.0, 0.74, 0.36), vec3(1.0, 0.30, 0.06), warning);
	glow += reflection * glass * movement * (0.39 * pane + 0.19 * warning + 0.13 * pulse);

	// 指尖捏住的鉛字面反射一道暖光，打完一字時，側邊的金屬切面一起亮起。
	float visible = smoothstep(0.0, 1.0, finger_clearance(q));
	q.y += slug_lift();
	float face = press_strip(q, vec2(401.0, 256.0), vec2(402.0, 303.0), 9.0);
	float bevel = press_strip(q, vec2(392.0, 257.0), vec2(393.0, 304.0), 1.8);
	float line = 1.0 - smoothstep(1.0, 7.0, abs(q.y - 279.0 + (q.x - 402.0) * 0.65 + 17.0 * pan));
	glow += vec3(1.0, 0.67, 0.24) * movement * visible * (0.22 * line * face + (0.13 * face + 0.8 * bevel) * pulse);
}

#elif defined(FOUR_ARM)
// 下方兩座銅臂各有一列鉛字，沿著原畫中朝畫外下傾的導軌送出。
// 以距外緣的像素作座標，兩側同用斜面和字腳，最上方的尖角分別定位。
float feed_edge(vec2 q, float side) {
	float top = 391.6 - 0.215 * q.x;
	float bevel = 378.1 + 0.96 * (q.x - mix(62.0, 61.0, side));
	float heel = 439.9 - 0.215 * q.x;
	float back = 87.0 - 0.14 * (q.y - 401.0);
	return min(min(q.y - top, q.y - bevel), min(heel - q.y, back - q.x));
}

vec3 articulated_ink(vec2 p, vec3 base) {
	vec2 q = p * PRESS_SIZE;
	if (q.y < 150.0) {
		return press_flags(q, base);
	}
	float side = step(480.0, q.x);
	q.x = min(q.x, PRESS_SIZE.x - q.x);
	if (q.x > 89.0 || q.y < 376.0 || q.y > 442.0) {
		return base;
	}
	float done = mix(left_done, right_done, side);
	float phase = fract(clock_s / 2.56 + side * 0.5);
	float feed = smoothstep(0.05, 0.43, phase) * (1.0 - smoothstep(0.57, 0.89, phase));
	float travel = movement * (1.0 - done) * mix(mix(5.5 * feed, 5.5, warning), 6.0, pulse);
	vec2 src = q + vec2(1.0, -0.215) * travel;
	float rest = feed_edge(q, side);
	float moved = feed_edge(src, side);
	// 鉛字離開處只露出後方的暗導槽，不讓固定的螺帽或下方夾具跟著走。
	vec2 groove = vec2(q.x + 7.0, q.y - 1.5);
	groove.x = mix(groove.x, PRESS_SIZE.x - groove.x, side);
	src.x = mix(src.x, PRESS_SIZE.x - src.x, side);
	vec3 gap = texture(art, groove / PRESS_SIZE).rgb * vec3(0.38, 0.34, 0.31);
	return press_layer(base, src, rest, moved, gap);
}

void pose(vec2 p, inout vec2 uv, inout vec3 glow, inout float light) {
	vec2 q = p * PRESS_SIZE;
	if (movement <= 0.0 || q.y < 181.0 || q.y > 540.0) {
		return;
	}
	float side = step(480.0, q.x);
	float done = mix(left_done, right_done, side);
	float active_arm = 1.0 - done;
	q.x = min(q.x, PRESS_SIZE.x - q.x);
	if (q.x > 250.0 || q.x < 90.0) {
		return;
	}

	// 左右字盤透視不同，沿露出的第二排字面依次反光，避開上緣的食指。
	vec2 tray_a = mix(vec2(159.0, 198.0), vec2(139.0, 195.0), side);
	vec2 tray_b = mix(vec2(248.0, 228.0), vec2(235.0, 232.0), side);
	float types = press_strip(q, tray_a, tray_b, 7.5);
	float along = (q.x - tray_a.x) / (tray_b.x - tray_a.x);
	float beat = clock_s * 2.46 - 1.32 + side * 3.141593;
	float head = 0.5 + 0.39 * sin(beat);
	float band = 1.0 - smoothstep(0.045, 0.25, abs(along - head));
	float letter = 1.0 - smoothstep(0.04, 0.19, abs(along - progress));
	float gold = 0.43 * band + 0.31 * warning + 0.54 * letter * pulse;

	// 活塞與下連桿的光帶落後字盤半拍。已完成的一側熄火，留一道冷色反光。
	float piston = press_strip(q, vec2(118.0, 416.0), vec2(211.0, 392.0), 12.0);
	float link = press_strip(q, vec2(131.0, 488.0), vec2(221.0, 526.0), 12.0);
	float sweep = 1.0 - smoothstep(3.0, 24.0, abs(q.x - 167.0 - 39.0 * sin(beat - 0.78)));
	float return_sweep = 1.0 - smoothstep(3.0, 24.0, abs(q.x - 176.0 + 38.0 * sin(beat - 1.56)));
	float brass = piston * sweep + link * return_sweep;
	float metal = piston + link;
	vec3 hot = mix(vec3(1.0, 0.76, 0.39), vec3(1.0, 0.35, 0.10), warning);
	glow += hot * movement * active_arm * (types * gold + 0.42 * brass + metal * (0.12 * warning + 0.19 * pulse));
	light -= movement * done * (0.49 * types + 0.32 * metal);
	glow += vec3(0.02, 0.24, 0.19) * movement * done * types;
}

#elif defined(FINAL_PRESS)
// 輪框投影成斜橢圓，輪輻交點在橢圓中心右下。把橢圓化為單位圓，
// 再將投影的軸心移到圓心，才在同一平面轉動輪框及輪輻。
vec2 wheel_perspective(vec2 p, vec2 axle) {
	float k = sqrt(1.0 - dot(axle, axle));
	float z = dot(axle, p);
	return (k * p + axle * (z / (1.0 + k) - 1.0)) / (1.0 - z);
}

vec2 wheel_source(vec2 q, float angle) {
	vec2 center = vec2(871.8, 142.0);
	vec2 d = q - center;
	vec2 axle = vec2(0.170, 0.032);
	vec2 disc = wheel_perspective(vec2(d.x - 0.115 * d.y, d.y) / vec2(128.8, 156.3), axle);
	float sa = sin(angle);
	float ca = cos(angle);
	vec2 rotated = vec2(ca * disc.x + sa * disc.y, -sa * disc.x + ca * disc.y);
	vec2 back = wheel_perspective(rotated, -axle) * vec2(128.8, 156.3);
	return center + vec2(back.x + 0.115 * back.y, back.y);
}

vec3 wheel_map(vec2 q) {
	return texture(joint_map, (q - vec2(700.0, 0.0)) / vec2(260.0, 290.0)).rgb;
}

vec3 flywheel(vec2 q, vec3 base) {
	vec3 rest = wheel_map(q);
	if (rest.g >= 1.0) {
		return base;
	}
	// 與壓板同週期，前方軸套及黃銅連桿以綠色遮罩擋住飛輪。
	float cycle = clock_s * 2.85;
	float angle = movement * mix(0.077 * sin(cycle - 1.38), 0.077, warning);
	vec2 src = wheel_source(q, angle);
	vec3 moved = wheel_map(src);
	float visible = (1.0 - rest.g) * (1.0 - moved.g) * smoothstep(0.0, 3.0, min(src.y, 960.0 - src.x));
	vec3 iron = texture(art, src / PRESS_SIZE).rgb;
	// 輪框的外輪廓固定，只有切向的鑄紋和鉚釘通過原位置。
	float rim = max(rest.b, moved.b);
	float cover = mix(moved.r, min(rest.b, moved.b), rim);
	float exposed = (1.0 - rim) * max(rest.r - moved.r, 0.0);
	vec3 result = mix(base, iron, cover);
	if (exposed > 0.0) {
		// 從輪輻後方固定位置取窗底暗色，不把旁邊亮色的窗格複製進窄縫。
		vec2 behind = wheel_source(q, sign(angle) * 0.112);
		vec3 mask = wheel_map(behind);
		vec3 gap = min(texture(art, behind / PRESS_SIZE).rgb, vec3(0.12, 0.18, 0.20));
		gap = mix(gap, vec3(0.063, 0.088, 0.101), max(mask.r, mask.g));
		result += (gap - base) * exposed;
	}
	return mix(base, result, visible);
}

// 左壓具的紅色壓印面只在上方黃銅夾具及下方字模之間的窄縫內運動。
// 進入壓印點時短暫停留，回程比下壓略慢。原畫中最窄處約有六像素空隙。
float platen_top(float x) {
	return max(360.0 - 0.324 * x, 288.0 + 1.16 * (x - 222.0));
}

vec3 articulated_ink(vec2 p, vec3 base) {
	vec2 q = p * PRESS_SIZE;
	if (q.x > 728.0 && q.y < 285.0) {
		return flywheel(q, base);
	}
	if (q.x > 273.0 || q.y < 286.0 || q.y > 432.0) {
		return base;
	}
	float top = platen_top(q.x);
	float bottom = 425.0 - 0.305 * q.x;
	float edge = min(q.y - top, bottom - q.y);
	float phase = fract(clock_s * 2.85 / 6.283185);
	float stroke_px = smoothstep(0.16, 0.49, phase) * (1.0 - smoothstep(0.59, 0.99, phase));
	float travel = movement * mix(4.8 * stroke_px, 5.4, warning) * (1.0 - pulse);
	vec2 src = q - vec2(0.0, travel);
	float moved = min(src.y - top, bottom - src.y);
	// 壓板降下露出的上沿是夾具內槽，底下的黃銅字模不參與位移。
	vec3 gap = texture(art, vec2(q.x, top + 1.5) / PRESS_SIZE).rgb * 0.34;
	return press_layer(base, src, edge, moved, gap);
}

void pose(vec2 p, inout vec2 uv, inout vec3 glow, inout float light) {
	if (movement <= 0.0) {
		return;
	}
	vec2 q = p * PRESS_SIZE;
	float cycle = clock_s * 2.85;
	float drive = sin(cycle) * (1.0 - warning);
	if (q.y > 170.0 && q.y < 237.0 && q.x > 398.0 && q.x < 608.0) {
		// 操縱室兩盞吊燈照亮各自的燈罩，預警時由明滅轉為長亮。
		float side = step(503.0, q.x);
		vec2 lamp = q - vec2(mix(424.0, 582.0, side), 205.0);
		float shade = 1.0 - smoothstep(0.50, 1.0, length(lamp / vec2(21.0, 28.0)));
		float flame = 0.50 + 0.35 * cos(cycle) + 0.11 * sin(clock_s * 7.8 + side) + 0.04 * sin(clock_s * 13.4);
		float power = mix(flame, 1.0, warning);
		// 警示時黃燈轉朱紅，與待機火光最亮的一刻仍能區分。
		light -= movement * shade * (0.30 * (1.0 - power) + 0.43 * warning);
		vec3 heat = mix(vec3(1.0, 0.53, 0.11), vec3(1.6, 0.11, 0.025), warning);
		glow += heat * movement * shade * (0.38 * power + 0.20 * pulse);
	} else if (q.x < 300.0 && q.y > 240.0 && q.y < 365.0) {
		// 壓板上緣的黃銅嵌條跟隨機器的節拍掠過高光。
		float plate = press_strip(q, vec2(5.0, 342.0), vec2(220.0, 274.0), 12.0);
		float gleam = 1.0 - smoothstep(3.0, 35.0, abs(q.x - 113.0 - 86.0 * drive));
		glow += vec3(1.0, 0.69, 0.29) * movement * plate * (0.37 * gleam + 0.23 * pulse);
	} else if (q.x > 780.0 && q.y < 240.0) {
		// 飛輪前的斜桿在兩軸之間反光，軸心、輪輻和後方窗框始終固定。
		float rod = press_strip(q, vec2(842.0, 201.0), vec2(907.0, 143.0), 10.0);
		float gleam = 1.0 - smoothstep(3.0, 21.0, abs(q.x - 874.0 + 27.0 * drive));
		glow += vec3(1.0, 0.69, 0.29) * movement * rod * (0.52 * gleam + 0.28 * warning);
	} else if (q.x > 366.0 && q.x < 574.0 && q.y > 364.0 && q.y < 576.0) {
		// 三排墨輪交替送紙的反光只掃過滾筒內側，紅墨與輪軸不改形。
		float row = floor((q.y - 364.0) / 72.0);
		float y = q.y - 400.0 - row * 72.0;
		float barrel = (1.0 - smoothstep(22.0, 30.0, abs(y))) * (1.0 - smoothstep(86.0, 99.0, abs(q.x - 470.0)));
		// 第三排中央的出紙口覆蓋在滾筒前方。
		barrel *= 1.0 - smoothstep(550.0, 556.0, q.y) * (1.0 - smoothstep(51.0, 57.0, abs(q.x - 467.0)));
		float phase = (row == 1.0 ? -1.0 : 1.0) * (cycle + 0.34 * drive);
		float streak = smoothstep(0.90, 1.0, cos(y * 0.096 - phase));
		glow += vec3(0.24, 0.14, 0.10) * movement * barrel * (streak + 0.28 * pulse);
	}
}
#endif
