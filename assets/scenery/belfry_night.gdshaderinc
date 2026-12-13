// A small flock seen from below. Rotate each silhouette with the bank and
// foreshorten each outer wing as it folds. Coordinates in local artwork pixels.
float belfry_bat(vec2 d, float beat, float bank) {
	float c = cos(bank);
	float s = sin(bank);
	vec2 q = vec2(c*d.x+s*d.y,c*d.y-s*d.x);
	float x = abs(q.x);
	float body = 1.0-smoothstep(0.68,1.09,length(q*vec2(0.38,0.185)));
	float ear = 1.0-smoothstep(-0.22,0.65,max(abs(x-1.88)-0.66-0.22*(q.y+5.6),abs(q.y+4.7)-1.84));
	float flap = sin(beat);
	float wrist = 9.5+1.32*cos(beat);
	float span = 22.0-3.3*abs(flap)+1.23*sin(beat-0.77);
	float upper = clamp(x/wrist,0.0,1.0);
	float outer = clamp((x-wrist)/(span-wrist),0.0,1.0);
	float bend = (-4.1+6.4*flap)*upper + outer*(5.1*sin(beat-0.84)-2.3);
	float leading = bend-2.78-1.86*sin(upper*3.14159)+2.78*outer*outer;
	float web = abs(sin(x*0.50))*(1.0-outer)*3.1;
	float trailing = bend+(5.83-1.04*upper)*(1.0-outer)-web;
	float wing = 1.0-smoothstep(-0.54,0.69,max(max(leading-q.y,q.y-trailing),x-span));
	return max(max(ear,body),wing);
}

vec3 belfry_flight(vec3 ink, vec2 p, float t) {
	// Cross only the open central arch. The first pass starts in front of the moon.
	float progress = fract(0.402+t/8.1);
	float lead = 1180.0-788.0*progress;
	float coverage = 0.0;
	for (int i=0;i<5;i++) {
		float n = float(i);
		float x = lead+n*43.5+9.0*sin(1.93*t+n*3.02);
		float radius = 1.14-0.115*n;
		if (abs(p.x-x) < 29.0) {
			float altitude = 140.0+0.105*(x-868.0)+29.0*sin(n*2.93+0.14)+
					17.0*sin(1.29*t+n*1.8)+3.2*sin(4.56*t+n*1.3);
			float beat = t*(13.3+1.1*n)+n*4.93;
			vec2 d = p-vec2(x,altitude);
			if (abs(d.y) < 28.0) {
				float bank = 0.19*sin(1.29*t+n*1.8)+0.07;
				coverage = max(coverage,belfry_bat(d/radius,beat,bank)*(0.95-n*0.039));
			}
		}
	}
	float gap = smoothstep(707.0,746.0,p.x)*(1.0-smoothstep(1109.0,1157.0,p.x));
	gap *= smoothstep(47.0,92.0,p.y)*(1.0-smoothstep(213.0,246.0,p.y));
	return mix(ink,vec3(0.039,0.023,0.059),coverage*gap);
}

vec3 belfry_lights(vec3 ink, vec2 p, float t) {
	bool left = p.x < 720.0;
	vec2 lamp = p-vec2(left ? 117.0 : 1334.0,314.0);
	float time_s = t*(left ? 1.0 : 1.086)+(left ? 0.0 : 4.36);
	float flutter = 0.56*sin(4.52*time_s)+0.25*sin(7.91*time_s)+0.19*cos(12.1*time_s);
	if (abs(lamp.x) < 99.0 && abs(lamp.y) < 118.0) {
		// Shade only illuminated panes and their spill. The metal stays rigid.
		float heat = smoothstep(0.08,0.53,ink.r-ink.b);
		float halo = 1.0-smoothstep(0.17,1.0,length(lamp/vec2(98.0,117.0)));
		ink *= 1.0+heat*halo*(0.32*flutter-0.057);
		vec2 core = (lamp+vec2(3.0*sin(time_s*4.9),7.0*flutter))/vec2(26.0,33.0);
		ink += vec3(0.107,0.155,0.088)*max(0.0,1.0-dot(core,core))*heat;
	}
	if (p.y > 518.0) {
		float x = left ? p.x-219.0 : p.x-1248.0;
		float shimmer = 0.24*flutter+0.12*sin(0.21*p.y+0.059*x-3.9*time_s);
		float gold = smoothstep(0.18,0.62,ink.r-ink.b)*(1.0-smoothstep(25.0,111.0,abs(x)));
		ink *= 1.0+shimmer*gold*(1.0-smoothstep(563.0,725.0,p.y));
	}
	return ink;
}

vec3 belfry_scene(sampler2D art, vec2 uv, float t, float strength) {
	vec2 size_px = vec2(1440.0,810.0);
	vec2 p = uv*size_px;
	if (p.x > 338.0 && p.x < 596.0 && p.y > 120.0 && p.y < 422.0) {
		return bell_scene(art,p,t,strength);
	}
	vec3 ink = texture(art,uv).rgb;
	if (strength > 0.5) {
		if (p.x > 707.0 && p.x < 1157.0 && p.y > 47.0 && p.y < 262.0) {
			// The moon's veil is independent of the still clouds by the bell.
			float moon = 1.0-smoothstep(101.0,129.0,length(p-vec2(869.0,176.0)));
			float drift = p.x-876.0-90.0*sin(0.49*t);
			float bank = p.y-147.0+0.16*drift;
			float veil = castle_band(drift,-77.0,73.0,57.0)*castle_band(bank,-8.0,7.0,19.0);
			vec3 cloud = texture(art,vec2(870.0+drift,277.0+bank)/size_px).rgb;
			ink = mix(ink,min(ink,cloud),0.64*moon*veil);
			ink = belfry_flight(ink,p,t);
		}
		if (p.x < 335.0 || p.x > 1101.0) {
			ink = belfry_lights(ink,p,t);
		}
	}
	return ink;
}
