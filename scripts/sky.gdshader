shader_type canvas_item;
render_mode unshaded;
uniform vec3 top = vec3(0.3, 0.62, 0.86);
uniform vec3 hor = vec3(0.98, 0.9, 0.72);
uniform vec3 sun_col = vec3(1.0, 0.95, 0.8);
uniform vec2 sun_pos = vec2(0.78, 0.3);
uniform float moon = 0.0;
uniform float stars = 0.0;
uniform float aspect = 1.777;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(41.3, 289.1))) * 4375.5);
}

void fragment() {
	vec3 c = mix(top, hor, smoothstep(0.02, 0.66, UV.y));
	vec2 d = (UV - sun_pos) * vec2(aspect, 1.0);
	float r = length(d);
	// Wide warm scatter, then a crisp disc. The moon has a bite taken out of it.
	c += sun_col * (0.34 * exp(-r * 4.2) + 0.22 * exp(-r * 14.0)) * (1.0 - 0.65 * moon);
	float disc = smoothstep(0.052, 0.049, r);
	float bite = smoothstep(0.049, 0.052, length(d - vec2(0.024, -0.012)));
	c = mix(c, mix(sun_col, vec3(0.97, 0.95, 0.84), moon), disc * mix(1.0, bite, moon));
	if (stars > 0.01) {
		vec2 g = vec2(UV.x * aspect, UV.y) * 46.0;
		vec2 id = floor(g);
		float s = hash(id);
		vec2 o = vec2(hash(id + 7.0), hash(id + 13.0)) * 0.6 + 0.2;
		float tw = 0.6 + 0.4 * sin(TIME * (1.0 + s * 3.0) + s * 40.0);
		c += vec3(0.9, 0.92, 1.0) * step(0.86, s) * smoothstep(0.075, 0.0, length(fract(g) - o)) * tw * stars * smoothstep(0.55, 0.1, UV.y);
	}
	COLOR = vec4(c, 1.0);
}
