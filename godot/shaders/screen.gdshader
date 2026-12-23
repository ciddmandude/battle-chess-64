shader_type canvas_item;
// Enlarges the whole picture, menus included: every pixel stays an even block, with edges only as soft as they must be.
// With crt 1 it adds scanlines and a soft glow; with 2 also curved glass, coloured phosphor stripes and darker corners.
uniform int crt = 0;
uniform vec2 bend = vec2(0.03, 0.045); // as in tv.gd
uniform float rows = 240.0; // scanlines

vec3 dots(sampler2D tex, vec2 uv, float soft) {
	vec2 size = vec2(textureSize(tex, 0));
	vec2 p = uv * size;
	vec2 edge = floor(p + 0.5);
	return texture(tex, (edge + clamp((p - edge) / max(fwidth(p) * soft, vec2(1e-4)), -0.5, 0.5)) / size).rgb;
}
void fragment() {
	if (crt == 0) COLOR = vec4(dots(TEXTURE, UV, 1.0), 1.0);
	else {
		vec2 uv = UV;
		vec2 mid = UV * 2.0 - 1.0;
		if (crt == 2) uv = (mid * (1.0 + mid.yx * mid.yx * bend) + 1.0) / 2.0;
		float tall = 1.0 / max(fwidth(UV.y) * rows, 1e-4); // window pixels in one scanline
		vec3 c = dots(TEXTURE, uv, 1.8);
		vec2 s = vec2(TEXTURE_PIXEL_SIZE.x / TEXTURE_PIXEL_SIZE.y, 1.0) / rows; // one dot of the 240 line picture
		vec3 glow = vec3(0.0);
		for (int y = -1; y <= 1; y++) for (int x = -2; x <= 2; x++) glow += texture(TEXTURE, uv + vec2(float(x), float(y)) * s * 1.4).rgb;
		c += glow / 15.0 * (crt == 2 ? 0.16 : 0.1);
		float light = dot(c, vec3(0.3, 0.59, 0.11));
		float deep = mix(0.5, 0.26, clamp(light, 0.0, 1.0)) * (crt == 2 ? 1.0 : 0.75) * smoothstep(1.6, 3.0, tall); // bright lines are fatter; none in a tiny window
		c *= (1.0 - deep * (0.5 + 0.5 * cos(uv.y * rows * TAU))) / (1.0 - deep * 0.42);
		if (crt == 2) {
			float wide = max(1.0, floor(tall / 4.0));
			int stripe = int(floor(FRAGCOORD.x / wide)) % 3;
			c *= (stripe == 0 ? vec3(1.0, 0.82, 0.82) : stripe == 1 ? vec3(0.82, 1.0, 0.82) : vec3(0.82, 0.82, 1.0)) * 1.12;
			vec2 q = mid * mid;
			c *= 1.0 - 0.2 * q.x * q.x - 0.2 * q.y * q.y;
			vec2 shape = vec2(TEXTURE_PIXEL_SIZE.y / TEXTURE_PIXEL_SIZE.x, 1.0) * rows; // rounded corners
			vec2 d = abs(uv - 0.5) * shape - shape * 0.5 + 7.0;
			float off = length(max(d, 0.0)) + min(max(d.x, d.y), 0.0) - 7.0;
			c *= clamp(0.5 - off / max(fwidth(off), 1e-4), 0.0, 1.0);
		}
		COLOR = vec4(c, 1.0);
	}
}
