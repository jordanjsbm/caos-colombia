shader_type canvas_item;

// Shader de aura anime / Dragon Ball para transformaciones reales (Fases 1 -> 4 Modo Supremo)
uniform vec4 aura_color : source_color = vec4(1.0, 0.82, 0.15, 0.85);
uniform float intensity : hint_range(0.0, 3.0) = 1.2;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float dist = length(vec2(p.x * 1.15, p.y * 0.82));
	float angle = atan(p.y, p.x);
	float flame = sin(angle * 7.0 + TIME * 8.0) * 0.08 + cos(p.y * 10.0 - TIME * 11.0) * 0.06;
	float ring = smoothstep(0.95, 0.35, dist + flame) * smoothstep(0.05, 0.45, dist);
	float core = smoothstep(0.55, 0.0, dist) * 0.35;
	float alpha = clamp((ring + core) * intensity, 0.0, 0.92);
	COLOR = vec4(aura_color.rgb * (1.1 + ring * 0.6), alpha * aura_color.a);
}
