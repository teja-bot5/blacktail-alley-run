shader_type canvas_item;
render_mode unshaded;
// Aerial perspective + time-of-day grade for one depth layer.
uniform vec3 tint = vec3(1.0);
uniform vec3 haze = vec3(0.8, 0.86, 0.86);
uniform float amt = 0.0;   // flat haze for this layer
uniform float mist = 0.0;  // extra haze that pools toward street level
varying float wy;

void vertex() {
	wy = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).y;
}

void fragment() {
	float h = clamp(amt + mist * smoothstep(360.0, 760.0, wy), 0.0, 1.0);
	COLOR.rgb = mix(COLOR.rgb * tint, haze, h);
}
