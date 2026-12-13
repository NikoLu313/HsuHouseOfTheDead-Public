// 畫稿座標以左上為原點。雨滴、窗影、票紙各自限在原畫的物件附近。
// 以螢幕像素在畫稿上的覆蓋範圍積分。縮小時保留細線亮度比例，不強迫畫成一整像素。
float station_filament(float distance_px, float radius, float footprint) {
	float coverage = (radius + 0.5 * footprint - abs(distance_px)) / footprint;
	return clamp(coverage, 0.0, min(1.0, 2.0 * radius / footprint));
}

vec3 station_drip(vec2 p, vec2 impact, float eave, float t, float first_hit, vec2 pixel) {
	vec2 q = p - impact;
	if (abs(q.x) > 74.0 || q.y > 20.0 || p.y < eave) {
		return vec3(0.0);
	}
	// 依簷高算下落時間。微加速由 184 到 244 畫稿像素／秒，落水後才開始計算波紋。
	float duration = (impact.y - eave) / 214.0;
	float elapsed = mod(t + duration - first_hit, duration + 1.08);
	if (elapsed < duration) {
		float fall = elapsed / duration;
		float head = mix(eave, impact.y, fall * (0.86 + 0.14 * fall));
		float dy = head - p.y;
		float dx = q.x + (1.0 - fall) * 7.0;
		float trail = station_filament(dx, 0.52, pixel.x) * (1.0 - smoothstep(1.5, 12.0 + 5.0 * fall, dy));
		float bead = station_filament(length(vec2(dx, dy * 0.55)), 0.85, max(pixel.x, pixel.y * 0.55));
		return vec3(0.29, 0.49, 0.64) * max(bead, 0.75 * trail * step(0.0, dy)) * smoothstep(0.0, 0.05, fall);
	}
	// 水窪的短軸隨地面透視壓扁。兩道亮邊間夾一段暗面，磚縫保持原位。
	float age = (elapsed - duration) / 1.08;
	float radius = 67.0 * age * (1.52 - 0.52 * age);
	float d = length(q * vec2(1.0, 4.1));
	float rim = 1.0 - smoothstep(1.0, 4.2, abs(d - radius));
	float inner = 1.0 - smoothstep(0.7, 3.5, abs(d - radius * 0.62));
	float trough = 1.0 - smoothstep(0.0, 4.2, abs(d - radius + 4.0));
	return vec3(0.38, 0.65, 0.80) * (rim + 0.55 * inner - 0.35 * trough) * (1.0 - smoothstep(0.12, 1.0, age));
}


vec3 station_train(vec3 ink, vec2 p, float t, float strength) {
	if (p.x < 136.0 || p.x > 1178.0 || p.y < 163.0 || p.y > 232.0) {
		return ink;
	}
	// 用玻璃原有的琥珀色留住黑窗框。左車廂的三扇窗另限定內緣。
	float glass = smoothstep(0.15, 0.52, ink.r) * smoothstep(0.08, 0.34, ink.r - ink.b);
	if (strength > 0.5) {
		float sweep = p.x - (p.y - 190.0) * 0.31 - (fract(t * 0.215 + 0.088) * 1520.0 - 120.0);
		float beam = 1.0 - smoothstep(8.0, 60.0, abs(sweep));
		float glint = 1.0 - smoothstep(1.0, 6.0, abs(sweep - 21.0));
		ink += vec3(0.25, 0.33, 0.36) * (beam + 0.73 * glint) * glass;
	}
	if ((p.x > 387.0 && p.x < 421.0) || (p.x > 444.0 && p.x < 487.0) || (p.x > 506.0 && p.x < 557.0)) {
		// 人影由右往左經過三扇窗，在兩端的車門後折返到下一輪。
		float walk = fract(0.22 + t * 0.20);
		vec2 q = p - vec2(610.0 - walk * 325.0, 192.0 + 1.7 * sin(walk * 56.55));
		float face = length(q * vec2(1.0, 0.78)) - 10.2;
		float brim = length((q + vec2(1.5, 7.2)) * vec2(1.0, 6.2)) - 16.0;
		float coat = length((q - vec2(1.6, 30.0)) * vec2(1.0, 0.82)) - 20.0;
		float figure = 1.0 - smoothstep(-0.9, 1.2, min(face, min(brim, coat)));
		float pane = smoothstep(169.0, 175.0, p.y) * (1.0 - smoothstep(220.0, 225.0, p.y));
		ink = mix(ink, vec3(0.038, 0.022, 0.029), figure * pane * glass * (0.62 + 0.33 * strength));
	}
	return ink;
}


vec3 station_counter(vec3 ink, vec2 p, float t, float strength) {
	if (p.x < 154.0 || p.x > 273.0 || p.y < 172.0 || p.y > 330.0) {
		return ink;
	}
	float cycle = fract(t * 0.193 + 0.037);
	float y = p.y - 175.0 + (p.x - 196.0) * 0.034;
	// 左側拱窗的木捲簾沿兩條直框滑動，保留橫梁和原本的檯面。
	if (p.x > 157.0 && p.x < 234.0 && y >= 0.0 && y < 68.0) {
		float descent = smoothstep(0.0, 0.24, cycle) - smoothstep(0.40, 0.63, cycle);
		float height = (40.0 + 25.0 * strength) * descent;
		float edge = height - y;
		float slat = fract(edge * 0.1);
		float strip = 0.34 + 0.55 * slat - 0.31 * smoothstep(0.78, 0.94, slat);
		vec3 wood = vec3(0.37, 0.151, 0.071) * strip + 0.12 * ink;
		float lip = 1.0 - smoothstep(0.2, 1.6, abs(edge - 1.4));
		float latch = 1.0 - smoothstep(0.0, 1.1, max(abs(p.x - 195.0) - 6.0, abs(edge - 5.0) - 2.0));
		wood += vec3(0.69, 0.39, 0.13) * max(lip, latch);
		ink = mix(ink, wood, smoothstep(0.0, 1.2, edge));
	}
	// 窗簾落下時滑出一張打孔車票。票紙翻過檯緣，在木牆前飄落。
	if (strength > 0.5 && y > 72.0 && cycle > 0.09 && cycle < 0.62) {
		float slide = smoothstep(0.09, 0.23, cycle);
		float fall = max(0.0, (cycle - 0.23) / 0.39);
		float angle = -0.13 + 0.68 * sin(fall * 8.1);
		vec2 q = p - vec2(198.0 + 16.0 * slide + 17.0 * sin(fall * 6.4),
				252.0 + 19.0 * slide + 54.0 * fall * fall);
		vec2 axis = vec2(cos(angle), sin(angle));
		q = vec2(dot(q, axis), dot(q, vec2(-axis.y, axis.x)));
		q.y /= 0.24 + 0.76 * abs(sin(0.45 * slide + fall * 8.5));
		float paper = 1.0 - smoothstep(-0.5, 0.8, max(abs(q.x) - 17.0, abs(q.y) - 8.0));
		float hole = smoothstep(1.2, 2.4, length(q - vec2(12.0, 0.0)));
		float stripe = 1.0 - smoothstep(1.0, 2.0, abs(q.x + 8.0));
		vec3 ticket = mix(vec3(1.0, 0.82, 0.47), vec3(0.61, 0.12, 0.055), stripe);
		ink = mix(ink, ticket, paper * hole * slide * (1.0 - smoothstep(0.71, 1.0, fall)));
	}
	return ink;
}


// 細雨只穿過露天的空隙。每條雨絲依自己的起點、長度和速度滑落。
vec3 station_rain(vec2 p, float t, vec2 pixel) {
	float line = (p.x + 0.058 * p.y) / 14.0;
	float seed = fract(sin(floor(line) * 52.13) * 1927.4);
	float speed = 224.0 + seed * 81.5;
	float y = fract((p.y - t * speed) / 112.0 + seed * 5.31);
	float x = (fract(line) - 0.17 - 0.66 * seed) * 14.0;
	float behind = (0.67 - y) * 112.0;
	// 原畫寬 1.0–1.2 px。縮到設定集小圖時只補對比，仍按次像素覆蓋率柔化邊緣。
	float streak = station_filament(x, 0.50 + seed * 0.10, pixel.x + 0.058 * pixel.y);
	streak *= smoothstep(-pixel.y, 1.0, behind) * (1.0 - smoothstep(3.0, 24.0 + seed * 9.0, behind));
	float contrast = 1.0 + 0.20 * smoothstep(1.1, 2.8, pixel.x);
	return vec3(0.31, 0.56, 0.74) * streak * (0.55 + seed * 0.27) * contrast;
}

vec3 station_scene(sampler2D art, vec2 uv, int scene_id, float t, float strength) {
	vec2 p = uv * vec2(scene_id == 0 ? 1671.0 : 1672.0, 941.0);
	vec2 pixel = max(fwidth(p), vec2(0.001));
	vec3 ink = texture(art, uv).rgb;
	if (strength <= 0.0) {
		return ink;
	}
	if (scene_id == 0) {
		// 右邊第一盞燈以棚下掛鉤為支點，取樣範圍避開棚梁、車頂和柱腳。
		vec2 q = p - vec2(1205.0, 96.0);
		if (abs(q.x) < 45.0 && q.y > 0.0 && q.y < 79.0) {
			float swing = 0.194 * strength * sin(t * 2.49 - 0.92);
			vec2 offset = vec2(-q.y, q.x) * swing - q * (0.5 * swing * swing);
			float weight = (1.0 - smoothstep(30.0, 45.0, abs(q.x))) * smoothstep(0.0, 11.0, q.y)
					* (1.0 - smoothstep(64.0, 79.0, q.y));
			ink = mix(ink, texture(art, uv + offset / vec2(1671.0, 941.0)).rgb, weight);
		}
		ink += strength * station_drip(p, vec2(447.0, 784.0), 53.0, t, 0.64, pixel);
		if (strength > 0.5) {
			ink += 0.72 * station_drip(p, vec2(1510.0, 649.0), 120.0, t, 1.38, pixel);
		}
	} else if (scene_id == 1) {
		ink = station_train(ink, p, t, strength);
	} else if (scene_id == 2) {
		ink = station_counter(ink, p, t, strength);
	}
	if (strength > 0.5) {
		float opening = scene_id == 0 ? 706.0 : (scene_id == 1 ? 1314.0 : 978.0);
		// 棚梁下方才看見雨絲，接近車頂、欄杆即淡出。
		float roof = scene_id == 0 ? 77.0 + 0.045 * (p.x - opening) : (scene_id == 1 ? 34.0 : 39.0);
		float edge = scene_id == 0 ? mix(300.0, 183.0, smoothstep(1140.0, 1190.0, p.x)) : 267.0;
		if (scene_id == 2) {
			edge = mix(244.0, 97.0, smoothstep(1160.0, 1200.0, p.x));
		}
		if (p.x > opening && p.y < edge) {
			float gap = smoothstep(opening, opening + 56.0, p.x) * smoothstep(roof, roof + 22.0, p.y)
					* (1.0 - smoothstep(edge - 24.0, edge, p.y));
			// 前排棚柱擋雨，保留柱面和號誌燈的原色。
			if (scene_id == 0) {
				gap *= smoothstep(10.0, 17.0, abs(p.x - 1128.0)) * smoothstep(10.0, 17.0, abs(p.x - 1458.0));
			} else if (scene_id == 2) {
				gap *= smoothstep(7.0, 12.0, abs(p.x - 1089.0)) * smoothstep(9.0, 16.0, abs(p.x - 1253.0));
			}
			ink += station_rain(p, t, pixel) * gap * (1.0 - smoothstep(0.03, 0.22, ink.r - ink.b));
		}
		ink += station_drip(p, vec2(336.0, 778.0), 100.0, t, 1.98, pixel);
		ink += station_drip(p, vec2(1544.0, 449.0), 24.0, t, 0.30, pixel);
		// 光線隨積水的細波掠過磚石，只改暖色倒影，不碰地面座標。
		if (uv.y > 0.36 && (uv.x < 0.32 || uv.x > 0.71)) {
			float sheen = smoothstep(0.12,0.42,ink.r-ink.b)*smoothstep(0.38,0.51,uv.y);
			float wave = sin(p.y*0.28+3.7*t+sin(0.062*p.x))+0.38*sin(p.y*0.74-5.2*t);
			ink += vec3(0.172,0.112,0.045)*wave*sheen;
		}
	}
	return clamp(ink, vec3(0.0), vec3(1.0));
}
