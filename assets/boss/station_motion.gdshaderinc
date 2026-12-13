// 車站三王用原畫像素定位。齒輪只畫在銅環上，保留原有軸心與鉚釘。
#if defined(TICKET_MAW) || defined(SIGNAL_CHIEF)
uniform sampler2D art : source_color, filter_linear, repeat_disable;
uniform sampler2D joint_map : filter_linear, repeat_disable;

// 月台雨絲共用 748 × 470 的尺度，由各張原畫決定露天區域。
float station_rain(vec2 px, float t) {
	float col = (px.x + 0.065 * px.y) / 9.5;
	float lane = floor(col);
	float seed = fract(lane * (lane * 0.137 + 0.892));
	float drop = (px.y - t * (156.0 + 92.0 * seed)) / 59.0 + 8.81 * seed;
	float x = (fract(col) - 0.16 - 0.68 * fract(floor(drop) * 0.345 + seed * 3.46)) * 9.5;
	float dy = 41.0 - fract(drop) * 59.0;
	return (1.0 - smoothstep(0.0, 1.1, abs(x))) * smoothstep(-0.5, 1.4, dy)
			* (1.0 - smoothstep(0.0, 12.0 + seed * 15.0, dy));
}
#endif

#if defined(SIGNAL_CHIEF) || defined(MIDNIGHT_MASTER)
void station_gear(vec2 d, float angle, inout vec3 glow, inout float light) {
	float r = length(d);
	if (r > 0.45 && r < 1.0) {
		float tooth = cos(12.0 * (atan(d.y, d.x) - angle));
		float rim = 0.78 + 0.18 * smoothstep(-0.24, 0.24, tooth);
		float metal = smoothstep(0.51, 0.58, r) * (1.0 - smoothstep(rim - 0.04, rim, r));
		float bevel = smoothstep(rim - 0.13, rim - 0.05, r);
		float shine = 0.56 - 0.27 * d.y - 0.17 * d.x + 0.32 * bevel;
		light *= 1.0 - 0.87 * smoothstep(0.45, 0.52, r) * (1.0 - smoothstep(0.95, 1.0, r));
		glow += vec3(0.94, 0.53, 0.17) * metal * shine;
	}
}
#endif

#if defined(TICKET_MAW)
const vec2 TICKET_SIZE = vec2(1586.0, 992.0);

vec3 ticket_parts(vec2 px) {
	return texture(joint_map, (px - vec2(460.0, 280.0)) / vec2(650.0, 520.0)).rgb;
}

// 逆推原畫上的取樣位置。只轉零件，軸心、周圍烤漆及螺絲都留在原位。
vec2 ticket_source(vec2 px, vec2 pivot, float angle) {
	vec2 d = px - pivot;
	float c = cos(angle);
	float s = sin(angle);
	return pivot + vec2(c * d.x + s * d.y, c * d.y - s * d.x);
}

// 進入最後三秒就煞住，只有眼燈漸亮。月台、雨和玩家實際送入的票仍用原來的時間。
float ticket_time() {
	return warning > 0.0 ? clock_s - max(0.0, 3.0 - remaining) : clock_s;
}

float ticket_brake() {
	return warning > 0.0 ? smoothstep(0.0, 0.18, 3.0 - remaining) : 0.0;
}

vec3 ticket_lens(vec2 q, vec3 base) {
	vec2 center = vec2(603.0, 366.0);
	vec2 radius = vec2(84.0, 74.0);
	vec2 local = (q - center) / radius;
	float lens = 1.0 - smoothstep(0.92, 0.99, length(local));
	float t = ticket_time();
	float angle = movement * t * 1.22;
	vec2 source = center + radius * ticket_source(local, vec2(0.0), angle);
	vec3 glass = texture(art, source / TICKET_SIZE).rgb;
	float dim = 1.0 - smoothstep(0.05, 0.25, abs(mod(t, 3.8) - 1.20));
	glass *= 1.0 - 0.71 * dim * (1.0 - warning) * movement;
	glass += vec3(1.0, 0.15, 0.03) * movement * (0.57 * warning + 0.28 * pulse);
	return mix(base, glass, lens);
}

vec3 ticket_brow(vec2 q, vec3 base) {
	float dip = 0.028 + 0.030 * sin(2.85 * ticket_time() - 1.52);
	float angle = -movement * mix(dip + 0.051 * pulse, 0.113, ticket_brake());
	vec2 source = ticket_source(q, vec2(1081.0, 321.0), angle);
	float old = ticket_parts(q).b;
	float cover = ticket_parts(source).b;
	// 眉板上緣露出深綠底漆，右側螺帽不動。
	vec3 recess = texture(art, (q - vec2(11.0, 45.0)) / TICKET_SIZE).rgb * 0.56;
	vec3 plate = texture(art, source / TICKET_SIZE).rgb;
	return mix(mix(base, recess, old), plate, cover);
}

vec3 ticket_jaw(vec2 q, vec3 base) {
	vec3 parts = ticket_parts(q);
	// 交替單咬、雙咬，中間留出齒閘完全停下來的空檔。
	float cycle = mod(ticket_time(), 5.53);
	float snap = smoothstep(1.01, 1.11, cycle) - smoothstep(1.28, 1.54, cycle);
	snap += smoothstep(2.70, 2.79, cycle) - smoothstep(2.85, 3.03, cycle);
	snap += smoothstep(3.07, 3.16, cycle) - smoothstep(3.31, 3.58, cycle);
	float lift = movement * mix(max(21.0 * snap, 13.0 * pulse), 9.0, ticket_brake());
	// 下排硬齒一起直上直下，從齒槽露出的齒座和上排牙分層。
	vec2 source = q + vec2(0.0, lift);
	vec3 moved = ticket_parts(source);
	vec3 tooth = texture(art, source / TICKET_SIZE).rgb;
	float cover = moved.r;
	// 左右各兩顆齒根原被紙票遮住，升起時用同排完整齒根的紋理補齊。
	if (moved.g > 0.0 && source.y < 624.0) {
		float axis = source.x < 790.0 ? (source.x < 585.0 ? 546.0 : 623.0) : (source.x < 1014.0 ? 972.0 : 1056.0);
		float dx = source.x - axis;
		float width = 1.5 + (source.y - 586.0) * 0.59;
		float root = moved.g * (1.0 - smoothstep(width, width + 1.0, abs(dx)));
		tooth = mix(tooth, texture(art, vec2(758.0 + dx, source.y) / TICKET_SIZE).rgb * 0.62, root);
		cover = max(cover, root);
	}
	float rail = smoothstep(623.0, 625.0, source.y) * smoothstep(0.0, 2.0, lift);
	float edge = 1.0 - smoothstep(0.5, 3.0, abs(source.y - 625.0));
	vec3 brass = vec3(0.18, 0.075, 0.042) + vec3(0.52, 0.32, 0.10) * edge;
	brass *= 0.66 + 0.34 * smoothstep(-0.9, -0.2, cos(q.x * 0.19));
	vec3 slot = mix(base, vec3(0.051, 0.025, 0.045), parts.r);
	// 內層滾輪的槽紋沿進票方向跑，兩端藏在齒框後。
	float drum = 1.0 - smoothstep(9.0, 14.0, abs(q.y - 595.0));
	float rib = smoothstep(0.48, 0.94, cos(q.y * 0.76 + 7.4 * ticket_time() + 64.0 * progress));
	float ring = 0.48 + 0.52 * smoothstep(-0.94, -0.53, cos(0.12 * q.x));
	vec3 roller = vec3(0.095, 0.042, 0.053) + vec3(0.30, 0.14, 0.058) * rib * ring * (0.63 + pulse);
	slot = mix(slot, roller, drum * movement);
	slot = mix(slot, brass, rail);
	slot = mix(slot, tooth, cover);
	float ends = smoothstep(490.0, 506.0, q.x) * (1.0 - smoothstep(1081.0, 1096.0, q.x));
	return mix(base, slot, ends * (1.0 - parts.b) * (1.0 - parts.g));
}

vec3 ticket_paper(vec2 q, vec3 base) {
	bool left = q.x < 790.0;
	vec2 pivot = left ? vec2(571.0, 609.0) : vec2(1013.0, 612.0);
	vec2 axis = left ? vec2(-0.28, 1.0) : vec2(0.21, 1.0);
	float angle = 0.035 * sin(ticket_time() * 3.65 + (left ? 0.0 : 1.93)) * (1.0 - ticket_brake());
	float pull = 121.0 * progress;
	vec2 source = ticket_source(q, pivot, angle * movement) + axis * pull * movement;
	float slit = left ? 604.0 + 0.098 * (q.x - 530.0) : 614.0 - 0.048 * (q.x - 970.0);
	float cover = ticket_parts(source).g * smoothstep(slit - 1.0, slit + 1.0, q.y);
	float old = ticket_parts(q).g;
	// 把原票的破邊及抗鋸齒亮線一併收掉，避免吞入後留下半透明票根。
	if (q.y > 625.0 && old < 1.0) {
		vec2 edge = vec2(1.55, 1.55);
		float rim = max(max(ticket_parts(q + edge).g, ticket_parts(q - edge).g),
				max(ticket_parts(q + vec2(edge.x, -edge.y)).g, ticket_parts(q + vec2(-edge.x, edge.y)).g));
		old = max(old, smoothstep(0.02, 0.62, rim));
	}
	// 只在原票位置補出被遮住的銅框與衣料。
	if (old > 0.0) {
		vec2 behind = q + vec2(left ? 151.0 : -146.0, 0.0);
		vec3 patch_ink = texture(art, behind / TICKET_SIZE).rgb;
		patch_ink = mix(patch_ink, vec3(0.025, 0.036, 0.070), smoothstep(705.0, 714.0, q.y));
		patch_ink = mix(vec3(0.08, 0.04, 0.045), patch_ink, smoothstep(622.0, 626.0, q.y));
		base = mix(base, patch_ink, old);
	}
	return mix(base, texture(art, source / TICKET_SIZE).rgb, cover);
}

vec3 articulated_ink(vec2 p, vec3 base) {
	vec2 q = p * TICKET_SIZE;
	if (abs(q.x - 603.0) < 85.0 && abs(q.y - 366.0) < 75.0) {
		return ticket_lens(q, base);
	}
	if (abs(q.x - 1006.0) < 100.0 && abs(q.y - 355.0) < 48.0) {
		return ticket_brow(q, base);
	}
	if (q.x > 490.0 && q.x < 1096.0 && q.y > 562.0 && q.y < 624.0) {
		base = ticket_jaw(q, base);
	}
	if (q.y > 600.0 && q.y < 790.0 && ((q.x > 465.0 && q.x < 637.0) || (q.x > 950.0 && q.x < 1100.0))) {
		base = ticket_paper(q, base);
	}
	return base;
}

void pose(vec2 p, inout vec2 uv, inout vec3 glow, inout float light) {
	vec2 q = p * TICKET_SIZE;
	if (movement > 0.0) {
		// 帽沿兩側的雨留在遠景，不穿過柱子、時鐘和肩章。
		if (q.x < 350.0 || q.x > 1140.0) {
			float sky = smoothstep(130.0, 159.0, q.x) * (1.0 - smoothstep(269.0, 300.0, q.x))
					* (1.0 - smoothstep(193.0, 260.0, q.y));
			sky += smoothstep(1147.0, 1179.0, q.x) * (1.0 - smoothstep(1290.0, 1348.0, q.x + q.y));
			sky += smoothstep(1254.0, 1273.0, q.x) * (1.0 - smoothstep(1350.0, 1380.0, q.x))
					* smoothstep(332.0, 353.0, q.y) * (1.0 - smoothstep(430.0, 466.0, q.y));
			if (sky > 0.0) {
				glow += station_rain(p * vec2(748.0, 470.0), clock_s) * movement * sky * vec3(0.17, 0.24, 0.32);
			}
			if (abs(q.x - 282.0) < 43.0 && abs(q.y - 372.0) < 46.0) {
				float lamp = 0.5 + 0.5 * sin(3.3 * clock_s);
				light *= 1.0 - 0.66 * movement * (1.0 - lamp) * oval(q, vec2(282.0, 372.0), vec2(19.0, 22.0));
				glow += vec3(0.51, 0.055, 0.026) * movement * lamp * spot(q, vec2(282.0, 372.0), vec2(19.0, 21.0));
			}
			if (abs(q.x - 1349.0) < 35.0 && abs(q.y - 286.0) < 35.0) {
				vec2 pin = vec2(1349.0, 286.0);
				float ticks = floor(clock_s) + smoothstep(0.90, 1.0, fract(clock_s));
				float angle = 1.58 + ticks * 0.10471976;
				vec2 hand = vec2(sin(angle), -cos(angle));
				float needle = stroke(q, pin - 6.0 * hand, pin + 31.0 * hand, 1.8) * movement;
				light *= 1.0 - 0.9 * needle;
				glow += vec3(0.59, 0.033, 0.017) * needle;
			}
		}
		if (abs(q.x - 1018.0) < 54.0 && abs(q.y - 400.0) < 37.0) {
			float hot = 0.088 + 0.078 * cos(ticket_time() * 3.65) + 0.29 * pulse;
			glow += vec3(1.0, 0.11, 0.013) * movement * mix(hot, 0.69, warning)
					* oval(q, vec2(1018.0, 400.0), vec2(52.0, 35.0));
		}
	}
	// 銅牌四顆指示燈逐句熄滅，關閉動態仍顯示進度。
	if (abs(q.x - 806.0) < 68.0 && abs(q.y - 455.0) < 16.0) {
		float cell = (q.x - 738.0) / 34.0;
		float r = length(vec2((fract(cell) - 0.5) * 34.0, q.y - 455.0));
		light *= 0.13 + 0.87 * smoothstep(10.0, 12.0, r);
		glow += vec3(1.0, 0.59, 0.14) * step(damage, floor(cell)) * (1.0 - smoothstep(4.0, 9.0, r));
	}
}

#elif defined(SIGNAL_CHIEF)
const vec2 SIGNAL_SIZE = vec2(748.0, 470.0);
const vec2 HUB = vec2(176.0, 194.0);

// 待機偶爾試扳，預警時扳到底再回彈。兩處機構只看同一段行程。
float signal_travel() {
	float t = mod(clock_s, 4.37);
	float test = smoothstep(0.72, 1.18, t) * (1.0 - smoothstep(1.49, 2.12, t));
	float pull = smoothstep(0.08, 0.70, warning) - 0.12 * smoothstep(0.70, 0.80, warning)
			+ 0.04 * smoothstep(0.80, 0.88, warning);
	return movement * mix(0.32 * test, pull, smoothstep(0.0, 0.31, warning));
}

vec2 signal_from(vec2 p, vec2 hinge, float angle) {
	vec2 d = p - hinge;
	float c = cos(angle);
	float s = sin(angle);
	return hinge + vec2(c * d.x + s * d.y, -s * d.x + c * d.y);
}

vec3 signal_layer(vec3 base, vec2 src, float rest, float cover, vec3 behind) {
	vec3 front = texture(art, src / SIGNAL_SIZE).rgb;
	return mix(base, front, cover) + max(0.0, rest - cover) * (behind - base);
}

vec3 articulated_ink(vec2 p, vec3 base) {
	vec2 q = p * SIGNAL_SIZE;
	float travel = signal_travel();
	if (q.x < 219.0 && q.x > 91.0 && q.y < 170.0 && travel > 0.0) {
		// 臂木從軸帽後方轉出。只在露出的縫隙補回對應高度的隧道暗面。
		vec2 src = signal_from(q, HUB, -0.207 * travel);
		float front = smoothstep(44.7, 46.2, length(q - HUB));
		float rest = texture(joint_map, p).g * front;
		float cover = texture(joint_map, src / SIGNAL_SIZE).g * front;
		vec2 rail = vec2(132.0 - 0.77 * (205.0 - q.x), q.y);
		vec3 tunnel = texture(art, rail / SIGNAL_SIZE).rgb * vec3(0.67, 0.64, 0.71);
		return signal_layer(base, src, rest, cover, tunnel);
	}
	if (q.x > 278.0 && q.x < 506.0 && q.y > 265.0 && q.y < 343.0) {
		// 根部和嘴角不動，左右各繞自己的鬚根轉動。
		float side = step(390.0, q.x);
		vec2 root = vec2(mix(354.0, 426.0, side), 292.0);
		float lift = movement * (4.4 * (1.0 - warning) * sin(clock_s * 2.76) + 6.0 * warning - 4.0 * pulse);
		float angle = (1.0 - 2.0 * side) * lift * 0.013 * smoothstep(43.0, 87.0, abs(q.x - 390.0));
		vec2 src = signal_from(q, root, angle);
		float rest = texture(joint_map, p).b;
		float cover = texture(joint_map, src / SIGNAL_SIZE).b;
		vec2 behind = vec2(q.x, lift > 0.0 ? 334.0 : 276.0);
		vec3 shade = texture(art, behind / SIGNAL_SIZE).rgb * 0.54;
		return signal_layer(base, src, rest, cover, shade);
	}
	if (q.x < 562.0 || q.y < 210.0) {
		return base;
	}
	// 手、球柄與轉轍桿共用畫面下方的支點。只有握緊時指節內側稍微收攏。
	vec2 src = signal_from(q, vec2(624.0, 480.0), 0.084 * travel);
	vec3 mask = texture(joint_map, src / SIGNAL_SIZE).rgb;
	float rest = texture(joint_map, p).r;
	if (rest + mask.r <= 0.0) {
		return base;
	}
	float t = mod(clock_s + 0.19, 4.37);
	float squeeze = smoothstep(0.36, 0.69, t) * (1.0 - smoothstep(1.39, 2.43, t));
	float grip = movement * mix(squeeze, 1.0, warning);
	vec2 knuckle = src;
	knuckle += vec2(1.35, clamp((src.y - 362.0) * 0.027, -1.5, 1.5)) * grip;
	vec3 hand = mix(texture(art, src / SIGNAL_SIZE).rgb, texture(art, knuckle / SIGNAL_SIZE).rgb, mask.b);
	// 桿向右扳，左緣露出原本被擋住的月台與袖口。使用靜止座標，椅背和門框保持原位。
	vec2 behind = vec2(503.0 + 0.48 * (q.x - 565.0), q.y);
	vec3 sleeve = 0.58 * texture(art, behind / SIGNAL_SIZE).rgb;
	vec3 floor_ink = texture(art, vec2(586.0 + 0.42 * (q.x - 606.0), q.y) / SIGNAL_SIZE).rgb;
	vec3 lamp = texture(art, vec2(q.x, 216.0 - 0.36 * (q.y - 217.0)) / SIGNAL_SIZE).rgb;
	vec3 backdrop = mix(lamp, floor_ink, smoothstep(222.0, 247.0, q.y));
	backdrop = mix(backdrop, sleeve, smoothstep(298.0, 317.0, q.y));
	if (q.x > 695.0 && q.y < 341.0) {
		backdrop = texture(art, vec2(max(716.0, q.x), 284.0 - 0.35 * (q.y - 300.0)) / SIGNAL_SIZE).rgb;
	}
	// 遮住原畫輪廓上的亮邊，避免扳開後留下第二道指緣。
	float rim = texture(joint_map, (q + vec2(1.15, 0.85)) / SIGNAL_SIZE).r;
	rest = max(rest, rim * smoothstep(0.0, 0.14, travel));
	return mix(base, hand, mask.r) + max(0.0, rest - mask.r) * (backdrop - base);
}

void pose(vec2 p, inout vec2 uv, inout vec3 glow, inout float light) {
	vec2 size_px = SIGNAL_SIZE;
	vec2 q = p * size_px;
	float idle = movement * (1.0 - warning);
	float t = clock_s;
	station_gear((q - HUB) / 35.0, -signal_travel() * 0.83 + progress * 1.57, glow, light);
	if (q.x < 140.0) {
		float rain = smoothstep(56.0, 64.0, q.x) * (1.0 - smoothstep(96.0 + 0.16 * q.y, 102.0 + 0.16 * q.y, q.x))
				* (1.0 - smoothstep(141.0, 169.0, q.y));
		glow += movement * rain * vec3(0.17, 0.24, 0.32) * station_rain(q, t);
		float red = spot(q, vec2(96.0, 127.0), vec2(10.0, 11.0));
		float lamp = 0.5 + 0.5 * sin(2.25 * t - 1.63);
		light -= 0.48 * red * movement * (1.0 - lamp) * (1.0 - warning);
		glow += vec3(0.69, 0.13, 0.045) * movement * red * mix(lamp, 1.0, warning);
	} else if (q.x > 552.0 && q.x < 582.0 && q.y < 187.0) {
		float rain = smoothstep(552.0, 567.0, q.x) * (1.0 - smoothstep(575.0, 582.0, q.x))
				* (1.0 - smoothstep(163.0, 187.0, q.y));
		glow += movement * rain * vec3(0.15, 0.21, 0.26) * station_rain(q, t);
	}
	// 眨眼時讓上下眼皮靠攏，警戒時壓低眉毛。
	float blink = idle * (1.0 - smoothstep(0.012, 0.121, abs(mod(t, 4.35) - 2.28)));
	vec2 iris = vec2(q.x < 390.0 ? 330.0 : 450.0, 205.0);
	float eye = oval(q, iris, vec2(30.0, 22.0));
	q.y += eye * clamp(q.y - iris.y, -1.0, 1.0) * 8.0 * blink;
	q.y -= oval(q, iris - vec2(0.0, 20.0), vec2(46.0, 28.0)) * (5.0 * warning - 3.0 * pulse);
	glow += vec3(1.0, 0.17, 0.04) * spot(q, iris, vec2(11.0, 7.0)) * warning;
	uv = q / size_px;
}

#elif defined(MIDNIGHT_MASTER)
uniform sampler2D dial_fractures : filter_linear, repeat_disable;

void pose(vec2 p, inout vec2 uv, inout vec3 glow, inout float light) {
	vec2 size_px = vec2(748.0, 470.0);
	vec2 q = p * size_px;
	float idle = movement * (1.0 - warning);
	float t = clock_s;
	// 肩章流蘇由內往外擺，鍵盤逐鍵落下。
	float side = step(378.0, q.x);
	float fringe = oval(q, vec2(mix(97.0, 662.0, side), 363.0), vec2(129.0, 78.0));
	q.x += fringe * smoothstep(326.0, 408.0, q.y) * 8.4 * idle * sin(t * 3.1 - 0.022 * q.x);
	if (q.y > 431.0 && q.x > 247.0 && q.x < 526.0) {
		float key = (q.x - 247.0) / 28.0;
		float cap = smoothstep(431.0, 445.0, q.y) * (1.0 - smoothstep(455.0, 469.0, q.y))
				* (1.0 - smoothstep(0.29, 0.50, abs(fract(key) - 0.5)));
		float tap = smoothstep(0.76, 1.0, cos(t * 6.283185 - floor(key) * 1.885));
		q.y -= cap * (idle * 4.2 * tap + 5.0 * pulse);
	}
	vec2 dial = q - vec2(378.0, 188.0);
	float r = length(dial);
	if (r < 157.0) {
		// 沿原畫右下方的撞點分岔，暗縫單側有斷續的反光。秒針與齒輪在後面另畫。
		if (damage > 0.0 && r < 151.0) {
			vec3 glass = texture(dial_fractures, dial / 324.0 + 0.5).rgb;
			if (glass.r > 0.01) {
				float at = 4.0 * glass.b / glass.r;
				float cover = glass.r * smoothstep(at, at + 0.18, damage) * (1.0 - smoothstep(145.0, 151.0, r));
				vec3 facet = mix(vec3(0.085, 0.037, 0.016), vec3(1.0, 0.97, 0.84), smoothstep(0.04, 0.53, glass.g / glass.r));
				light *= 1.0 - cover;
				glow += facet * cover;
			}
		}
		// 與 HUD 共用剩餘秒數，最後 0.10 秒跳格，首字加秒也會同步回撥。
		float ticks = floor(remaining) + smoothstep(0.0, 0.10, fract(remaining));
		float a = -0.104719755 * ticks;
		vec2 axis = vec2(sin(a), -cos(a));
		vec2 hand = vec2(dot(dial, vec2(-axis.y, axis.x)), dot(dial, axis));
		float shaft = max(abs(hand.x) - 1.65, abs(hand.y - 57.0) - 86.0);
		float tip = abs(hand.x) + 0.44 * abs(hand.y - 115.0) - 6.2;
		float needle = max(10.0 - r, min(min(shaft, tip), length(hand - vec2(0.0, -27.0)) - 5.6));
		light *= smoothstep(0.5, 1.9, needle);
		glow *= smoothstep(0.5, 1.9, needle);
		glow += vec3(0.79, 0.085, 0.024) * (1.0 - smoothstep(-0.65, 0.65, needle));
		glow += vec3(0.36, 0.35, 0.14) * (1.0 - smoothstep(-1.2, -0.35, needle)) * step(0.0, hand.x);
		station_gear(dial / 23.0, t * 0.52 * movement + 0.18 * pulse, glow, light);
		glow += vec3(0.92, 0.21, 0.018) * smoothstep(120.0, 156.0, r) * warning * 0.59;
	}
	uv = q / size_px;
}
#endif
