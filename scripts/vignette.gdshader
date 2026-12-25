shader_type canvas_item;
render_mode unshaded;
uniform vec3 col = vec3(0.12, 0.05, 0.08);
uniform float strength = 0.34;
uniform vec3 flash = vec3(0.0);
uniform float flash_amt = 0.0;

void fragment() {
	vec2 p = UV - 0.5;
	float v = smoothstep(0.38, 0.78, length(p * vec2(1.0, 0.92)));
	COLOR = vec4(mix(col, flash, flash_amt), max(v * strength, flash_amt * (0.25 + v)));
}
