// Gatehouse artwork in original 1440 × 810 pixels. Keep fire, cloth and
// foliage separate so moving a flame cannot move the image behind it.
float gate_leaf_cluster(vec2 pos, vec2 center, vec2 radii) {
	vec2 d = (pos-center)/radii;
	return 1.0-smoothstep(0.38,1.0,dot(d,d));
}

vec3 gate_canopy(sampler2D art, vec3 ink, vec2 p, float t, float strength) {
	// The trunk, the fork and the turret are outside these branch tips.
	float tips = max(gate_leaf_cluster(p,vec2(342.0,183.0),vec2(110.0,49.0)),
			gate_leaf_cluster(p,vec2(222.0,273.0),vec2(74.0,43.0)));
	tips = max(tips,gate_leaf_cluster(p,vec2(389.0,99.0),vec2(93.0,55.0)));
	tips = max(tips,gate_leaf_cluster(p,vec2(623.0,44.0),vec2(152.0,57.0)));
	tips = max(tips,gate_leaf_cluster(p,vec2(56.0,53.0),vec2(69.0,85.0)));
	if (tips > 0.0) {
		float gust = 1.89*t - 0.011*p.x + 0.023*p.y;
		float flutter = 3.14*t + 0.041*p.x + 0.016*p.y;
		vec2 wave = vec2(2.32*sin(gust)+0.69*sin(flutter),1.24*cos(gust)+0.52*cos(flutter));
		vec3 moved = texture(art,(p+wave*tips*strength)/vec2(1440.0,810.0)).rgb;
		float red = max(ink.r-max(ink.b,ink.g),moved.r-max(moved.g,moved.b));
		ink = mix(ink,moved,smoothstep(0.012,0.091,red));
	}
	return ink;
}

// One drifting leaf turns edge-on as it tumbles. The folded surfaces catch
// different amounts of moonlight. It fades into the low mist before the path.
vec3 gate_leaf(vec3 ink, vec2 p, float age, vec2 start, float seed) {
	float turn = age*13.4+seed;
	vec2 center = start+vec2(121.0*age+27.0*(sin(turn)-sin(seed)),
			243.0*age-7.0*sin(turn*1.5));
	vec2 d = p-center;
	if (max(abs(d.x),abs(d.y)) < 13.0) {
		float a = 0.95*sin(turn+1.1)+0.62*turn;
		vec2 u = vec2(cos(a),sin(a));
		vec2 v = vec2(dot(d,u),dot(d,vec2(-u.y,u.x)));
		v.y /= 0.28+0.72*abs(sin(turn+1.3));
		float w = max(0.0,1.0-abs(v.x)/9.6);
		float blade = 4.8*w+1.35*sin(1.43*v.x)*w;
		float cover = 1.0-smoothstep(-0.45,0.65,max(abs(v.y+0.64*sin(v.x*0.43))-blade,abs(v.x)-9.6));
		vec3 color = mix(vec3(0.36,0.048,0.035),vec3(0.93,0.258,0.068),
				0.23+0.20*cos(turn)+0.53*smoothstep(-0.6,0.6,v.y));
		float fade = smoothstep(0.0,0.065,age)*(1.0-smoothstep(0.83,1.0,age));
		ink = mix(ink,color,cover*fade);
	}
	return ink;
}

vec3 gate_banner(sampler2D art, vec3 ink, vec2 p, float t, float strength) {
	bool left = p.x < 720.0;
	bool inner = (left ? p.x : 1440.0-p.x) > 430.0;
	vec2 pin = left ? (inner ? vec2(495.0,134.0) : vec2(304.0,253.0)) :
			(inner ? vec2(957.0,134.0) : vec2(1140.0,253.0));
	vec2 cloth = p-pin;
	float width = inner ? 26.0 : 13.0;
	// The two banners directly behind the flames stay pinned all the way
	// down. Only a slow change in shading travels over their upper folds.
	float height = inner ? 175.0 : 99.0;
	if (abs(cloth.x) > width || cloth.y < 0.0 || cloth.y > height) {
		return ink;
	}
	float wind = 1.73*t - pin.x*0.0063 - cloth.y*0.032;
	float fabric = (1.0-smoothstep(width-7.0,width,abs(cloth.x)))*
			smoothstep(1.0,34.0,cloth.y)*(1.0-smoothstep(height-18.0,height,cloth.y));
	float fold = 0.19*sin(wind+cloth.x*0.204)+0.09*cos(wind*1.41+cloth.x*0.30);
	if (!inner) {
		float reach = fabric*smoothstep(0.0,96.0,cloth.y);
		vec2 offset = vec2(3.1*sin(wind)+0.60*sin(1.61*wind),1.24*cos(wind+cloth.x*0.094));
		ink = texture(art,(p+offset*strength*reach)/vec2(1440.0,810.0)).rgb;
	}
	return ink*(1.0+fold*fabric*strength);
}

vec3 gate_brazier(vec3 ink, vec2 p, float t, float strength) {
	bool left = p.x < 720.0;
	vec2 d = p-vec2(left ? 560.0 : 890.0,368.0);
	if (p.y > 426.0) { d.x = p.x - (left ? 516.8 : 846.8); }
	if (abs(d.x) > 66.0) {
		return ink;
	}
	float clock = t*(left ? 1.0 : 1.119)+(left ? 0.0 : 7.25);
	float pulse = 0.55*sin(clock*6.3)+0.30*sin(clock*9.7+0.6)+0.15*sin(clock*16.1);
	if (p.y > 426.0 && strength > 0.5) {
		// Change only existing gold reflections between the paving stones.
		float reflection = smoothstep(0.21,0.63,ink.r-ink.b)*(1.0-smoothstep(20.0,62.0,abs(d.x)));
		reflection *= 1.0-smoothstep(665.0,795.0,p.y);
		ink *= 1.0+reflection*(0.25*pulse+0.10*sin(p.y*0.41-clock*5.0));
	} else if (p.y > 299.0 && p.y < 368.0) {
		// The flame is drawn over a stationary painting. Never offset the basket,
		// the pointed hem above it, or the wall. Independent jets rise from the rim.
		float h = -d.y;
		float glow = max(0.0,1.0-length(vec2(d.x*0.021,h*0.023)));
		ink *= 1.0+(0.27*pulse-0.10)*glow*strength;
		if (h < 38.0 && abs(d.x) < 29.0) {
			float fire = 0.0;
			for (int i=0; i<3; i++) {
				float jet = float(i)-1.0;
				float beat = clock*(7.2+jet*1.78)+jet*4.09;
				float height = 26.0-8.0*abs(jet)+6.7*sin(beat)+3.3*cos(beat*1.63);
				float rise = clamp(h/height,0.0,1.0);
				float bend = (3.6*sin(beat-0.13*h)+2.0*cos(beat*0.71))*rise;
				float dist = abs(d.x-jet*10.0-bend);
				float width = (1.0-rise)*(8.0+1.5*sin(beat*1.9));
				fire = max(fire,(1.0-smoothstep(0.3,width+1.0,dist))*(1.0-smoothstep(0.80,1.0,rise)));
			}
			ink = mix(ink,vec3(1.0,0.94,0.52)+fire*vec3(0.0,0.06,0.45),fire*strength);
		}
		if (strength > 0.5) {
			for (int i=0; i<3; i++) {
				float seed = float(i)*1.715;
				float age = fract(clock*(0.72+0.14*float(i))+seed);
				vec2 q = vec2(d.x-13.0*sin(seed*3.9+age*4.8)-9.0*age,h-13.0-59.0*age);
				q.y *= 0.53;
				ink += vec3(1.0,0.53,0.104)*(1.0-smoothstep(0.46,2.1,length(q)))*(1.0-age);
			}
		}
	}
	return ink;
}

vec2 gate_art_uv(vec2 uv) {
	vec2 sample_uv = uv;
	sample_uv.x += 0.03 * smoothstep(0.035,0.261,uv.x)*(1.0-smoothstep(0.71,0.855,uv.x))*(1.0-smoothstep(0.524,0.531,uv.y));
	return sample_uv;
}

vec3 gate_scene(sampler2D art, vec2 uv, float t, float strength) {
	vec2 sample_uv = gate_art_uv(uv);
	vec3 ink = texture(art,sample_uv).rgb;
	vec2 p = sample_uv*vec2(1440.0,810.0);
	if (p.x < 780.0 && p.y < 320.0) {
		ink = gate_canopy(art,ink,p,t,strength);
	}
	if (p.y > 130.0 && p.y < 426.0) {
		ink = gate_banner(art,ink,p,t,strength);
	}
	if (p.y > 299.0) {
		ink = gate_brazier(ink,p,t,strength);
		if (p.y < 426.0) {
			vec2 delta = (p - vec2(p.x < 720.0 ? 560.0 : 890.0,356.0))/vec2(112.0,85.0);
			ink += vec3(0.145,0.055,0.008)*max(0.0,1.0-dot(delta,delta))*smoothstep(299.0,335.0,p.y);
		}
	}
	if (strength > 0.5 && p.x < 505.0 && p.y < 455.0) {
		ink = gate_leaf(ink,p,fract(t*0.194+0.08),vec2(305.0,84.0),1.26);
		ink = gate_leaf(ink,p,fract(t*0.159+0.57),vec2(174.0,125.0),3.72);
	}
	return ink;
}
