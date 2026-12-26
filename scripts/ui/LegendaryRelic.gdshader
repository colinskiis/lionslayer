shader_type canvas_item;

// Frame the card illustration in a gilded setting, even at HUD icon size.
uniform vec4 tile;

void fragment() {
	vec2 p = (UV - tile.xy) / tile.zw * 2.0 - 1.0;
	float r = length(p);
	float light = 0.5 - dot(p, vec2(0.35, 0.35));
	vec3 bronze = mix(vec3(0.34,0.13,0.04),vec3(1.0,0.83,0.39),light);
	vec3 rim = bronze * (1.0 + 0.55 * sin((r - 0.78) * 38.0));
	float aa = max(fwidth(r),0.005);
	float edge = smoothstep(0.78-aa,0.78+aa,r);
	COLOR.rgb = mix(COLOR.rgb, rim, edge);
	COLOR.a *= 1.0 - smoothstep(1.0-aa,1.0,r);
}
