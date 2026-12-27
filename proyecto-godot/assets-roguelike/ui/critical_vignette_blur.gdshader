shader_type canvas_item;

uniform sampler2D screen_texture : hint_screen_texture, filter_linear;
uniform vec4 color_peligro : source_color = vec4(0.761, 0.416, 0.416, 1.0); // #c26a6a
uniform float radio_centro_libre : hint_range(0.1, 0.8) = 0.34;
uniform float radio_exterior : hint_range(0.2, 1.2) = 0.72;
uniform float intensidad_vineta : hint_range(0.0, 1.0) = 0.0;
uniform float fuerza_blur : hint_range(0.0, 4.0) = 0.0;

void fragment() {
	if (intensidad_vineta <= 0.001 && fuerza_blur <= 0.001) {
		COLOR = vec4(0.0);
	} else {
		float dist = length(UV - vec2(0.5));
		float mascara = smoothstep(radio_centro_libre, radio_exterior, dist);

		if (mascara <= 0.001) {
			COLOR = vec4(0.0);
		} else {
			float radio_px = mascara * fuerza_blur;
			vec2 paso = SCREEN_PIXEL_SIZE * radio_px;
			vec4 base_color = texture(screen_texture, SCREEN_UV);

			// 8 muestras radiales sutiles solo en los bordes
			if (radio_px > 0.05) {
				vec4 suma = base_color * 2.0;
				suma += texture(screen_texture, SCREEN_UV + vec2(paso.x, 0.0));
				suma += texture(screen_texture, SCREEN_UV - vec2(paso.x, 0.0));
				suma += texture(screen_texture, SCREEN_UV + vec2(0.0, paso.y));
				suma += texture(screen_texture, SCREEN_UV - vec2(0.0, paso.y));
				suma += texture(screen_texture, SCREEN_UV + vec2(paso.x, paso.y) * 0.707);
				suma += texture(screen_texture, SCREEN_UV + vec2(-paso.x, paso.y) * 0.707);
				suma += texture(screen_texture, SCREEN_UV + vec2(paso.x, -paso.y) * 0.707);
				suma += texture(screen_texture, SCREEN_UV + vec2(-paso.x, -paso.y) * 0.707);
				base_color = suma / 10.0;
			}

			float mezcla_roja = clamp(mascara * intensidad_vineta, 0.0, 0.45);
			vec3 color_final = mix(base_color.rgb, color_peligro.rgb, mezcla_roja);
			COLOR = vec4(color_final, 1.0);
		}
	}
}