shader_type spatial;
render_mode unshaded, cull_disabled;

// Lago Natural Orgánico Irregular (curvas/bahías reales, ondas turquesas animadas y espuma en orilla)
uniform vec4 deep_color : source_color = vec4(0.05, 0.36, 0.62, 1.0);
uniform vec4 shallow_color : source_color = vec4(0.14, 0.70, 0.86, 1.0);
uniform vec4 foam_color : source_color = vec4(0.90, 0.98, 1.0, 1.0);

void vertex() {
	VERTEX.y += sin(VERTEX.x * 0.85 + TIME * 1.6) * 0.05 + cos(VERTEX.z * 0.85 - TIME * 1.3) * 0.05;
}

void fragment() {
	vec2 p = (UV - vec2(0.5)) * 2.0;
	float ang = atan(p.y, p.x);
	// Deformación orgánica natural (forma de laguna con bahías y curvas, NO un círculo perfecto)
	float organic_r = 0.82 + 0.11 * sin(ang * 3.0 + 0.6) + 0.07 * cos(ang * 5.0 - 1.1) + 0.04 * sin(ang * 2.0);
	float r = length(p) / organic_r;
	if (r > 1.0) {
		discard;
	}

	float w1 = sin(UV.x * 26.0 + TIME * 1.7 + sin(UV.y * 12.0)) * 0.5 + 0.5;
	float w2 = cos(UV.y * 22.0 - TIME * 1.4 + cos(UV.x * 14.0)) * 0.5 + 0.5;
	float rings = sin(r * 24.0 - TIME * 2.1) * 0.5 + 0.5;

	vec3 col = mix(deep_color.rgb, shallow_color.rgb, smoothstep(0.18, 0.90, r));
	float wave_line = smoothstep(0.72, 0.82, w1 * w2);
	col = mix(col, foam_color.rgb, wave_line * 0.55);

	// Espuma en orilla exterior y alrededor del islote central (r < 0.28)
	float outer_foam = smoothstep(0.84, 0.95, r + rings * 0.04);
	float island_foam = smoothstep(0.32, 0.22, r - rings * 0.025);
	col = mix(col, foam_color.rgb, max(outer_foam, island_foam) * 0.90);

	ALBEDO = col;
}
