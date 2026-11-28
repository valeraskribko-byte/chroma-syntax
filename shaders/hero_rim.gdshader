shader_type canvas_item;
// Герої як «освітлені спрайти» (аналог CharacterLitV1 + RimMask у Replaced):
// псевдонормаль циліндра по ширині фігури — бік, повернутий до ліхтаря, світліший,
// протилежний тоне в тіні. Працює з 2D-світлом ліхтарів без окремих normal map.

uniform float half_width = 7.0;
uniform float rim = 0.85;
varying vec2 lp;

void vertex() {
	lp = VERTEX;
}

void fragment() {
	float nx = clamp(lp.x / half_width, -1.0, 1.0);
	NORMAL = normalize(vec3(nx * rim, 0.0, 1.0 - 0.45 * abs(nx)));
}
