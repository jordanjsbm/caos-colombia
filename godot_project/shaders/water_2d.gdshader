shader_type canvas_item;

// Shader de agua 2D realista con ondas, reflejos y transparencia para el Humedal de Bogotá
uniform vec4 shallow_color : source_color = vec4(0.08, 0.58, 0.82, 0.58);
uniform vec4 deep_color : source_color = vec4(0.03, 0.22, 0.42, 0.82);
uniform vec4 foam_color : source_color = vec4(0.85, 0.96, 1.0, 0.88);
uniform float wave_speed : hint_range(0.5, 6.0) = 2.4;
uniform float wave_amp : hint_range(0.0, 0.05) = 0.014;

void fragment() {
	vec2 uv = UV;
	float wave = sin(uv.x * 28.0 + TIME * wave_speed) * wave_amp + cos(uv.x * 13.0 - TIME * wave_speed * 0.7) * (wave_amp * 0.6);
	float y = uv.y + wave;
	if (y < 0.04) {
		discard;
	}
	vec4 col = mix(shallow_color, deep_color, clamp(y * 1.15, 0.0, 1.0));
	// Espuma brillante en la superficie
	float foam = smoothstep(0.075, 0.042, y);
	col = mix(col, foam_color, foam * 0.85);
	// Cáusticas suaves bajo el agua
	float caustic = sin(uv.x * 42.0 + TIME * 1.8 + sin(uv.y * 16.0)) * 0.5 + 0.5;
	col.rgb += vec3(0.06, 0.16, 0.22) * caustic * (1.0 - y) * 0.6;
	COLOR = col;
}
