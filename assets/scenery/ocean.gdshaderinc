// 吊鉤、幕布與塔燈皆以原畫像素定位。兩種投影沿用同一個暫停時鐘。
float ocean_band(float x, float low, float high, float feather) {
	return smoothstep(low - feather, low, x) * (1.0 - smoothstep(high, high + feather, x));
}

// 每格一顆上升的氣泡。亮邊偏向海面，兩端在水裡消散。
vec3 ocean_bubbles(vec2 p, float t) {
	float row = (p.y + t * 64.0) / 37.0;
	float seed = floor(row) * 2.43;
	vec2 d = vec2(p.x - 9.0 * sin(2.5 * t + seed), (fract(row) - 0.5) * 37.0);
	float radius = 4.6 + 2.2 * cos(seed * 1.6);
	d.y *= 1.12;
	float rim = 1.0 - smoothstep(0.0, 1.45, abs(length(d) - radius));
	float sparkle = 1.0 - smoothstep(0.5, 2.4, length(d + vec2(0.4, 0.62) * radius));
	return vec3(0.34, 0.84, 0.96) * (rim * (0.31 - 0.033 * d.y) + 0.66 * sparkle);
}

vec3 ocean_scene(sampler2D art, vec2 uv, int scene_id, float t, float strength) {
	vec2 size_px = scene_id == 6 ? vec2(1672.0, 941.0) : vec2(1440.0, 810.0);
	vec2 p = uv * size_px;
	vec2 shift = vec2(0.0);
	vec3 glint = vec3(0.0);
	bool full_motion = strength > 0.5;

	if (scene_id == 6 && p.y < 526.0) {
		// 沉沒港灣。兩根鋼索和鉤頭共用一個支點，吊臂與碼頭不動。
		vec2 arm = p - vec2(688.0, 198.0);
		if (abs(arm.x) < 55.0 && arm.y > 0.0 && arm.y < 151.0) {
			float swing = 0.148 * strength * sin(1.63 * t);
			float reach = 9.0 + 0.19 * arm.y;
			float weight = ocean_band(arm.y, 15.0, 136.0, 15.0);
			weight *= 1.0 - smoothstep(reach, reach + 16.0, abs(arm.x));
			shift = weight * (vec2(arm.y, -arm.x) * swing - 0.5 * swing * swing * arm);
		}
		if (full_motion) {
			// 魚群在右上方沿一條弧線游動，船桅和煙囪留在原位。
			if (uv.x > 0.76 && uv.x < 0.96 && uv.y < 0.16) {
				float school = ocean_band(uv.x,0.793,0.923,0.026);
				float below = uv.y+(uv.x-0.80)*0.37;
				school *= ocean_band(below,0.094,0.147,0.023);
				shift += school*vec2(23.0*sin(1.32*t-0.35),6.0*sin(2.31*t-14.0*uv.x)+
						1.5*sin(7.1*t-0.127*p.x));
			}
			if (uv.y < 0.126) {
				float current = (1.0-smoothstep(0.024,0.126,uv.y));
				float ripple = sin(0.031*p.x+2.2*t+sin(p.y*0.049))+0.5*sin(0.054*p.x-3.1*t);
				shift += vec2(4.5*ripple,2.7*sin(0.025*p.x+1.8*t))*current;
			}
			// 拱門上方和船尾兩束氣泡，避開起重機和桅杆。
			if (abs(p.x - 216.0) < 19.0 && p.y < 205.0) {
				glint = ocean_bubbles(p - vec2(216.0, 0.0), t) * ocean_band(p.y, 69.0, 184.0, 20.0);
			} else if (abs(p.x - 1531.0) < 19.0 && p.y < 254.0) {
				glint = ocean_bubbles(p - vec2(1531.0, 0.0), t + 1.4) * ocean_band(p.y, 152.0, 233.0, 20.0);
			}
			if (p.x > 1450.0 && p.x < 1572.0 && p.y > 469.0) {
				float stripe = p.x + 0.55 * (p.y - 497.0) - 1510.0 - 65.0 * sin(1.35 * t - 1.2);
				glint = vec3(0.2, 0.65, 0.4) * (1.0 - smoothstep(1.0, 21.0, abs(stripe)));
				glint *= ocean_band(p.y, 479.0, 516.0, 9.0) * ocean_band(p.x, 1459.0, 1563.0, 9.0);
			}
		}
	} else if (scene_id == 7 && p.y < 457.0) {
		// 沉船劇院。幕頂和兩根金柱固定，左右下襬錯拍向舞臺內捲。
		if (p.y > 243.0 && ((p.x > 548.0 && p.x < 685.0) || (p.x > 1064.0 && p.x < 1186.0))) {
			float side = p.x < 800.0 ? 1.0 : -1.0;
			float fold = side > 0.0 ? p.x - 548.0 : 1186.0 - p.x;
			float drop = (p.y - 243.0) / 212.0;
			float hem = (side > 0.0 ? 116.0 : 101.0) - 78.0 * drop * drop;
			float cloth = ocean_band(fold, 24.0, hem, 21.0) * ocean_band(p.y, 311.0, 383.0, 68.0);
			float wave = 1.8 * t - 0.017 * (p.y - 360.0) + side * 0.5;
			shift = vec2(10.0 * side * sin(wave), 5.5 * cos(wave + 0.044 * fold)) * cloth * strength;
		}
		// 左上水母。傘緣收縮時上浮，觸鬚稍後才順著水流彎曲。
		vec2 bell = p - vec2(368.0, 94.0);
		if (abs(bell.x) < 51.0 && bell.y > -51.0 && bell.y < 99.0) {
			float pulse = 2.08 * t;
			float weight = ocean_band(bell.x, -33.0, 31.0, 17.0);
			weight *= ocean_band(bell.y, -34.0, 81.0 + 0.45 * min(0.0, bell.x), 17.0);
			float trail = smoothstep(5.0, 62.0, bell.y);
			float squeeze = 0.108 * cos(pulse) * (1.0 - trail);
			shift.x = bell.x * squeeze + 3.8 * sin(pulse * 0.63) + 5.0 * trail * sin(pulse - 0.069 * bell.y);
			shift.y = 11.5 * sin(pulse) - bell.y * squeeze;
			shift *= weight * strength;
		}
		if (full_motion && p.y > 240.0 && (p.x < 307.0 || p.x > 1133.0)) {
			// 包廂欄杆分段反光，水面和舞臺腳保持靜止。
			float rail_x = min(p.x, 1440.0 - p.x);
			float rail_y = p.y - 268.0 - 0.28 * rail_x;
			float spot = rail_x - 149.0 - 146.0 * sin(1.12 * t + (p.x < 720.0 ? -0.8 : 0.9));
			float shine = ocean_band(rail_y, -11.0, 20.0, 14.0) * (1.0 - smoothstep(3.0, 52.0, abs(spot)));
			glint = vec3(0.28, 0.57, 0.73) * shine * (1.0 - smoothstep(180.0, 307.0, rail_x));
		}
	} else if (scene_id == 8 && p.y < 440.0) {
		// 海底燈塔。取出原畫金色光錐，沿燈室中心的角度掃動，避開窗框與塔身。
		float slope = 0.146 * strength * sin(1.03 * t);
		if (p.x > 520.0 && p.x < 971.0 && p.y > 53.0 && p.y < 333.0) {
			float span = 1024.0 - p.x;
			float delta = span * slope * smoothstep(530.0, 653.0, p.x);
			delta *= 1.0 - smoothstep(948.0, 970.0, p.x);
			float axis = p.y - 128.0 - span * 0.138;
			float radius = 9.0 + span * 0.11;
			float inside = min(abs(axis), abs(axis - delta));
			float beam = 1.0 - smoothstep(radius, radius + 18.0, inside);
			vec3 still = texture(art, uv).rgb;
			vec3 swept = texture(art, uv - vec2(0.0, delta / size_px.y)).rgb;
			return mix(still, swept, beam * smoothstep(0.008, 0.085, max(still.r, swept.r)));
		}
		if (full_motion && (p.x < 337.0 || p.x > 1310.0)) {
			// 石眼沿著光束看。橢圓只包住眼珠，石雕眼皮不跟著移動。
			if (p.x < 147.0 || p.x > 1310.0) {
				float side = p.x < 147.0 ? 1.0 : -1.0;
				vec2 iris = p - (side > 0.0 ? vec2(96.0, 138.0) : vec2(1369.0, 200.0));
				iris.y -= side * 0.18 * iris.x;
				iris /= vec2(40.0, 22.0);
				float gaze = sin(1.03 * t - 0.25) * (1.0 - smoothstep(0.18, 1.0, dot(iris, iris)));
				shift = vec2(8.0 * side, -3.2) * gaze;
			}
			// 掠過左邊石牆的餘光沿拱門斷開。
			float distance_y = abs(p.y - 128.0 - (1024.0 - p.x) * (0.138 + slope));
			float wall = 1.0 - smoothstep(140.0, 158.0, p.x);
			wall += ocean_band(p.x, 198.0, 314.0, 22.0) * smoothstep(191.0, 217.0, p.y);
			wall *= 1.0 - smoothstep(372.0, 428.0, p.y);
			glint = vec3(0.72, 0.40, 0.09) * wall * (1.0 - smoothstep(33.0, 76.0, distance_y));
		}
	}
	vec3 painted = texture(art, uv + shift / size_px).rgb;
	return painted + glint * (scene_id == 6 && p.y < 260.0 ? 1.0 : smoothstep(0.02, 0.38, painted.r));
}
