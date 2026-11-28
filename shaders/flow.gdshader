shader_type spatial;
// Рідина, що тече: бура вода/відходи. Шум зсувається за часом — потік з труби, злив, течія в басейні.
// Непрозора: 3D-шар рендериться з прозорим тлом, напівпрозоре там зникає.

uniform vec4 col : source_color = vec4(0.36, 0.34, 0.2, 1.0);
uniform vec2 speed = vec2(0.0, -1.2);
uniform vec2 scale = vec2(1.0, 3.0);
uniform float glint = 0.5;   // мокрі відблиски, що біжать за течією

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void fragment() {
	vec2 uv = UV * scale + speed * TIME;
	float n = noise(uv * vec2(4.0, 1.0)) * 0.6 + noise(uv * vec2(9.0, 2.5)) * 0.4;
	ALBEDO = col.rgb * (0.65 + 0.7 * n);
	EMISSION = col.rgb * (0.03 + pow(n, 3.0) * glint);   // мокрий полиск ловить світло з вікон
	ROUGHNESS = 0.3;
	METALLIC = 0.0;
}
