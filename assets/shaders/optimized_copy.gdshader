// Isak Optimizado (paso 25 de docs/propuesta-mundo-6.md §7.1; PROVISIONAL hasta el arte
// del paso 28): las hojas de Isak con la saturacion un 15 % mas alta y un HALO PLATEADO
// FINO de 1 texel alrededor de la silueta (plata_clara de la paleta B), que late
// suave con `pulse` (0-1, lo pone IsakOptimized). El tinte frio de la copia sigue en
// modulate. Sin el cuadro de parpadeo del idle (lo quita IsakOptimized).
shader_type canvas_item;

uniform float saturation = 1.15;
uniform vec4 halo_color : source_color = vec4(0.769, 0.796, 0.847, 1.0);
uniform float halo_alpha = 0.9;
uniform float pulse = 0.0;
uniform bool halo_enabled = true;

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	if (tex.a < 0.5) {
		float a = 0.0;
		if (halo_enabled) {
			vec2 px = TEXTURE_PIXEL_SIZE;
			a = max(a, texture(TEXTURE, UV + vec2(px.x, 0.0)).a);
			a = max(a, texture(TEXTURE, UV - vec2(px.x, 0.0)).a);
			a = max(a, texture(TEXTURE, UV + vec2(0.0, px.y)).a);
			a = max(a, texture(TEXTURE, UV - vec2(0.0, px.y)).a);
		}
		if (a >= 0.5) {
			COLOR = vec4(halo_color.rgb, halo_alpha * (0.75 + 0.25 * pulse));
		} else {
			COLOR = vec4(0.0);
		}
	} else {
		vec3 c = COLOR.rgb;
		float l = dot(c, vec3(0.299, 0.587, 0.114));
		COLOR.rgb = clamp(mix(vec3(l), c, saturation), 0.0, 1.0);
	}
}
