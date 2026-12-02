shader_type canvas_item;
render_mode unshaded;

void fragment() {
	vec2 p = abs(UV * 2.0 - 1.0);
	float scanline = step(0.5, fract(UV.y * 135.0)) * 0.13;
	float vignette = smoothstep(0.48, 1.42, length(p)) * 0.28;
	COLOR = vec4(0.0, 0.0, 0.0, clamp(scanline + vignette, 0.0, 1.0));
}
