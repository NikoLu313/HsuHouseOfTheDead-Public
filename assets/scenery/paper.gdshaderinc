float paper_leaf_cluster(vec2 pos, vec2 center, vec2 radius) {
	vec2 d = (pos-center)/radius;
	return 1.0-smoothstep(0.18,1.0,dot(d,d));
}

// Keep the roof hooks stationary. The knot and the fringe trail the pendulum.
vec3 paper_ferry(sampler2D art, vec2 uv, float t, float strength, float event) {
	vec2 at = uv;
	float swing = sin(1.94*t - 0.65) + 0.13*sin(3.88*t - 1.1);
	float tilt = (0.128*swing + 0.069)*strength;
	vec2 p = (uv - vec2(0.8759, 0.168)) * vec2(1.77778, 1.0);
	if (uv.x > 0.78 && uv.y < 0.38) {
		float a = tilt * smoothstep(0.0,0.038,p.y)*(1.0-smoothstep(0.901,0.92,uv.x));
		at += (vec2(p.x*cos(a)+p.y*sin(a), p.y*cos(a)-p.x*sin(a))-p) * vec2(0.5625,1.0);
		at.x += 0.0065*strength*sin(2.8*t-1.9)*smoothstep(0.293,0.336,uv.y);
		at.y += 0.004*strength*smoothstep(0.889,0.909,at.x)*(1.0-smoothstep(0.905,0.92,uv.x))*sin(4.1*t-95.0*at.x);
	}
	vec3 ink = texture(art,uv).rgb;
	vec2 grid = vec2(1440.0,810.0);
	if (uv.x > 0.82 && uv.x < 0.932 && uv.y > 0.168 && uv.y < 0.37) {
		// Exposed fog is fixed in world coordinates, independent of the pendulum.
		vec2 pos = uv*grid;
		float old = region_alpha(pos);
		float moving = region_alpha(at*grid)*step(0.82,at.x)*step(0.17,at.y);
		vec3 left = texture(art,vec2(uv.x-0.010,uv.y)).rgb;
		vec3 right = texture(art,vec2(uv.x+0.010,uv.y)).rgb;
		vec3 fog = texture(art,vec2(uv.x-0.101,uv.y)).rgb;
		vec3 under = mix(fog+vec3(0.126,0.062,0.037),
				mix(left,right,smoothstep(1255.0,1268.0,pos.x)),smoothstep(226.0,235.0,pos.y));
		ink = mix(mix(ink,under,old),texture(art,at).rgb,moving);
	}
	if (uv.x > 0.17 && uv.x < 0.42 && uv.y > 0.12 && uv.y < 0.32) {
		// Follow the three branch tips and the smaller crown above the left eave.
		vec2 size_px = vec2(1671.0,941.0);
		vec2 pos = uv*size_px;
		float crown = paper_leaf_cluster(pos,vec2(497.0,165.0),vec2(77.0,45.0));
		float bough = paper_leaf_cluster(pos,vec2(581.0,200.0),vec2(50.0,47.0));
		float tip = paper_leaf_cluster(pos,vec2(639.0,254.0),vec2(52.0,35.0));
		float rear = paper_leaf_cluster(pos,vec2(356.0,182.0),vec2(62.0,29.0));
		float flex = max(max(crown,0.78*bough),max(0.88*tip,0.52*rear));
		if (flex > 0.0) {
			// A gust travels rightward. Outstretched twigs nod more than the crown.
			float wind = sin(2.17*t-0.011*(pos.x-497.0)-0.52);
			float flutter = strength > 0.5 ? sin(4.67*t+0.048*pos.y-0.042*pos.x) : 0.0;
			vec2 drift = vec2(5.1*wind+flutter, (0.7+2.6*tip+1.1*bough)*wind+0.8*flutter);
			vec3 swayed = texture(art,uv+drift*flex*strength/size_px).rgb;
			// Keep the pale wash between branches fixed as dark leaf edges pass over it.
			float leaves = 1.0-smoothstep(0.15,0.215,min(ink.g,swayed.g));
			ink = mix(ink,swayed,leaves);
		}
	}
	float light = 0.71+0.24*sin(3.88*t)+0.05*sin(8.6*t);
	// The halo follows the body, never the independently swaying fringe.
	vec2 lamp = (uv-vec2(0.875-0.051*sin(tilt),0.259))*vec2(16.0,14.5);
	ink += vec3(0.22,0.105,0.032)*light*strength*max(0.0,1.0-dot(lamp,lamp));
	if (strength > 0.5 && uv.x > 0.64 && uv.y > 0.536) {
		// Reflected scales swim away from the light. No stonework is displaced.
		float v = uv.y-0.536;
		float wave = sin(v*183.0-t*4.0)+0.52*sin(v*339.0+t*5.8);
		float x = uv.x-0.877+0.054*tilt+wave*(0.002+v*0.022);
		float streak = 1.0-smoothstep(0.0,0.012+0.04*v,abs(x));
		ink += vec3(0.33,0.164,0.045)*streak*light*(0.57+0.31*wave)*
				smoothstep(0.0,0.024,v)*(1.0-smoothstep(0.16,0.38,v));
		float swim = 0.5+0.5*sin(t*1.48-1.48);
		vec2 mirror = vec2(x+0.119*swim+0.049*event,v-0.135-0.046*swim);
		if (abs(mirror.x) < 0.058 && abs(mirror.y) < 0.058) {
			vec2 fish_uv = vec2(0.875,0.245)+mirror*vec2(0.94,-0.96);
			fish_uv.y += smoothstep(0.0,0.032,mirror.x)*0.012*sin(6.8*t+mirror.x*124.0);
			vec3 scales = texture(art,fish_uv).rgb;
			float body = smoothstep(0.06,0.23,scales.r-scales.g);
			float fade = 1.0-smoothstep(0.031,0.057,length(mirror));
			ink += scales*body*fade*(0.36+0.18*wave+0.34*event);
		}
	}
	return ink;
}

vec3 paper_alley(sampler2D art, vec2 uv, float t, float strength, float event) {
	vec2 at = uv;
	float fold = 0.0;
	if (uv.y < 0.307 && (uv.x < 0.135 || uv.x > 0.90)) {
		// The four silhouettes rotate from the string above their heads.
		bool left = uv.x < 0.5;
		bool outer = uv.x < 0.075 || uv.x > 0.953;
		vec2 hook = left ? (outer ? vec2(0.0517,0.153) : vec2(0.0988,0.186)) :
				(outer ? vec2(0.973,0.170) : vec2(0.932,0.196));
		vec2 p = (uv-hook) * vec2(1.77778,1.0);
		float swing = 0.169*sin(t*(outer ? 2.67 : 3.06)+(left ? 0.0 : 0.94)+(outer ? -0.62 : 1.48));
		float a = strength*(swing+0.043*sin(t*1.91)) + (left || outer ? 0.0 : 0.12*event);
		float band = (1.0-smoothstep(0.032,0.040,abs(p.x)))*smoothstep(-0.005,0.012,p.y);
		band *= 1.0-smoothstep(0.109,0.13,p.y);
		at += (vec2(p.x*cos(a)+p.y*sin(a),p.y*cos(a)-p.x*sin(a))-p)*vec2(0.5625,1.0)*band;
	} else if (uv.y > 0.32 && uv.y < 0.46) {
		float x = uv.x < 0.5 ? 0.226 : 0.693;
		float hem = smoothstep(0.339,0.396,uv.y)*(1.0-smoothstep(0.404,0.452,uv.y))*
				(1.0-smoothstep(0.038,0.059,abs(uv.x-x)));
		float gust = 3.35*t-uv.x*66.0+uv.y*13.0;
		at.y += strength*hem*(0.012*sin(gust)+0.004*sin(2.1*gust+1.2));
		fold = 0.32*cos(gust)*hem*strength;
	}
	vec3 ink = texture(art,at).rgb*(1.0+fold);
	if (strength > 0.5 && uv.y < 0.315) {
		float shade = 1.0-smoothstep(0.0,0.064,abs(uv.x-0.08-0.068*sin(t*1.46)));
		ink *= 1.0-0.34*shade*smoothstep(0.12,0.18,uv.y)*(1.0-smoothstep(0.258,0.307,uv.y));
		vec2 face = (at-vec2(0.932,0.207))*vec2(150.0,88.0);
		ink *= 1.0-0.82*event*(1.0-smoothstep(0.28,1.0,length(face)));
	}
	return ink;
}

vec3 paper_shrine(sampler2D art, vec2 uv, float t, float strength, float event) {
	vec2 at = uv;
	float side = sign(uv.x-0.5);
	float dx = abs(uv.x-0.5);
	float wind = sin(t*2.83-uv.y*22.4+side*0.49)+0.32*sin(t*4.9-uv.y*35.0);
	float tail = smoothstep(0.264,0.408,uv.y)*(1.0-smoothstep(0.446,0.484,uv.y));
	float ribbon = tail*smoothstep(0.151,0.166,dx)*(1.0-smoothstep(0.184,0.212,dx));
	at.x += 0.011*strength*ribbon*wind;
	at.y += 0.009*strength*ribbon*sin(t*3.85+dx*80.0);
	vec3 ink = texture(art,uv).rgb;
	if (ribbon > 0.0) {
		vec2 grid = vec2(1440.0,810.0);
		vec2 page = vec2(0.0,400.0);
		vec3 cloth = texture(art,at).rgb;
		// Red fibre coverage excludes the lattice visible between the frayed strips.
		float old = region_alpha(uv*grid+page)*smoothstep(0.012,0.052,ink.r-ink.g);
		float moving = region_alpha(at*grid+page)*smoothstep(0.012,0.052,cloth.r-cloth.g);
		vec3 recess = texture(art,vec2(0.5+side*0.127,uv.y)).rgb;
		ink = mix(mix(ink,recess,old),cloth*(1.0+ribbon*strength*(0.20+0.21*wind)),moving);
	}
	if (strength > 0.5 && dx < 0.305 && uv.y > 0.24) {
		// A pair of eddies pulls glowing ash towards the central threshold.
		float height = uv.y-0.49;
		float lift = t*0.31;
		vec2 q = vec2((dx+0.041*sin(height*13.0+t*1.8+side))*14.0,uv.y*7.0);
		q += vec2(lift*1.6,lift*1.7)+side*4.22;
		float seed = fract(sin(dot(floor(q),vec2(13.73,42.13)))*2142.63);
		vec2 flake = fract(q)-0.5+0.19*sin(vec2(2.1,2.73)*t+seed*15.0);
		float twirl = t*3.55+seed*28.0;
		vec2 fleck = vec2(flake.x*cos(twirl)+flake.y*sin(twirl),flake.y*cos(twirl)-flake.x*sin(twirl));
		float d = length(fleck*vec2(1.0,1.1+1.8*abs(cos(twirl))));
		float burn = (1.0-smoothstep(0.019,0.057,d))+0.20*(1.0-smoothstep(0.035,0.26,d));
		float fade = smoothstep(0.27,0.428,uv.y)*(1.0-smoothstep(0.8,0.99,uv.y));
		fade *= (1.0-smoothstep(0.17,0.30,dx))*smoothstep(0.008,0.064,dx+0.10*height);
		ink += vec3(0.94,0.63,0.37)*burn*fade*step(0.31,seed)*(0.73+event);
		vec2 smoke = vec2(uv.x-0.50-0.017*sin(uv.y*30.0+t*2.25),uv.y-0.472);
		float wisp = 1.0-smoothstep(0.003,0.026,abs(smoke.x));
		float glow = max(0.0,1.0-length(smoke*vec2(13.0,8.0)));
		ink += vec3(0.21,0.108,0.058)*glow*(wisp+0.32)*(0.68+0.3*sin(t*3.6)+event);
	}
	return ink;
}

vec3 paper_scene(sampler2D art, vec2 uv, int place, float t, float strength, float event) {
	if (place == 0) {
		return paper_ferry(art, uv, t, strength, event);
	}
	if (place == 1) {
		return paper_alley(art, uv, t, strength, event);
	}
	return paper_shrine(art, uv, t, strength, event);
}
