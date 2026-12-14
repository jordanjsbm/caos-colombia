shader_type canvas_item;

uniform sampler2D SCREEN_TEXTURE : hint_screen_texture, filter_linear_mipmap;
uniform float blur_amount : hint_range(0.0, 5.0) = 2.6;
uniform vec4 tint_color : source_color = vec4(0.07, 0.10, 0.16, 0.52);
uniform vec4 border_color : source_color = vec4(1.0, 1.0, 1.0, 0.16);
uniform float border_width : hint_range(0.0, 4.0) = 1.2;

void fragment() {
	vec4 bg = textureLod(SCREEN_TEXTURE, SCREEN_UV, blur_amount);
	vec3 col = mix(bg.rgb, tint_color.rgb, tint_color.a);
	// Sutil brillo de borde de vidrio en la parte superior
	float highlight = smoothstep(0.18, 0.0, UV.y) * 0.07;
	col += vec3(highlight);
	COLOR = vec4(col, 0.94);
}
