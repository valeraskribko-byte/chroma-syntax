shader_type spatial;
// Повноекранний прохід 3D-оточення = ПІКСЕЛІЗАЦІЯ З УРАХУВАННЯМ ГЛИБИНИ (як у Replaced:
// EncodePixelizationDepthPrepass + DownsampleMaxDepth). 3D рендериться в block× більшій
// роздільності; кожен піксель арту (блок block×block) бере колір НАЙБЛИЖЧОГО з його текселів.
// Тож тонкі речі (стовпи, дроти, перила) не розсипаються й не мерехтять, силуети чіткі.
// Далі — піксельні контури по глибині/нормалях і світла кромка на верхніх гранях.
render_mode unshaded, depth_draw_never, depth_test_disabled, cull_disabled, fog_disabled, shadows_disabled;

uniform sampler2D screen_tex : hint_screen_texture, filter_nearest;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform sampler2D normal_tex : hint_normal_roughness_texture, filter_nearest;
uniform int block = 2;
uniform float outline_strength = 0.78;
uniform float depth_sens = 0.06;
uniform float highlight = 0.18;
uniform vec3 outline_color = vec3(0.02, 0.02, 0.05);

void vertex() {
	POSITION = vec4(VERTEX.xy * 2.0, 1.0, 1.0);
}

float lin_depth(vec2 uv, mat4 inv_proj) {
	float d = texture(depth_tex, uv).r;
	vec4 v = inv_proj * vec4(uv * 2.0 - 1.0, d, 1.0);
	return -v.z / v.w;
}

vec3 nrm(vec2 uv) {
	return texture(normal_tex, uv).xyz * 2.0 - 1.0;
}

// UV найближчого (за глибиною) текселя в блоці cell. Reverse-Z: більше значення — ближче, 0 — небо.
vec2 pick(vec2 cell, vec2 vs) {
	vec2 best = (cell * float(block) + 0.5) / vs;
	float bd = -1.0;
	for (int y = 0; y < block; y++) {
		for (int x = 0; x < block; x++) {
			vec2 uv = (cell * float(block) + vec2(float(x), float(y)) + 0.5) / vs;
			float d = texture(depth_tex, uv).r;
			if (d > bd) {
				bd = d;
				best = uv;
			}
		}
	}
	return best;
}

void fragment() {
	vec2 vs = VIEWPORT_SIZE;
	vec2 cell = floor(FRAGCOORD.xy / float(block));
	vec2 uv = pick(cell, vs);
	vec3 col = texture(screen_tex, uv).rgb;
	float d0 = lin_depth(uv, INV_PROJECTION_MATRIX);
	vec3 n0 = nrm(uv);
	float edge = 0.0;
	float top = 0.0;
	vec2 offs[4] = vec2[](vec2(1.0, 0.0), vec2(-1.0, 0.0), vec2(0.0, 1.0), vec2(0.0, -1.0));
	for (int i = 0; i < 4; i++) {
		vec2 nuv = pick(cell + offs[i], vs);
		float dn = lin_depth(nuv, INV_PROJECTION_MATRIX);
		// контур лише з боку ближчого об'єкта: дальній піксель — це фон
		if (dn - d0 > d0 * depth_sens && d0 < 120.0) {
			edge = 1.0;
		}
		vec3 nn = nrm(nuv);
		if (dot(n0, nn) < 0.6 && abs(dn - d0) < d0 * 0.05) {
			top = max(top, 0.6);
		}
	}
	// світла кромка на верхніх гранях (дахи, кришки контейнерів, бордюри)
	col += col * top * highlight * 3.0 + vec3(top * highlight * 0.25);
	col = mix(col, outline_color, edge * outline_strength);
	ALBEDO = col;
	// де немає геометрії (небо) — прозоро: крізь 3D видно ШІ-панораму в повній роздільності
	ALPHA = texture(depth_tex, uv).r > 0.0 ? 1.0 : 0.0;
}
