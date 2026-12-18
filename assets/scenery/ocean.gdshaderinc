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
			vec2 art_px = uv*vec2(1440.0,810.0);
			if (art_px.y < 130.0 && art_px.x > 1110.0 && art_px.x < 1366.0) {
				vec2 swim = vec2(20.0*sin(1.32*t-0.35),5.0*sin(2.31*t-14.0*uv.x)+
						1.3*sin(7.1*t-0.127*p.x));
				vec2 source = art_px + swim;
				vec3 still = texture(art,uv).rgb;
				vec3 school = texture(art,source/vec2(1440.0,810.0)).rgb;
				// Estimate the blue water on both sides of the school, along the light shafts.
				float mid = 102.0-0.19*(art_px.x-1150.0);
				float top = max(49.0,mid-35.0);
				float bottom = min(126.0,mid+46.0);
				float ray = 0.64*(1.0-smoothstep(1170.0,1290.0,art_px.x));
				float upper_x = max(1119.0,art_px.x+(top-art_px.y)*ray);
				float lower_x = art_px.x+(bottom-art_px.y)*ray;
				vec3 above = texture(art,vec2(upper_x,top)/vec2(1440.0,810.0)).rgb;
				vec3 below = texture(art,vec2(lower_x,bottom)/vec2(1440.0,810.0)).rgb;
				vec3 water = mix(above,below,smoothstep(top,bottom,art_px.y));
				// Keep low-contrast shafts in place between fish, including at the matte edge.
				float old = region_alpha(art_px)*max(smoothstep(0.072,0.113,still.b-still.g),
						smoothstep(0.31,0.415,still.g));
				float moving = region_alpha(source)*max(smoothstep(0.092,0.138,school.b-school.g),
						smoothstep(0.33,0.455,school.g));
				return mix(mix(still,water,old),school,moving);
			}
			if (uv.y < 0.063) {
				float current = 1.0-smoothstep(0.024,0.063,uv.y);
				float ripple = sin(0.031*p.x+2.2*t+sin(p.y*0.049))+0.5*sin(0.054*p.x-3.1*t);
				shift += vec2(4.5*ripple,2.7*sin(0.025*p.x+1.8*t))*current;
			}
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
		if (p.y > 196.0 && ((p.x > 485.0 && p.x < 615.0) || (p.x > 1018.0 && p.x < 1150.0))) {
			float side = p.x < 800.0 ? 1.0 : -1.0;
			float fold = side > 0.0 ? p.x - 485.0 : 1150.0 - p.x;
			float drop = (p.y - 196.0) / 170.0;
			float hem = (side > 0.0 ? 127.0 : 120.0) - 78.0 * drop * drop;
			float cloth = ocean_band(fold, 24.0, hem, 21.0) * ocean_band(p.y, 225.0, 296.0, 28.0);
			float wave = 1.8 * t - 0.017 * (p.y - 360.0) + side * 0.5;
			shift = vec2(9.0 * side * sin(wave), 4.5 * cos(wave + 0.044 * fold)) * cloth * strength;
			if (cloth > 0.0) {
				vec3 still = texture(art,uv).rgb;
				vec3 fabric = texture(art,(p+shift)/size_px).rgb;
				// Purple velvet and gold fringe only. Keep the cyan stone between folds still.
				float old = region_alpha(p)*smoothstep(0.0,0.045,still.r-still.g*0.74);
				float moving = region_alpha(p+shift)*smoothstep(0.0,0.045,fabric.r-fabric.g*0.74);
				vec3 behind = texture(art,vec2(654.0+0.24*fold,258.0+0.36*(p.y-220.0))/size_px).rgb;
				behind = mix(vec3(0.012,0.054,0.098),behind,0.085);
				return mix(mix(still,behind,old),fabric,moving);
			}
		}
		// 左上水母。傘緣收縮時上浮，觸鬚稍後才順著水流彎曲。
		vec2 bell = (p - vec2(351.0, 48.0)) * 1.6;
		if (abs(bell.x) < 44.0 && bell.y > -44.0 && bell.y < 84.0) {
			float pulse = 2.08 * t;
			float weight = ocean_band(bell.x, -31.0, 24.0, 12.0);
			weight *= ocean_band(bell.y, -26.0, 66.0 + 0.45 * min(0.0, bell.x), 17.0);
			float trail = smoothstep(5.0, 62.0, bell.y);
			float squeeze = 0.108 * cos(pulse) * (1.0 - trail);
			shift.x = bell.x * squeeze + 3.8 * sin(pulse * 0.63) + 5.0 * trail * sin(pulse - 0.069 * bell.y);
			shift.y = 7.5 * sin(pulse) - bell.y * squeeze;
			shift *= weight * strength / 1.6;
		}
		if (full_motion && p.y > 176.0 && (p.x < 307.0 || p.x > 1133.0)) {
			// 包廂欄杆分段反光，水面和舞臺腳保持靜止。
			float rail_x = min(p.x, 1440.0 - p.x);
			float rail_y = p.y - 220.0 - 0.23 * rail_x;
			float spot = rail_x - 149.0 - 146.0 * sin(1.12 * t + (p.x < 720.0 ? -0.8 : 0.9));
			float shine = ocean_band(rail_y, -11.0, 20.0, 14.0) * (1.0 - smoothstep(3.0, 52.0, abs(spot)));
			glint = vec3(0.28, 0.57, 0.73) * shine * (1.0 - smoothstep(180.0, 235.0, rail_x));
		}
		// 前景水母跨過包廂，只改變藍紫色發光區，避免拉動欄杆。
		float near_jelly = 1.0 - smoothstep(0.7, 1.0, length((p-vec2(220.0,181.0))/vec2(81.0,64.0)));
		if (near_jelly > 0.0) {
			vec3 tint = texture(art,uv).rgb;
			glint += vec3(0.09,0.19,0.30)*near_jelly*(0.5+0.5*sin(t*2.08))*strength*smoothstep(0.30,0.85,tint.b);
		}
	} else if (scene_id == 8 && p.y < 440.0) {
		// Rotate the light around the aperture. The painted sea and masonry stay in place.
		float slope = 0.146 * strength * sin(1.03 * t);
		if (p.x > 528.0 && p.x < 991.0 && p.y > 53.0 && p.y < 340.0) {
			float span = 991.0 - p.x;
			float axis = p.y - 133.0 - span*0.138;
			float radius = 8.0 + span*0.113;
			float edge = 3.0 + span*0.035;
			vec3 still = texture(art,uv).rgb;
			float old = 1.0-smoothstep(radius+0.25*edge, radius+edge*1.55, abs(axis));
			float beam = 1.0-smoothstep(radius-edge, radius+edge, abs(axis-span*slope));
			float fade = smoothstep(528.0,850.0,p.x);
			float apron = radius + edge*1.38;
			float center = p.y-axis;
			vec3 upper = texture(art,vec2(p.x+0.17*apron,center-apron)/size_px).rgb;
			vec3 lower = texture(art,vec2(min(962.0,p.x-0.17*apron),center+apron)/size_px).rgb;
			vec3 water = mix(upper,lower,smoothstep(-apron,apron,axis));
			float coverage = old*smoothstep(553.0,673.0,p.x);
			vec3 sea = mix(still,water,coverage);
			float energy = beam*fade*(1.0-0.36*span/460.0);
			vec3 lamp = mix(vec3(0.93,0.58,0.17),vec3(1.0,0.91,0.51),smoothstep(650.0,978.0,p.x));
			float aperture = 1.0-smoothstep(984.0,991.0,p.x);
			aperture *= 1.0-smoothstep(151.0,155.0,p.y)*smoothstep(955.0,967.0,p.x);
			return mix(still,mix(sea,lamp,energy),aperture);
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
