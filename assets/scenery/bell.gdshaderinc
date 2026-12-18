// Coordinates use the same 1440 x 810 design grid as the castle shaders.
uniform sampler2D bell_mask : filter_linear, repeat_disable;

float bell_alpha(vec2 p) {
	return texture(bell_mask,(p*vec2(1672.0/1440.0,941.0/810.0)-vec2(380.0,65.0))/vec2(300.0,320.0)).a;
}

vec3 bell_scene(sampler2D art, vec2 p, float t, float strength) {
	const vec2 size_px = vec2(1440.0,810.0);
	const vec2 pivot = vec2(439.0,79.0);
	float angle = 0.016*strength*sin(1.86*t+0.54);
	vec2 arm = p-pivot;
	vec2 source = pivot + mat2(vec2(cos(angle),-sin(angle)), vec2(sin(angle),cos(angle)))*arm;
	// Keep the shackle and the part of the rope against the rail fixed.
	source = mix(p,source,smoothstep(80.0,97.0,p.y)*(1.0-smoothstep(264.0,280.0,p.y)));
	vec3 sky = texture(art,p/size_px).rgb;
	float front = bell_alpha(source);
	if (front < 1.0 && bell_alpha(p) > 0.0) {
		// Fill only the sliver uncovered by the casting from the adjacent sky.
		vec2 fill = p + vec2(p.x < 451.0 ? -5.0 : 5.0,0.0);
		float rim = p.y + 0.17*(p.x-452.0);
		if (rim > 238.0 && p.y < 272.0 && abs(p.x-452.0) > 12.0) {
			fill.y = min(278.0,p.y+8.0);
		}
		sky = texture(art,fill/size_px).rgb;
	}
	return mix(sky,texture(art,source/size_px).rgb,front);
}
