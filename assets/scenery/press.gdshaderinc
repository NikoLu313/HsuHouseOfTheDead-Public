vec3 press_scene(sampler2D art, vec2 uv, float t, float strength) {
	vec2 at = uv;
	float shadow = 0.0;
	if (uv.y < 0.39) {
		// Pin the top edge to the two clips. A draft travels down the line of proofs.
		float x = uv.x;
		float edge_x = min(x,1.0-x);
		float gust = x*28.0-3.45*t;
		float flap = sin(gust)+0.29*sin(1.88*gust);
		float paper = 0.0;
		if (x > 0.234 && x < 0.371) {
			float y = uv.y-(x-0.30)*0.32;
			paper = smoothstep(0.112,0.19,y)*(1.0-smoothstep(0.214,0.244,y))*
					(1.0-smoothstep(0.054,0.068,abs(x-0.301)));
		} else if (x > 0.604 && x < 0.8) {
			float y = uv.y+(x-0.695)*0.31;
			paper = smoothstep(0.097,0.236,y)*(1.0-smoothstep(0.254,0.274,y))*
					(1.0-smoothstep(0.08,0.095,abs(x-0.699)));
		} else if (edge_x < 0.15) {
			float y = uv.y-edge_x*1.32;
			paper = smoothstep(0.053,0.136,y)*(1.0-smoothstep(0.166,0.211,y))*
					(1.0-smoothstep(0.126,0.15,edge_x));
		}
		at.y += paper*strength*(0.013*flap+0.004);
		at.x += paper*strength*0.0045*cos(gust);
		shadow = paper*strength*(0.15*cos(gust)+0.045);
	}
	vec3 ink = texture(art,at).rgb*(1.0-shadow);
	if (strength > 0.5 && uv.x > 0.64 && uv.x < 0.85) {
		vec2 oven = uv-vec2(0.761,0.575);
		float pulse = 0.68+0.18*sin(6.4*t)+0.09*sin(12.2*t)+0.05*cos(19.0*t);
		if (abs(oven.y) < 0.11) {
			float halo = max(0.0,1.0-length(oven*vec2(13.0,9.1)));
			float heat = sin(oven.x*251.0+t*5.0)+0.58*sin(oven.x*417.0-t*7.2);
			float tip = smoothstep(-0.062,-0.009,oven.y+0.015*heat);
			ink += vec3(0.48,0.31,0.064)*halo*pulse*(0.44+1.31*tip);
		}
		if (uv.y > 0.69) {
			// Only reflect fire on the illuminated stone.
			float ripple = 0.54+0.46*sin(uv.y*189.0-5.8*t+sin(uv.x*89.0));
			ink += vec3(0.36,0.19,0.03)*ripple*pulse*smoothstep(0.41,0.82,ink.r)*
					(1.0-smoothstep(0.022,0.084,abs(oven.x)));
		}
	}
	return ink;
}
