shader_type canvas_item;
uniform float progress : hint_range(0, 1);
uniform vec4 ember : source_color = vec4(1.0,0.54,0.09,1.0);

float grain(vec2 cell) {
	vec3 p = fract(cell.xyx * vec3(.1031,.1030,.0973));
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

float mist(vec2 uv) {
	vec2 p = floor(uv);
	vec2 f = smoothstep(vec2(0.),vec2(1.),fract(uv));
	return mix(mix(grain(p),grain(p+vec2(1.,0.)), f.x),
		mix(grain(p+vec2(0.,1.)),grain(p+vec2(1.)),f.x), f.y);
}

void fragment() {
	vec2 p = UV * vec2(9.,13.);
	vec2 bounds = min(UV,1.0-UV);
	float edge = min(bounds.x, bounds.y);
	float field = edge * 1.3 + mist(p)*.28 + mist(p*3.)*.14 + mist(p*9.)*.06;
	float burn = field + .1 - progress * 1.28;
	float rim = 1.0 - smoothstep(0.,.095,burn);
	COLOR.rgb = mix(COLOR.rgb, ember.rgb * (1.0 + rim*.8), rim);
	COLOR.a *= smoothstep(0.,.035,burn);
}
