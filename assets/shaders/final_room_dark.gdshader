// Penumbra del «Cuarto de Isak» (arena 6-final; paso 25 de docs/propuesta-mundo-6.md
// §7.3; PROVISIONAL por codigo con la paleta B): todo en penumbra (dark_color con
// dark_alpha) salvo el CONO DEL CELULAR de Isak (lo sigue, hacia donde mira) y las
// luces de `lights` (x, y, radio, fuerza; en px globales): la luz fria de la copia, la
// pantalla del celular del cuarto y las zonas sin senal abiertas. La luz se cuantiza en
// `steps` escalones (pixel art, sin degradado suave). Va sobre un ColorRect que cubre la
// arena (rect_origin, rect_size). Dentro de la luz, un velo `tint_color` con tint_alpha.
shader_type canvas_item;

uniform vec4 dark_color : source_color = vec4(0.043, 0.055, 0.082, 1.0);
uniform float dark_alpha = 0.55;
uniform vec4 tint_color : source_color = vec4(0.769, 0.796, 0.847, 1.0);
uniform float tint_alpha = 0.1;
uniform vec2 rect_origin = vec2(0.0);
uniform vec2 rect_size = vec2(1280.0, 704.0);
uniform vec2 cone_origin = vec2(0.0);
uniform vec2 cone_dir = vec2(1.0, 0.0);
uniform float cone_length = 352.0;
uniform float cone_cos = 0.85;
uniform float cone_on = 1.0;
uniform vec4 lights[8];
uniform int light_count = 0;
uniform float steps = 3.0;
uniform float pixel = 4.0;

void fragment() {
	vec2 world = rect_origin + floor(UV * rect_size / pixel) * pixel;
	float light = 0.0;
	if (cone_on > 0.5) {
		vec2 d = world - cone_origin;
		float dist = length(d);
		if (dist < cone_length) {
			float c = dot(d / max(dist, 0.001), cone_dir);
			if (c > cone_cos) {
				float edge = smoothstep(cone_cos, mix(cone_cos, 1.0, 0.35), c);
				light = max(light, edge * (1.0 - dist / cone_length));
			}
		}
	}
	for (int i = 0; i < light_count; i++) {
		vec4 l = lights[i];
		float dist = distance(world, l.xy);
		if (dist < l.z) {
			light = max(light, l.w * (1.0 - dist / l.z));
		}
	}
	light = clamp(ceil(light * steps) / steps, 0.0, 1.0);
	// Penumbra fuera de la luz y, dentro, un velo frio muy suave (se lee la luz).
	float a_dark = dark_alpha * (1.0 - light);
	float a_tint = tint_alpha * light;
	float a = a_dark + a_tint;
	COLOR = vec4((dark_color.rgb * a_dark + tint_color.rgb * a_tint) / max(a, 0.001), a);
}
