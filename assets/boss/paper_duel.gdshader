shader_type canvas_item;
render_mode unshaded;

uniform int role;
uniform float clock_s;
uniform float movement;
uniform float pulse;
uniform float warning;
uniform float lunge;
uniform float recoil;
uniform float damage;
uniform float breath;
uniform float intro;
uniform sampler2D inscription : source_color, filter_linear, repeat_disable;
uniform sampler2D paper_piece : filter_linear, repeat_disable;
uniform sampler2D screen_fibres : filter_linear, repeat_disable;
const vec2 PAPER_SIZE = vec2(1672.0, 941.0);

float spot(vec2 p, vec2 center, vec2 radii) {
	vec2 q = (p - center) / radii;
	return exp(-dot(q, q));
}

// 裂口固定在屏風紙上，手影伸縮時不跟動。光從破口內部透出，紙毛和捲邊截住餘光。
vec3 torn_screen(vec2 pixel, vec3 ink) {
	vec2 p = (pixel - vec2(496.0, 208.0)) / vec2(464.0, 388.0);
	if (damage <= 0.0 || any(lessThan(p, vec2(0.0))) || any(greaterThan(p, vec2(1.0)))) {
		return ink;
	}
	vec3 fibre = texture(screen_fibres, p).rgb;
	float opacity = fibre.r;
	if (opacity < 0.01) {
		return ink;
	}
	float at = 4.0 * fibre.b / opacity;
	float open = smoothstep(at, at + 0.19, damage);
	float warmth = clamp(fibre.g / opacity, 0.0, 1.0);
	vec3 edge = mix(vec3(0.105, 0.052, 0.027), vec3(0.90, 0.49, 0.20), smoothstep(0.0, 0.58, warmth));
	vec3 lamp = mix(edge, vec3(1.0, 0.91, 0.65), smoothstep(0.49, 1.0, warmth));
	return mix(ink, lamp, opacity * open);
}

float knuckle(vec2 p, vec2 a, vec2 b, float r) {
	vec2 ab = b - a;
	float along = clamp(dot(p - a, ab) / dot(ab, ab), 0.0, 1.0);
	float w = r * (1.0 - 0.56 * along);
	return 1.0 - smoothstep(w, w + 0.004, length((p - a - along * ab) * vec2(1.6, 1.0)));
}

float shear_mask(vec2 px) {
	return texture(paper_piece, (px - vec2(1050.0, 420.0)) / vec2(125.0, 160.0)).r;
}

// 鳳冠、珠簾和霞帔是一張剪影。背光穿過幕口，兩邊紗簾始終在它前面。
void bridal_shadow(vec2 uv, inout vec3 glow, inout float light) {
	vec2 pos = uv * PAPER_SIZE - vec2(836.0, 232.0);
	if (abs(pos.x) > 180.0 || pos.y < 0.0 || pos.y > 304.0 || movement <= 0.0) {
		return;
	}
	// 新娘在轎內坐定，偶爾有背光透出輪廓。結算時讓位給反寫的名帖。
	float age = mod(clock_s + 0.12, 5.26);
	float reveal = smoothstep(0.84, 1.21, age) * (1.0 - smoothstep(1.51, 2.04, age));
	float appear = reveal * movement;
	if (appear <= 0.0) {
		return;
	}
	float width = min(159.0, 44.0 + 0.60 * pos.y + 0.65 * max(pos.y - 75.0, 0.0));
	width -= max(0.0, pos.y - 185.0) * 0.18;
	float opening = (1.0 - smoothstep(width - 10.0, width, abs(pos.x)))
			* smoothstep(0.0, 27.0, pos.y) * (1.0 - smoothstep(265.0, 303.0, pos.y));
	vec2 q = pos - vec2(0.0, 7.0);
	vec2 stencil = clamp((q + vec2(130.0, 0.0)) / vec2(260.0, 300.0), vec2(0.0), vec2(1.0));
	// 剪影隔著紗，讓細節融入轎廂的煙霧，濾光的寬度沿用原畫像素。
	vec2 shape = texture(paper_piece, stencil).rg * 0.36;
	vec2 blur = vec2(1.3 / 260.0, 1.3 / 300.0);
	shape += 0.16 * (texture(paper_piece, stencil + blur).rg + texture(paper_piece, stencil - blur).rg
			+ texture(paper_piece, stencil + vec2(blur.x, -blur.y)).rg + texture(paper_piece, stencil + vec2(-blur.x, blur.y)).rg);
	shape *= 1.0 - smoothstep(120.0, 130.0, abs(q.x));
	float haze = spot(q, vec2(0.0, 123.0), vec2(127.0, 127.0));
	float veil = shape.r * opening * appear;
	light *= 1.0 - veil * 0.64;
	glow *= 1.0 - veil;
	glow += vec3(0.87, 0.22, 0.079) * (0.78 * haze * (1.0 - shape.r)
			+ shape.r * 0.053) * opening * appear;
	glow += vec3(0.98, 0.48, 0.17) * shape.g * opening * appear * (0.23 + 0.46 * haze);
}

varying vec4 tint;
void vertex() {
	tint = COLOR;
}

void fragment() {
	vec2 p = UV;
	vec2 uv = p;
	vec3 glow = vec3(0.0);
	float light = 1.0;
	vec3 ember = vec3(1.0, 0.46, 0.13);
	float side = step(0.5, p.x);
	float wind = movement * (1.0 - warning);
	float t = clock_s;
	if (role == 0) {
		// 鰭根釘在竹骨，水流傳向紙邊；兩個空眼窩裡的燈芯不同步浮沉。
		float fin = spot(p, vec2(0.18 + side * 0.59, 0.63), vec2(0.152, 0.127));
		float wave = sin(t * 2.7 + 9.0 * abs(p.x - 0.51) + side * 0.83);
		uv.y += fin * (0.031 * wind * wave - 0.022 * pulse);
		uv.y -= spot(p, vec2(0.872, 0.277), vec2(0.112, 0.202)) * 0.032 * wind * sin(2.4*t - p.x*12.0);
		vec2 socket = vec2(0.376 + side * 0.276, 0.374);
		vec2 wick = p - socket - vec2(0.007 * sin(1.7*t), 0.009 * sin(3.4*t + side)) * wind;
		float flame_size = (0.74 + 0.22 * wind * wave + 0.42 * pulse) * (1.0 - warning);
		glow += ember * (spot(wick, vec2(0.0),vec2(0.008,0.015)) + 0.32 * spot(wick,vec2(0.0),vec2(0.021,0.048))) * flame_size;
		// 竹骨向口緣張開，火芯被吸入喉頭。每句熄掉一段側燈。
		vec2 jaw = p - vec2(0.519,0.53);
		float gape = 0.065 * breath + 0.32 * warning - 0.48 * lunge - 0.17 * recoil - 0.11 * pulse;
		float mouth = spot(p, vec2(0.519,0.53), vec2(0.124,0.186));
		uv -= jaw * vec2(0.78,1.0) * gape * mouth;
		float flame = (1.0 - smoothstep(3.0,4.0,damage)) * (1.0 - warning);
		glow += ember * spot(p, vec2(0.516,0.59), vec2(0.062,0.055)) * flame * (0.36 + 0.08 * breath);
		for (int i = 0; i < 4; i++) {
			float dx = float(i % 2 == 0 ? -1 : 1) * (0.159 + 0.051 * float(i / 2));
			float rib = spot(p,vec2(0.519+dx,0.494-0.044*float(i/2)),vec2(0.021,0.053));
			float burnt = clamp(damage - float(i), 0.0, 1.0);
			glow += ember * rib * (1.0-burnt) * (0.16+0.36*warning);
			light -= rib * burnt * 0.75;
		}
		light -= (0.48 * warning + 0.55 * damage * 0.25) * mouth;
	} else if (role == 1) {
		// 兩邊紙偶懸在屋簷上，絲線定錨，風從左往右依次吹過。
		vec2 doll = vec2(side < 0.5 ? (p.x < 0.071 ? 0.051 : 0.090) : (p.x < 0.955 ? 0.937 : 0.973), 0.20);
		float puppet = spot(p,doll,vec2(0.021,0.099)) * smoothstep(0.094,0.232,p.y);
		uv.x -= puppet * (0.008 * wind * sin(3.4*t - doll.x * 44.0) + 0.006 * pulse);
		uv.y += puppet * 0.009 * wind * cos(2.3*t + doll.x*74.0);
		// 帽帶沿風向傳遞，頭和握剪刀的手留在原地。
		uv.y += spot(p, vec2(0.805,0.19),vec2(0.080,0.058)) * 0.021 * wind * sin(3.2*t - p.x*29.0);
		// 屏上手影伸長，折縫與老匠保持在原位。
		float reach = 0.005 * breath + 0.038 * warning + 0.115 * lunge - 0.045 * recoil;
		float screen = smoothstep(0.30,0.44,p.x) * (1.0-smoothstep(0.58,0.70,p.x))
			* smoothstep(0.275,0.36,p.y) * (1.0 - smoothstep(0.52,0.65,p.y));
		vec2 fingertip = p - vec2(reach, 0.055 * lunge) * screen;
		vec3 print_color = texture(TEXTURE, fingertip).rgb;
		float shadow = (1.0 - smoothstep(0.20,0.39,print_color.r)) * screen;
		light *= 1.0 - shadow * (0.75 * warning + 0.91 * lunge);
		if (p.x > 0.37 && p.x < 0.59 && p.y > 0.27 && p.y < 0.63) {
			float fingers = 0.0;
			for (int i=0; i<3; i++) {
				float j = float(i);
				float curl = 0.5 + 0.5 * sin(t*2.1 - j*1.55);
				float bend = wind * curl - pulse * 0.31 + warning;
				vec2 base = vec2(0.434, 0.386 + 0.020*j);
				vec2 joint = base + vec2(0.062 - 0.004*j, -0.038 + 0.038*j - 0.022*bend);
				vec2 mid = joint + vec2(0.043 - 0.016*j + 0.008*bend, 0.042 - 0.030*bend);
				vec2 tip = mid + vec2(0.014 - 0.014*j + 0.019*bend, 0.041 + 0.023*bend);
				fingers = max(fingers, knuckle(p, base, joint, 0.021));
				fingers = max(fingers, knuckle(p, joint, mid, 0.016));
				fingers = max(fingers, knuckle(p, mid, tip, 0.009));
			}
			float penumbra = smoothstep(0.410, 0.486, p.x) * (1.0 - smoothstep(0.565, 0.588, p.x));
			light *= 1.0 - fingers * penumbra * min(0.64, 0.43 * wind + 0.58 * warning + 0.4 * pulse);
		}
		// 保留原本燈芯的明暗與破紙效果。剪刀在取色後單獨轉動。
		glow += ember * spot(p,vec2(0.576, 0.56),vec2(0.087, 0.16)) * (0.12 + 0.075*sin(t*6.0) + 0.04*sin(t*10.7)) * wind;
		glow += ember * spot(p,vec2(0.577,0.58),vec2(0.075,0.10)) * (0.12 + 0.04 * breath + 0.18 * warning);
	} else {
		// 轎腳逐對承重，四角依照左右交替下沉，紙足尖固定在原地。
		float a = clamp(damage,0.0,1.0) + clamp(damage-2.0,0.0,1.0);
		float b = clamp(damage-1.0,0.0,1.0) + clamp(damage-3.0,0.0,1.0);
		float drop = mix(a, b, smoothstep(0.21,0.79,p.x)) * 0.052;
		float body = (1.0-smoothstep(0.21,0.41,abs(p.x-0.5))) * smoothstep(0.0,0.14,p.y) * (1.0-smoothstep(0.55,0.859,p.y));
		uv.y -= body * (0.055 * intro + drop + 0.009 * breath - 0.025 * warning + 0.033 * lunge + 0.014 * pulse);
		vec2 cabin = uv;
		// 以轎身為基準定位流蘇，末端落後轎身。左右紙腿交替屈膝，足尖不滑行。
		vec2 fringe = uv - vec2(0.290 + 0.420 * side, 0.23);
		float tassel = spot(fringe,vec2(0.0,0.104),vec2(0.026,0.096));
		uv.x += tassel * smoothstep(0.0,0.12,fringe.y) * (0.013 * sin(t*3.1 + side - fringe.y*6.0) * wind + 0.009 * pulse);
		float knee = spot(p,vec2(0.20 + side*0.60,0.53),vec2(0.094,0.118));
		uv.y += knee * (0.017 * wind * sin(t*2.5 + side*PI) + 0.025 * warning);
		uv.x += knee * (1.0-2.0*side) * (0.014 * breath + 0.021 * lunge);
		float curtain = spot(p, vec2(0.40 + 0.20 * side, 0.398), vec2(0.055,0.124));
		uv.x -= (1.0-2.0*side) * curtain * (0.009 * wind * sin(t*1.8 + p.y*8.0) + 0.026 * warning + 0.067 * lunge);
		glow += vec3(0.84,0.085,0.018) * spot(p,vec2(0.5,0.44 + drop),vec2(0.093,0.15)) * (0.38*warning + 0.78*lunge);
		bridal_shadow(cabin, glow, light);
		float slip = smoothstep(3.0,3.77,damage);
		vec2 tag = p - vec2(0.5,0.457 - (1.0 - slip)*0.07);
		vec2 paper = vec2(tag.x + tag.y*0.068,tag.y) / vec2(0.049,0.250) + vec2(0.5);
		if (slip > 0.0 && all(greaterThanEqual(paper,vec2(0.0))) && all(lessThanEqual(paper,vec2(1.0)))) {
			vec4 label = texture(inscription,paper);
			glow += label.rgb * label.a * slip;
		}
	}
	vec3 ink = texture(TEXTURE,uv).rgb;
	if (role == 1 && movement > 0.0 && p.x > 0.62 && p.x < 0.71 && p.y > 0.44 && p.y < 0.63) {
		// 剪身是同一片剛體。柄環留在指間，從環底轉動，兩刃夾角不變。
		vec2 q = p * PAPER_SIZE;
		vec2 pivot = vec2(1140.0, 431.0);
		float angle = movement * ((1.0 - warning) * 0.085 * sin(2.54 * t - 0.68)
				+ 0.095 * warning - 0.058 * pulse) * smoothstep(432.0, 452.0, q.y);
		float sa = sin(angle);
		float ca = cos(angle);
		vec2 d = q - pivot;
		vec2 from = pivot + vec2(ca * d.x + sa * d.y, -sa * d.x + ca * d.y);
		float rest = shear_mask(q);
		float blade = shear_mask(from);
		// 只填剪身離開後的紙紋。燈光由左向右漸暗，從刀身兩邊各取一份。
		float edge_l = 1110.0 - 0.55 * (q.y - 460.0);
		float edge_r = 1155.0 - 0.39 * (q.y - 460.0);
		float blend = clamp((q.x - edge_l) / (edge_r - edge_l), 0.0, 1.0);
		vec3 left = texture(TEXTURE, vec2(edge_l - 5.0 * blend, q.y) / PAPER_SIZE).rgb;
		vec3 right = texture(TEXTURE, vec2(edge_r + 6.0 * blend, q.y) / PAPER_SIZE).rgb;
		vec3 screen = mix(left, right, blend);
		ink = mix(mix(ink, screen, rest), texture(TEXTURE, from / PAPER_SIZE).rgb, blade);
	}
	vec3 paint = ink * light + glow;
	if (role == 1) {
		paint = torn_screen(p * PAPER_SIZE, paint);
	}
	COLOR = vec4(paint + vec3(0.24,0.13,0.048) * recoil,1.0) * tint;
}
