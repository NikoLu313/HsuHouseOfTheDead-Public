// The proofs share a flattened painting with the ropes and window mullions.
// Animate light inside each sheet without resampling the surrounding artwork.
float press_fold(vec2 p, vec2 center, vec2 radius, float slope, float phase) {
	vec2 q = p - center;
	q.y -= slope * q.x;
	q /= radius;
	float mask = 1.0 - smoothstep(0.48, 1.0, dot(q,q));
	return mask * sin(phase + q.x * 2.2 + q.y * 1.3);
}

vec3 press_scene(sampler2D art, vec2 uv, float t, float strength) {
	vec3 ink = texture(art, uv).rgb;
	if (uv.y < 0.26) {
		vec2 p = uv * vec2(1440.0, 810.0);
		float phase = uv.x * 28.0 - 3.45 * t;
		float fold = 0.0;
		if (p.x < 300.0 || p.x > 1140.0) {
			p.x = min(p.x, 1440.0 - p.x);
			fold = press_fold(p, vec2(105,103), vec2(14,22), 0.45, phase)
				 + press_fold(p, vec2(151,126), vec2(13,21), 0.45, phase)
				 + press_fold(p, vec2(197,147), vec2(11,18), 0.40, phase)
				 + press_fold(p, vec2(237,161), vec2(10,16), 0.35, phase)
				 + press_fold(p, vec2(275,173), vec2(10,15), 0.28, phase);
		} else {
			fold = press_fold(p, vec2(498,111), vec2(48,23), 0.17, phase)
				 + press_fold(p, vec2(940,113), vec2(65,29), -0.17, phase);
		}
		ink *= 1.0 + 0.095 * strength * fold;
	}
	if (strength > 0.5 && uv.x > 0.64 && uv.x < 0.85) {
		vec2 oven = uv-vec2(0.713,0.405);
		float pulse = 0.68+0.18*sin(6.4*t)+0.09*sin(12.2*t)+0.05*cos(19.0*t);
		if (abs(oven.y) < 0.11) {
			float halo = max(0.0,1.0-length(oven*vec2(13.0,9.1)));
			float heat = sin(oven.x*251.0+t*5.0)+0.58*sin(oven.x*417.0-t*7.2);
			float tip = smoothstep(-0.062,-0.009,oven.y+0.015*heat);
			ink += vec3(0.48,0.31,0.064)*halo*pulse*(0.44+1.31*tip);
		}
		if (uv.y > 0.49) {
			// Only reflect fire on the illuminated stone.
			float ripple = 0.54+0.46*sin(uv.y*189.0-5.8*t+sin(uv.x*89.0));
			ink += vec3(0.36,0.19,0.03)*ripple*pulse*smoothstep(0.31,0.76,ink.r)*
					(1.0-smoothstep(0.022,0.084,abs(oven.x)));
		}
	}
	return ink;
}
