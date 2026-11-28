shader_type canvas_item;
// ШІ-панорама на задньому плані: «глибина різкості» (легке розмиття), темрява,
// холодний серпанок. Вогні у вікнах лишаються яскравими — як у Replaced.

uniform float blur_lod = 1.3;
uniform float darkness = 0.7;
uniform vec3 haze_color : source_color = vec3(0.16, 0.2, 0.25);
uniform float haze = 0.3;

void fragment() {
	vec4 c = textureLod(TEXTURE, UV, blur_lod);
	float l = dot(c.rgb, vec3(0.299, 0.587, 0.114));
	vec3 col = c.rgb * darkness + c.rgb * smoothstep(0.5, 0.85, l) * 0.9;
	// серпанок густішає донизу (до вулиці) — фасад «тоне» в тумані
	float h = haze * (0.6 + 0.6 * smoothstep(0.15, 0.65, SCREEN_UV.y));
	col = mix(col, haze_color, h);
	COLOR = vec4(col, c.a) * COLOR;
}
