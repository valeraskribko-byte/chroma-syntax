shader_type canvas_item;
// Пост-обробка кадру: bloom, хроматична аберація, кольорокорекція, віньєтка, зерно.

uniform float bloom_strength = 0.55;
uniform float bloom_threshold = 0.5;
uniform float bloom_spread = 0.09;   // радіус ореолу — частка висоти кадру
uniform float aberration = 0.8;
uniform float vignette = 0.6;
uniform float grain = 0.045;
uniform float flash = 0.0;
uniform float fx = 1.0;            // 0 — без аберації й зерна; bloom і грейдинг працюють завжди
uniform float letterbox = 0.075;   // кінематографічні чорні смуги згори й знизу (частка висоти)
uniform float contrast = 1.1;
uniform float saturation = 0.72;

float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }

void fragment() {
	vec2 px = TEXTURE_PIXEL_SIZE;
	vec2 uv = UV;
	vec2 d = (uv - 0.5);
	float ab = aberration * (0.4 + length(d) * 1.6) * fx;
	vec3 col;
	col.r = texture(TEXTURE, uv + vec2(px.x * ab, 0.0)).r;
	col.g = texture(TEXTURE, uv).g;
	col.b = texture(TEXTURE, uv - vec2(px.x * ab, 0.0)).b;

	// м'який широкий bloom у ПОВНІЙ роздільності (як у Replaced — після пікселізації):
	// 28 відліків по спіралі з випадковим поворотом — без смуг і без «квадратних» ореолів
	vec3 bl = vec3(0.0);
	float tot = 0.0;
	float rot = (hash(uv * 731.0) - 0.5) * 0.8;   // легкий поворот: без «привидів» і майже без шуму
	vec2 asp = vec2(px.y / px.x, 1.0);
	for (int i = 0; i < 40; i++) {
		float fi = float(i) + 0.5;
		float r = sqrt(fi / 40.0) * bloom_spread;
		float a = fi * 2.39996 + rot;
		vec2 o = vec2(cos(a), sin(a)) * r / asp;
		vec3 s = textureLod(TEXTURE, uv + o, 0.0).rgb;
		float l = dot(s, vec3(0.299, 0.587, 0.114));   // за яскравістю, не за каналом: рожевий текст не світиться
		float w = exp(-r * r / (bloom_spread * bloom_spread) * 2.5);
		bl += s * smoothstep(bloom_threshold, 1.0, l) * w;
		tot += w;
	}
	col += bl / tot * bloom_strength * 2.2;

	// кіно-грейдинг: тіні — у холодний бірюзовий, світло — у теплий бурштин (як у Replaced)
	float lum = dot(col, vec3(0.299, 0.587, 0.114));
	col = mix(vec3(lum), col, saturation);
	col = mix(col * vec3(0.78, 0.95, 1.05), col * vec3(1.12, 0.98, 0.82), smoothstep(0.15, 0.7, lum));
	// S-крива: глибокі чорні, яскраві джерела світла
	col = clamp((col - 0.5) * contrast + 0.5, 0.0, 4.0);
	col = col * col * (3.0 - 2.0 * clamp(col, 0.0, 1.0)) * 0.3 + col * 0.7;
	col = max(col - 0.008, 0.0) * 1.05;

	float v = smoothstep(0.9, 0.15, length(d * vec2(0.85, 1.3)));
	col *= mix(1.0 - vignette, 1.0, v);
	col += (hash(uv * 900.0 + fract(TIME * 7.0)) - 0.5) * grain * fx * (0.6 + 0.8 * (1.0 - lum));
	// letterbox
	float bar = step(uv.y, letterbox) + step(1.0 - letterbox, uv.y);
	col = mix(col, vec3(0.0), clamp(bar, 0.0, 1.0));
	col = mix(col, vec3(1.0, 0.95, 0.88), flash);
	COLOR = vec4(col, 1.0);
}
