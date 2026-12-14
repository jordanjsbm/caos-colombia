shader_type spatial;
render_mode unshaded, depth_draw_never, depth_test_disabled;

// Shader Post-Process 3D -> 2D Cómic (Tinta Negra Sobel + Cel-Shading limpio estilo Tunic / Borderlands)
uniform sampler2D SCREEN_TEXTURE : hint_screen_texture, filter_linear_mipmap;
uniform sampler2D DEPTH_TEXTURE : hint_depth_texture, filter_nearest;
uniform sampler2D NORMAL_TEXTURE : hint_normal_roughness_texture, filter_nearest;

uniform vec4 outline_color : source_color = vec4(0.08, 0.07, 0.11, 1.0);
uniform float outline_thickness : hint_range(0.5, 2.5) = 1.0;
uniform float depth_threshold : hint_range(0.01, 1.5) = 0.34;
uniform float normal_threshold : hint_range(0.1, 2.0) = 1.18;
uniform float color_levels : hint_range(4.0, 24.0) = 11.0;

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

float get_linear_depth(vec2 uv, mat4 inv_proj) {
	float d = texture(DEPTH_TEXTURE, uv).x;
	vec3 ndc = vec3(uv * 2.0 - 1.0, d);
	vec4 view = inv_proj * vec4(ndc, 1.0);
	return -view.z / view.w;
}

vec3 get_normal(vec2 uv) {
	return texture(NORMAL_TEXTURE, uv).xyz * 2.0 - 1.0;
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 texel = outline_thickness / VIEWPORT_SIZE;

	vec3 col = texture(SCREEN_TEXTURE, uv).rgb;
	float depth_c = get_linear_depth(uv, INV_PROJECTION_MATRIX);
	vec3 norm_c = get_normal(uv);

	// Muestras en cruz para detectar bordes geométricos (profundidad + normales)
	vec2 offsets[4] = vec2[](
		vec2(texel.x, 0.0),
		vec2(-texel.x, 0.0),
		vec2(0.0, texel.y),
		vec2(0.0, -texel.y)
	);

	float depth_diff = 0.0;
	float norm_diff = 0.0;
	for (int i = 0; i < 4; i++) {
		vec2 suv = uv + offsets[i];
		float d = get_linear_depth(suv, INV_PROJECTION_MATRIX);
		vec3 n = get_normal(suv);
		depth_diff += abs(d - depth_c) / max(depth_c * 0.08, 0.25);
		norm_diff += length(n - norm_c);
	}

	float edge_d = smoothstep(depth_threshold, depth_threshold * 1.9, depth_diff);
	float edge_n = smoothstep(normal_threshold, normal_threshold * 1.7, norm_diff);
	// No dibujar líneas sobre el cielo lejano
	float sky_mask = step(depth_c, 140.0);
	float edge = clamp(max(edge_d, edge_n * 0.85), 0.0, 1.0) * sky_mask;

	// Cel-Shading suave (bandas de color limpias estilo cómic europeo)
	float lum = dot(col, vec3(0.299, 0.587, 0.114));
	float q_lum = floor(lum * color_levels + 0.5) / color_levels;
	vec3 cel_col = col * mix(1.0, (q_lum / max(lum, 0.001)), 0.36);

	// Toque cálido vibrante de ilustración
	float gray = dot(cel_col, vec3(0.299, 0.587, 0.114));
	cel_col = mix(vec3(gray), cel_col, 1.12);

	vec3 final_col = mix(cel_col, outline_color.rgb, edge * 0.82);
	ALBEDO = final_col;
}
