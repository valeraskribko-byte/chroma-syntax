shader_type spatial;
// Стояча вода в дусі REPLACED: темне дзеркало. Товща майже чорна (дно ледь видно лише на мілкому),
// головне — відбиття колон і світла, розмиті й витягнуті вертикально (світло лягає смугами).
// Поверхня спокійна; брижі — лише кільця від крапель, що падають зі склепіння. Без білої піни.
// Прозорість — через читання кадру під водою (hint_screen_texture), а не через ALPHA:
// 3D-шар гри рендериться з прозорим тлом, і напівпрозорі пікселі там «просвічують» наскрізь.
// render_priority води > повноекранного проходу камери (outline3d), інакше він затирає воду.

uniform vec3 deep_color : source_color = vec3(0.012, 0.02, 0.024);  // товща — майже чорна
uniform vec3 shallow_tint : source_color = vec3(0.28, 0.34, 0.32);  // як вода фарбує дно на мілкому
uniform float absorption = 2.4;      // дно швидко зникає
uniform float drip_rate = 0.35;      // крапель на клітинку 2×2 м за секунду
uniform float smear = 0.012;         // вертикальне розмиття відбиття (частка екрана)
uniform float reflect_min = 0.55;    // дзеркало навіть під крутим кутом
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;

varying vec3 wpos;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

// кільця від крапель: у кожній клітинці 2×2 м час від часу падає крапля; хвиля розходиться й гасне
float drips(vec2 p, float t) {
	float h = 0.0;
	vec2 cell = floor(p / 2.0);
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			vec2 c = cell + vec2(float(i), float(j));
			float rnd = hash(c);
			float period = 1.0 / drip_rate * (0.7 + 0.6 * rnd);
			float age = mod(t + rnd * 17.0, period);
			vec2 centre = (c + vec2(hash(c + 3.1), hash(c + 7.7))) * 2.0;
			float d = length(p - centre);
			float front = age * 0.9;                       // радіус хвилі росте ~0.9 м/с
			float ring = sin((d - front) * 34.0) * exp(-abs(d - front) * 9.0);
			h += ring * exp(-age * 1.8) * step(d, front + 0.2);
		}
	}
	return h;
}

float scene_z(vec2 uv, mat4 inv_proj) {
	float d = texture(depth_tex, uv).r;
	vec4 v = inv_proj * vec4(uv * 2.0 - 1.0, d, 1.0);
	return v.z / v.w;
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = wpos.xz;
	float e = 0.03;
	float h0 = drips(p, TIME);
	vec2 slope = vec2(drips(p + vec2(e, 0.0), TIME) - h0, drips(p + vec2(0.0, e), TIME) - h0) / e;
	vec3 wn = normalize(vec3(-slope.x * 0.012, 1.0, -slope.y * 0.012));
	vec3 n = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);
	vec3 vdir = normalize(VERTEX);

	// --- товща: ледь видне дно (лише на мілкому)
	float thick = max(0.0, -scene_z(SCREEN_UV, INV_PROJECTION_MATRIX) + VERTEX.z);
	vec3 under = textureLod(screen_tex, SCREEN_UV + n.xz * 0.01, 0.0).rgb;
	vec3 body = mix(under * shallow_tint, deep_color, 1.0 - exp(-thick * absorption));

	// --- дзеркало: промінь по кадру + бісекція; відбиття розмите вертикально (як мокрий асфальт)
	vec3 r = reflect(vdir, n);
	vec3 refl = deep_color;
	float t = 0.0;
	float dt = 0.28;
	for (int i = 0; i < 44; i++) {
		float tn = t + dt;
		vec3 pv = VERTEX + r * tn;
		vec4 cl = PROJECTION_MATRIX * vec4(pv, 1.0);
		vec2 suv = cl.xy / cl.w * 0.5 + 0.5;
		if (suv.x < 0.0 || suv.x > 1.0 || suv.y < 0.0 || suv.y > 1.0) {
			break;
		}
		if (pv.z < scene_z(suv, INV_PROJECTION_MATRIX)) {
			float a0 = t;
			float a1 = tn;
			for (int k = 0; k < 6; k++) {
				float am = (a0 + a1) * 0.5;
				vec3 pm = VERTEX + r * am;
				vec4 cm = PROJECTION_MATRIX * vec4(pm, 1.0);
				vec2 um = cm.xy / cm.w * 0.5 + 0.5;
				if (pm.z < scene_z(um, INV_PROJECTION_MATRIX)) { a1 = am; } else { a0 = am; }
			}
			vec3 ph = VERTEX + r * a1;
			vec4 ch = PROJECTION_MATRIX * vec4(ph, 1.0);
			vec2 uh = ch.xy / ch.w * 0.5 + 0.5;
			float gap_k = (scene_z(uh, INV_PROJECTION_MATRIX) - ph.z < 0.8 + a1 * 0.08) ? 1.0 : 0.55;   // «проскочив за колону» — те саме, лише тьмяніше (без чорних дір)
			{
				vec3 acc = vec3(0.0);
				float wsum = 0.0;
				for (int s = -4; s <= 4; s++) {   // вертикальна смуга: далекі відбиття розмиваються сильніше
					float w = exp(-float(s * s) * 0.18);
					acc += textureLod(screen_tex, uh + vec2(0.0, float(s) * smear * (0.5 + a1 * 0.12)), 1.0).rgb * w;
					wsum += w;
				}
				vec2 edge = min(uh, 1.0 - uh);
				refl = mix(deep_color, acc / wsum * gap_k, smoothstep(0.0, 0.1, min(edge.x, edge.y)));
			}
			break;
		}
		t = tn;
		dt *= 1.06;
	}
	float fres = pow(1.0 - clamp(dot(n, -vdir), 0.0, 1.0), 3.0);
	vec3 col = mix(body, refl, clamp(reflect_min + fres * 0.4, 0.0, 0.95));

	ALBEDO = vec3(0.0);
	EMISSION = col;
	NORMAL = n;
	ROUGHNESS = 0.04;
	SPECULAR = 0.35;   // відблиски ламп і колодязів — від справжнього світла
	METALLIC = 0.0;
}
