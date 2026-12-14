shader_type spatial;
render_mode diffuse_toon, specular_toon;

uniform vec4 albedo_color : source_color = vec4(0.2, 0.55, 0.95, 1.0);
uniform vec4 rim_color : source_color = vec4(1.0, 0.85, 0.3, 1.0);
uniform float rim_power : hint_range(1.0, 8.0) = 3.0;
uniform float rim_strength : hint_range(0.0, 2.0) = 0.65;
uniform float metallic_val : hint_range(0.0, 1.0) = 0.15;
uniform float roughness_val : hint_range(0.0, 1.0) = 0.45;
uniform float emission_strength : hint_range(0.0, 4.0) = 0.0;

void fragment() {
	ALBEDO = albedo_color.rgb;
	METALLIC = metallic_val;
	ROUGHNESS = roughness_val;
	float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), rim_power);
	EMISSION = rim_color.rgb * fresnel * rim_strength + albedo_color.rgb * emission_strength;
}
