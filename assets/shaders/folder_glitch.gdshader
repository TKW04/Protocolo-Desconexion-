// Glitch de las carpetas del hub en Kernel (paso 2 de docs/propuesta-kernel.md §1.3,
// 2026-11-04). Solo estetico: nunca cambia la colision ni la repisa.
// - strength: 0 = sin glitch; ~1 «extraña»; >1 mas fuerte (fragmento sin encontrar);
//   ~0,25 «estable» (glitch residual).
// - Cada period_s (escalado por la fuerza) una rafaga de burst_s: una franja de band_px
//   se desplaza shift_px, aberracion cian/rojo de 1 px y, con blocks, ruido de bloques
//   en noise_color (el Debug del mundo). Un cuadro de cada 20 en negativo con fuerza >= 1.
// - reduced («Reducir efectos de Sync bajo»): solo un parpadeo suave, sin destellos en
//   negativo ni desplazamientos.
shader_type canvas_item;

uniform float strength = 1.0;
uniform float period_s = 3.0;
uniform float burst_s = 0.18;
uniform float band_px = 3.0;
uniform float shift_px = 2.0;
uniform bool blocks = false;
uniform vec4 noise_color : source_color = vec4(0.0, 1.0, 1.0, 1.0);
uniform bool reduced = false;
uniform float seed = 0.0;

varying vec4 modulate;

void vertex() {
	modulate = COLOR;
}

float hash(float n) {
	return fract(sin(n * 12.9898 + seed * 78.233) * 43758.5453);
}

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	if (strength > 0.0) {
		float period = period_s / max(strength, 0.25);
		float t = TIME + seed * 3.7;
		float cycle = floor(t / period);
		float active = step(fract(t / period) * period, burst_s);
		if (reduced) {
			c.a *= 1.0 - 0.25 * active * min(strength, 1.0);
		} else if (active > 0.0) {
			vec2 px = TEXTURE_PIXEL_SIZE;
			vec2 uv = UV;
			float band_y = hash(cycle * 7.1);
			float in_band = step(abs(uv.y - band_y), band_px * px.y * 0.5);
			float dir = hash(cycle * 3.3) > 0.5 ? 1.0 : -1.0;
			uv.x += in_band * dir * shift_px * px.x;
			c = texture(TEXTURE, uv);
			float r = texture(TEXTURE, uv + vec2(px.x, 0.0)).r;
			float b = texture(TEXTURE, uv - vec2(px.x, 0.0)).b;
			c.rgb = vec3(r, c.g, b);
			if (blocks) {
				vec2 cell = floor(UV * 6.0);
				float h = hash(cell.x * 13.0 + cell.y * 71.0 + cycle);
				if (h > 0.55 && c.a > 0.0) {
					c.rgb = noise_color.rgb;
				}
			}
			if (strength >= 1.0 && hash(cycle * 11.0) < 0.05 * strength) {
				c.rgb = vec3(1.0) - c.rgb;
			}
		}
	}
	COLOR = c * modulate;
}
