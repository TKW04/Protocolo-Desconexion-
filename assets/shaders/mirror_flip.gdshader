// Pantalla que se voltea en horizontal al cruzar el espejo del jefe final (paso 19 de
// docs/propuesta-mundo-6.md §6.3; MirrorFlip). progress 0 -> 1: la imagen se estrecha hasta
// una linea vertical en el centro (0,5) y se abre otra vez INVERTIDA; fuera, negro.
shader_type canvas_item;

uniform sampler2D screen_texture : hint_screen_texture, filter_nearest;
uniform float progress = 0.0;

void fragment() {
	float c = cos(progress * PI);
	float w = max(abs(c), 0.001);
	float x = (SCREEN_UV.x - 0.5) / w;
	if (c < 0.0) {
		x = -x;
	}
	x += 0.5;
	if (x < 0.0 || x > 1.0) {
		COLOR = vec4(0.0, 0.0, 0.0, 1.0);
	} else {
		COLOR = texture(screen_texture, vec2(x, SCREEN_UV.y));
	}
}
