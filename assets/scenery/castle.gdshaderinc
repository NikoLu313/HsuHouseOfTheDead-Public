// 三幅原圖皆為 1440 × 810。以畫素標記吊點，讓 2D 預覽和 3D 闖關共用同一套位移。
float castle_band(float x, float low, float high, float feather) {
	return smoothstep(low - feather, low, x) * (1.0 - smoothstep(high, high + feather, x));
}

#if SCENERY_ID == 3
#include "res://assets/scenery/gate.gdshaderinc"
#elif SCENERY_ID == 4
#include "res://assets/scenery/candles.gdshaderinc"
#else
#include "res://assets/scenery/bell.gdshaderinc"
#include "res://assets/scenery/belfry_night.gdshaderinc"
#endif

vec3 castle_scene(sampler2D art, vec2 uv, float t, float strength) {
#if SCENERY_ID == 3
	return gate_scene(art,uv,t,strength);
#elif SCENERY_ID == 4
	return castle_candles(texture(art,uv).rgb,uv*vec2(1440.0,810.0),t,strength);
#else
	return belfry_scene(art,uv,t,strength);
#endif
}
