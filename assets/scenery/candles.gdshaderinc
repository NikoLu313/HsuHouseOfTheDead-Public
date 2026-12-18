// 宴廳原畫 1440 × 810。每筆是燈芯 x、火焰下緣 y、火焰高度。
// 左右兩座燭臺的燭芯並非精確鏡像，分別按原圖定位。
vec3 castle_wick(vec2 pos) {
	float x = pos.x;
	if (pos.y < 103.0) {
		// 中央吊燈，前後兩排高低交錯，略過金屬吊鏈和燈環。
		if (x < 568.0 || x > 870.0 || pos.y < 37.0) {
			return vec3(0.0);
		}
		if (x < 652.0) {
			if (x < 579.0) return vec3(573.5, 102.0, 15.0);
			if (x < 593.0) return vec3(585.5, 93.0, 17.0);
			if (x < 608.0) return vec3(601.5, 90.0, 16.0);
			if (x < 620.0) return vec3(615.0, 72.0, 17.0);
			if (x < 633.0) return vec3(626.0, 100.0, 10.0);
			if (x < 644.0) return vec3(641.0, 80.0, 8.0);
			return vec3(647.0, 58.0, 17.0);
		}
		if (x < 748.0) {
			if (x < 672.0) return vec3(664.5, 74.0, 16.0);
			if (x < 692.0) return vec3(679.0, 59.0, 12.0);
			if (x < 713.0) return vec3(705.5, 74.0, 10.0);
			if (x < 727.0) return vec3(720.0, 66.0, 11.0);
			return vec3(735.0, 74.0, 10.0);
		}
		if (x < 767.0) return vec3(760.0, 59.0, 12.0);
		if (x < 783.0) return vec3(774.5, 74.0, 16.0);
		if (x < 795.0) return vec3(792.0, 58.0, 17.0);
		if (x < 806.0) return vec3(798.5, 81.0, 11.0);
		if (x < 820.0) return vec3(814.0, 100.0, 10.0);
		if (x < 835.0) return vec3(825.0, 72.0, 17.0);
		if (x < 854.0) return vec3(844.5, 90.0, 16.0);
		return vec3(864.0, 100.0, 16.0);
	}

	if (pos.y < 252.0 || pos.y >= 381.0) {
		return vec3(0.0);
	}
	// 兩側由外向內依序是近桌、近牆燈、中桌、遠牆燈、遠桌和窗下小燈。
	bool left_side = x < 720.0;
	float edge = min(x, 1440.0 - x);
	if (edge >= 96.0 && edge < 170.0) {
		if (edge < 106.5) return vec3(left_side ? 102.0 : 1339.0, 322.0, 13.0);
		if (edge < 116.5) return vec3(left_side ? 111.5 : 1329.5, 310.0, 15.0);
		if (edge < 128.0) return vec3(left_side ? 122.0 : 1318.0, 314.0, 14.0);
		if (edge < 138.0) return vec3(left_side ? 133.5 : 1306.5, 295.0, 16.0);
		if (edge < 148.0) return vec3(left_side ? 142.5 : 1297.5, 316.0, 9.0);
		if (edge < 159.0) return vec3(left_side ? 153.5 : 1286.5, 306.0, 16.0);
		return vec3(left_side ? 164.5 : 1275.5, 317.0, 14.0);
	}
	if (edge >= 178.0 && edge < 206.0) {
		if (edge < 184.0) return vec3(left_side ? 181.5 : 1259.0, 278.0, 7.0);
		if (edge < 189.0) return vec3(left_side ? 186.5 : 1253.5, 275.0, 6.0);
		if (edge < 195.0) return vec3(left_side ? 192.0 : 1248.5, 268.0, 11.0);
		if (edge < 199.5) return vec3(left_side ? 197.5 : 1243.0, 275.0, 6.0);
		return vec3(left_side ? 202.5 : 1238.5, 278.0, 7.0);
	}
	if (edge >= 279.0 && edge < 330.0) {
		if (edge < 288.5) return vec3(left_side ? 285.0 : 1157.5, 353.0, 10.0);
		if (edge < 295.0) return vec3(left_side ? 293.5 : 1149.5, 346.0, 11.0);
		if (edge < 301.0) return vec3(left_side ? 298.5 : 1143.5, 349.0, 5.0);
		if (edge < 307.0) return vec3(left_side ? 305.0 : 1137.0, 337.0, 11.0);
		if (edge < 313.5) return vec3(left_side ? 311.0 : 1130.5, 349.0, 6.0);
		if (edge < 320.5) return vec3(left_side ? 317.5 : 1124.0, 346.0, 10.0);
		return vec3(left_side ? 325.5 : 1116.0, 353.0, 10.0);
	}
	if (edge >= 367.0 && edge < 394.0) {
		if (edge < 373.0) return vec3(left_side ? 371.5 : 1069.5, 320.0, 7.0);
		if (edge < 378.0) return vec3(left_side ? 375.5 : 1065.5, 318.0, 6.0);
		if (edge < 382.5) return vec3(left_side ? 380.5 : 1060.5, 310.0, 10.0);
		if (edge < 387.0) return vec3(left_side ? 385.0 : 1056.0, 318.0, 6.0);
		return vec3(left_side ? 390.0 : 1051.5, 320.0, 7.0);
	}
	if (edge >= 398.0 && edge < 434.0) {
		if (edge < 404.0) return vec3(left_side ? 401.5 : 1039.5, 381.0, 7.0);
		if (edge < 409.5) return vec3(left_side ? 407.5 : 1033.5, 375.0, 7.0);
		if (edge < 413.5) return vec3(left_side ? 411.5 : 1029.0, 377.0, 5.0);
		if (edge < 418.0) return vec3(left_side ? 416.0 : 1025.0, 369.0, 9.0);
		if (edge < 422.0) return vec3(left_side ? 420.5 : 1020.5, 377.0, 5.0);
		if (edge < 427.0) return vec3(left_side ? 424.5 : 1016.0, 375.0, 7.0);
		return vec3(left_side ? 430.5 : 1011.0, 381.0, 7.0);
	}
	if (edge >= 612.0 && edge < 632.0) {
		if (edge < 617.0) return vec3(left_side ? 615.5 : 825.5, 380.0, 4.0);
		if (edge < 620.0) return vec3(left_side ? 618.5 : 822.5, 377.0, 4.0);
		if (edge < 624.0) return vec3(left_side ? 622.0 : 818.5, 371.0, 7.0);
		if (edge < 627.0) return vec3(left_side ? 625.5 : 815.0, 377.0, 4.0);
		return vec3(left_side ? 629.0 : 811.5, 380.0, 4.0);
	}
	return vec3(0.0);
}

vec3 castle_candles(vec3 ink, vec2 pos, float t, float strength) {
	// 桌端燭臺向外移 18 px，僅換算這一排的燭芯座標。
	float edge = min(pos.x, 1440.0 - pos.x);
	if (pos.y > 350.0 && pos.y < 389.0 && edge >= 380.0 && edge < 434.0) {
		pos.x += pos.x < 720.0 ? 18.0 : -18.0;
	}
	vec3 wick = castle_wick(pos);
	vec2 delta = wick.xy - pos;
	// 所有動態都止於燭芯。只在這一支火苗的窄框計算，燭身與支架沿用原色。
	float radius = clamp(wick.z * 0.23, 1.16, 3.75);
	if (delta.y <= 0.0 || delta.y >= wick.z * 1.32 || abs(delta.x) >= radius * 1.60) {
		return ink;
	}
	float rise = delta.y / wick.z;
	float phase = wick.x * 0.73 + wick.y * 0.37;
	float pulse = 0.72 * sin((4.25 + 0.57 * sin(phase)) * t + phase)
			+ 0.28 * sin(8.6 * t + 1.63 * phase);
	float lean = 0.77 * sin(3.8 * t + phase * 1.17) + 0.23 * sin(7.3 * t - phase);
	float motion = strength > 0.5 ? 1.0 : 0.29;
	float height = rise / (0.94 + 0.34 * pulse * motion);
	float bend = smoothstep(0.06, 0.95, height) * radius * 0.94 * lean * motion;
	float side = abs(delta.x + bend);
	float weight = strength * smoothstep(0.0, 0.17, rise)
			* (1.0 - smoothstep(1.16, 1.32, rise))
			* (1.0 - smoothstep(1.25, 1.60, abs(delta.x) / radius));

	// 原畫的白色高光已飽和，先把舊火尖收成橙色餘光，再畫彎曲的亮芯。
	float old_tip = (1.0 - smoothstep(0.31, 1.16, abs(delta.x) / radius))
			* (1.0 - smoothstep(0.79, 1.12, rise));
	vec3 ember = ink * (vec3(1.0) - vec3(0.30, 0.68, 0.80) * old_tip);
	float taper = 1.0 - 0.69 * smoothstep(0.23, 1.02, height);
	float waist = radius * taper * (0.92 + pulse * 0.12);
	float flame = (1.0 - smoothstep(0.30 * waist, 1.14 * waist + 0.24, side))
			* (1.0 - smoothstep(0.76, 1.06, height));
	float warmth = (1.0 - smoothstep(0.2, 1.64, side / radius))
			* (1.0 - smoothstep(0.54, 1.17, height));
	ember += vec3(0.34, 0.16, 0.025) * warmth * (0.74 + 0.26 * pulse);
	vec3 bright = vec3(1.0, 0.92 + 0.08 * pulse, 0.68 + 0.22 * pulse);
	return mix(ink, mix(ember, max(ember, bright), flame), weight);
}
