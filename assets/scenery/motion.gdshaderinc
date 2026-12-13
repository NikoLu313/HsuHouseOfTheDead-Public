// Both the projected scenery and the gallery use original artwork UVs.
// Specialize before the graphics driver compiles a program. A uniform alone
// still makes the driver compile the branches for all thirteen paintings.
#if SCENERY_ID < 3
#include "res://assets/scenery/station.gdshaderinc"
#elif SCENERY_ID < 6
#include "res://assets/scenery/castle.gdshaderinc"
#elif SCENERY_ID < 9
#include "res://assets/scenery/ocean.gdshaderinc"
#elif SCENERY_ID < 12
#include "res://assets/scenery/paper.gdshaderinc"
#else
#include "res://assets/scenery/press.gdshaderinc"
#endif

uniform int location_index = -1;
uniform int district = -1;
uniform float movement = 0.0;
uniform float clock_s = 0.0;
uniform float omen = 0.0;

vec3 scenery_color(sampler2D art, vec2 uv) {
	if (movement <= 0.0 || location_index < 0) {
		return texture(art, uv).rgb;
	}
#if SCENERY_ID < 3
	return station_scene(art, uv, SCENERY_ID, clock_s, movement);
#elif SCENERY_ID < 6
	return castle_scene(art, uv, clock_s, movement);
#elif SCENERY_ID < 9
	return ocean_scene(art, uv, SCENERY_ID, clock_s, movement);
#elif SCENERY_ID < 12
	return paper_scene(art, uv, SCENERY_ID - 9, clock_s, movement, omen);
#else
	return press_scene(art, uv, clock_s, movement);
#endif
}
