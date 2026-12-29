shader_type canvas_item;

// The closed chest occupies the left half of the atlas.
void fragment() {
	vec2 radius = fwidth(UV) * 3.0;
	float rim = 0.0;
	for (int i = 0; i < 12; i++) {
		float angle = float(i) * TAU / 12.0;
		vec2 p = UV + radius * vec2(cos(angle), sin(angle));
		rim = max(rim, texture(TEXTURE, clamp(p, vec2(0.0), vec2(0.499, 1.0))).a);
	}
	COLOR.rgb = mix(vec3(1.0, 0.81, 0.39), COLOR.rgb, COLOR.a);
	COLOR.a = max(COLOR.a, rim);
}
