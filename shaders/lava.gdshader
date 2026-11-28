shader_type spatial;
// Розплавлений метал: світний розплав, що тече, з темною кіркою, яка тріскається й пливе.
// Непрозорий (3D-шар гри — з прозорим тлом). Світіння — EMISSION, тож розплав видно й без ламп.

uniform vec3 hot : source_color = vec3(1.0, 0.58, 0.16);
uniform vec3 core : source_color = vec3(1.0, 0.86, 0.45);
uniform vec3 crust : source_color = vec3(0.12, 0.05, 0.03);
uniform vec2 speed = vec2(0.25, 0.0);
uniform float energy = 5.0;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = wpos.xz * 2.2 + wpos.y * 0.6 - speed * TIME;
	float n = noise(p) * 0.6 + noise(p * 2.7 + TIME * 0.2) * 0.4;
	float cr = smoothstep(0.55, 0.75, n);                 // кірка — там, де шум високий
	vec3 glow = mix(hot, core, smoothstep(0.0, 0.35, 0.35 - n));
	ALBEDO = crust;
	EMISSION = glow * energy * (1.0 - cr) + hot * 0.25 * cr;
	ROUGHNESS = mix(0.3, 0.9, cr);
}
