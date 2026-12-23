shader_type canvas_item;
// Enlarges the whole picture, menus included: every pixel stays an even block, with edges only as soft as they must be.
void fragment() {
	vec2 size = vec2(textureSize(TEXTURE, 0));
	vec2 p = UV * size;
	vec2 edge = floor(p + 0.5);
	COLOR = texture(TEXTURE, (edge + clamp((p - edge) / max(fwidth(p), vec2(1e-4)), -0.5, 0.5)) / size);
}
