// N64-style drawing: light per vertex, blend three texels instead of four, crush to 5-bit colour with dither.
// All colours are display values, as on the console; the Compatibility renderer writes ALBEDO to the screen unchanged.
uniform vec4 color = vec4(1.0);
uniform float ambient = 0.5;
uniform float unlit = 0.0;
uniform float flash = 0.0;
uniform float cut = 0.0;
uniform float pull = 1.0; // below 1 draws slightly nearer the camera: shadows and markers lying on the floor
uniform bool textured = false;
uniform vec4 fog_color = vec4(0.624, 0.831, 1.0, 1.0);
uniform vec2 fog_range = vec2(16.0, 46.0);
global uniform float n64_dither;
varying float v_shade;
varying float v_depth;
varying vec4 v_color;

void vertex() {
	vec3 n = mat3(MODEL_MATRIX) * NORMAL;
	float l = max(dot(n / max(length(n), 1e-6), normalize(vec3(1.0))), 0.0);
	v_shade = mix(ambient + (1.0 - ambient) * l, 1.0, unlit);
	v_color = COLOR;
	vec4 mv = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	v_depth = -mv.z;
	VERTEX = mv.xyz * pull;
}
vec4 texel(vec2 uv) { return texture(map, vec2(uv.x, 1.0 - uv.y)); }
vec4 three_point(vec2 uv) {
	vec2 size = vec2(textureSize(map, 0));
	vec2 o = fract(uv * size - 0.5);
	o -= step(1.0, o.x + o.y);
	vec4 a = texel(uv - o / size);
	vec4 b = texel(uv - vec2(o.x - sign(o.x), o.y) / size);
	vec4 c = texel(uv - vec2(o.x, o.y - sign(o.y)) / size);
	return a + abs(o.x) * (b - a) + abs(o.y) * (c - a);
}
float bayer2(vec2 a) { a = floor(a); return fract(a.x / 2.0 + a.y * a.y * 0.75); }
vec4 surface(vec2 uv, vec2 at) {
	vec4 c = color * v_color * vec4(vec3(v_shade), 1.0);
	if (textured) c *= three_point(uv);
	if (c.a < cut) discard;
	c.rgb = mix(c.rgb, vec3(1.0), flash);
	c.rgb = mix(c.rgb, fog_color.rgb, clamp((v_depth - fog_range.x) / (fog_range.y - fog_range.x), 0.0, 1.0));
	float d = bayer2(0.5 * at) * 0.25 + bayer2(at);
	return vec4(mix(c.rgb, floor(c.rgb * 31.0 + d) / 31.0, n64_dither), c.a);
}
