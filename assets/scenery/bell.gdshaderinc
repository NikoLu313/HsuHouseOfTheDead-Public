// Only the bronze casting, clapper and the free end of the rope are foreground.
// All coordinates are in pixels of belfry.jpg, including in the small preview.
uniform sampler2D bell_mask : filter_linear, repeat_disable;

float bell_alpha(vec2 p) {
	return texture(bell_mask, (p - vec2(336.0,112.0)) / vec2(256.0,320.0)).a;
}

// The original painting has no pixels behind the bell. Extend nearby sky only
// into the uncovered strip. These sample positions never depend on time.
vec3 bell_sky(sampler2D art, vec2 p) {
	vec2 sky;
	if (p.y > 346.0 && p.x > 420.0 && p.x < 477.0) {
		// The knot has a wider silhouette than the rope.
		float center = 451.0 - 0.17 * (p.y - 350.0);
		float radius = 15.0 + 7.0 * (1.0 - smoothstep(356.0,378.0,p.y));
		sky = vec2(p.x + (p.x < center ? -radius : radius), max(357.5,p.y));
	} else if (p.x < 368.0 && p.y > 287.0 && p.y < 344.0) {
		// Behind the lower left lip, the cord leaves only two sky pixels.
		// Use the sky above and below the lip instead of stretching that column.
		vec2 upper = vec2(353.0+(p.x-357.0)*0.48, min(309.0, p.y-5.0));
		upper.x = min(upper.x,352.0+max(0.0,306.0-upper.y)*0.36);
		vec2 lower = vec2(352.0+(p.x-349.0)*0.57, 345.0+(p.y-330.0)*0.30);
		return mix(texture(art,upper/vec2(1440.0,810.0)).rgb,
				texture(art,lower/vec2(1440.0,810.0)).rgb,smoothstep(309.0,334.0,p.y));
	} else if (p.y > 329.0 || (p.x > 505.0 && p.y > 307.0)) {
		sky = p + vec2(p.x < 445.0 ? -4.0 : 7.0, 15.0);
		if (abs(sky.x - 450.0) < 19.0) {
			sky.x = sky.x < 450.0 ? 430.0 : 470.0;
		}
	} else if (p.y < 152.0) {
		sky = p + vec2(p.x < 440.0 ? -5.0 : 5.0, -4.0);
	} else if (p.x < 440.0) {
		// Narrow gap between the rim and the vertical cord at x=342.
		sky = vec2(max(349.0,p.x-13.0),p.y-3.0);
	} else {
		sky = p + vec2(10.0,-3.0);
	}
	return texture(art, sky / vec2(1440.0,810.0)).rgb;
}

vec3 bell_scene(sampler2D art, vec2 p, float t, float strength) {
	vec2 size_px = vec2(1440.0,810.0);
	vec3 fixed_sky = texture(art, p/size_px).rgb;
	const vec2 pivot = vec2(440.0,131.0);
	float phase = 1.86*t + 0.54;
	// Rigid inverse rotation about the iron pin. Limit travel on the cord side.
	float angle = strength*(0.030*sin(phase)-0.016);
	float c = cos(angle);
	float s = sin(angle);
	vec2 arm = p-pivot;
	vec2 source = pivot+vec2(arm.x*c+arm.y*s,arm.y*c-arm.x*s);
	if (p.y > 361.0) {
		float d = smoothstep(361.0,422.0,p.y);
		float lag = strength > 0.5 ? 0.61*d : 0.0;
		float pull = strength*(0.030*sin(phase-lag)-0.016);
		source = mix(source, p+vec2(230.0*pull,0.0),smoothstep(361.0,384.0,p.y));
		source = mix(source,p,d);
	}
	float front = bell_alpha(source);
	if (front < 1.0 && p.y > 142.0) {
		// Clear the original antialiased rim as well, so a stationary dark
		// outline cannot show through when the bell swings away.
		float behind = bell_alpha(p);
		behind = max(behind,max(bell_alpha(p+vec2(2.3,0.0)),bell_alpha(p-vec2(2.3,0.0))));
		behind = max(behind,max(bell_alpha(p+vec2(0.0,2.3)),bell_alpha(p-vec2(0.0,2.3))));
		if (behind > 0.0) {
			fixed_sky = mix(fixed_sky,bell_sky(art,p),behind*smoothstep(142.0,152.0,p.y));
		}
	}
	return mix(fixed_sky,texture(art,source/size_px).rgb,front);
}
