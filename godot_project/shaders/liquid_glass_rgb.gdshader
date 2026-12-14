shader_type canvas_item;

// Shader Liquid Glass (vidrio líquido con desenfoque real + brillo especular + borde RGB animado)
uniform sampler2D SCREEN_TEXTURE : hint_screen_texture, filter_linear_mipmap;
uniform float blur_amount : hint_range(0.0, 4.5) = 2.6;
uniform float corner_radius : hint_range(0.0, 0.2) = 0.045;
uniform float border_width : hint_range(0.002, 0.025) = 0.007;
uniform vec4 glass_tint : source_color = vec4(0.06, 0.10, 0.18, 0.48);

float sd_round_rect(vec2 p, vec2 b, float r) {
	vec2 q = abs(p) - b + vec2(r);
	return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}

vec3 rgb_cycle(float a) {
	return 0.55 + 0.45 * cos(a + vec3(0.0, 2.094, 4.188));
}

void fragment() {
	vec2 p = UV - vec2(0.5);
	float d = sd_round_rect(p, vec2(0.495), corner_radius);
	if (d > 0.0) {
		discard;
	}

	// Desenfoque Liquid Glass de 9 muestras sobre el fondo real de Bogotá
	vec2 px = SCREEN_PIXEL_SIZE * (blur_amount * 2.4);
	vec3 blurred = vec3(0.0);
	blurred += texture(SCREEN_TEXTURE, SCREEN_UV).rgb * 0.22;
	blurred += texture(SCREEN_TEXTURE, SCREEN_UV + vec2(px.x, 0.0)).rgb * 0.11;
	blurred += texture(SCREEN_TEXTURE, SCREEN_UV - vec2(px.x, 0.0)).rgb * 0.11;
	blurred += texture(SCREEN_TEXTURE, SCREEN_UV + vec2(0.0, px.y)).rgb * 0.11;
	blurred += texture(SCREEN_TEXTURE, SCREEN_UV - vec2(0.0, px.y)).rgb * 0.11;
	blurred += texture(SCREEN_TEXTURE, SCREEN_UV + px).rgb * 0.085;
	blurred += texture(SCREEN_TEXTURE, SCREEN_UV - px).rgb * 0.085;
	blurred += texture(SCREEN_TEXTURE, SCREEN_UV + vec2(px.x, -px.y)).rgb * 0.085;
	blurred += texture(SCREEN_TEXTURE, SCREEN_UV + vec2(-px.x, px.y)).rgb * 0.085;

	// Tinte cristalino + reflejo líquido superior sutil
	vec3 glass = mix(blurred, glass_tint.rgb, glass_tint.a);
	float sheen = smoothstep(0.65, 0.0, UV.y) * 0.14;
	float diag = smoothstep(0.45, 0.0, abs((UV.x * 0.7 + UV.y) - 0.55)) * 0.07;
	glass += vec3(0.82, 0.92, 1.0) * (sheen + diag);

	// Marco RGB animado fluido + resplandor interior suave
	float ang = atan(p.y, p.x) + TIME * 1.45;
	vec3 neon = rgb_cycle(ang);
	float border_mask = smoothstep(-border_width * 1.6, -border_width * 0.2, d);
	float inner_glow = smoothstep(-border_width * 6.5, 0.0, d) * 0.22;

	vec3 final_col = mix(glass + neon * inner_glow, neon * 1.25, border_mask);
	COLOR = vec4(final_col, 0.96);
}
