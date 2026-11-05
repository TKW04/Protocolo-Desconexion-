// Pieza nitida de Kernel (paso 10 de docs/propuesta-kernel.md §1.5, 2026-11-04): al encenderse
// una pieza de la foto en Kernel, un barrido de izquierda a derecha le quita el desenfoque.
// - sweep: 0 = toda desenfocada; 1 = toda nitida. A la izquierda de sweep, nitida; a la
//   derecha, desenfocada (caja de 3 x 3 de blur_px); en el borde, una linea clara de line_px.
// Solo estetico (la pieza no tiene colision).
shader_type canvas_item;

uniform float sweep = 0.0;
uniform float blur_px = 2.0;
uniform float line_px = 2.0;
uniform vec4 line_color : source_color = vec4(0.88, 0.96, 1.0, 0.85);

void fragment() {
	vec4 sharp = texture(TEXTURE, UV);
	vec2 px = TEXTURE_PIXEL_SIZE * blur_px;
	vec4 blur = vec4(0.0);
	for (int x = -1; x <= 1; x++) {
		for (int y = -1; y <= 1; y++) {
			blur += texture(TEXTURE, UV + vec2(float(x), float(y)) * px);
		}
	}
	blur /= 9.0;
	vec4 col = UV.x < sweep ? sharp : blur;
	float edge = abs(UV.x - sweep) / max(TEXTURE_PIXEL_SIZE.x * line_px, 0.0001);
	if (edge < 1.0 && sweep > 0.0 && sweep < 1.0) {
		col.rgb = mix(col.rgb, line_color.rgb, line_color.a * (1.0 - edge));
	}
	COLOR = col * COLOR;
}
