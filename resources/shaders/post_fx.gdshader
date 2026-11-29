// Post-processing for the whole screen: chromatic aberration at the edges,
// vignette, film grain and ordered dithering. Applied by scenes/post_fx.tscn (an autoload).
//
// HOW: hint_screen_texture gives us a copy of everything already drawn this
// frame. We read it back, tweak the colors, and draw it on top.
shader_type canvas_item;

uniform sampler2D screen_tex : hint_screen_texture, filter_nearest;

group_uniforms grain;
// How strong the noise is. 0 = off.
uniform float grain_amount : hint_range(0.0, 0.3) = 0.045;
// Size of one grain "pixel" in screen pixels.
uniform float grain_size : hint_range(1.0, 4.0) = 1.0;
// How many times per second the grain pattern changes.
uniform float grain_fps : hint_range(1.0, 60.0) = 24.0;

group_uniforms vignette;
// How dark the corners get. 0 = off.
uniform float vignette_strength : hint_range(0.0, 1.0) = 0.38;
// Where the darkening starts (0 = center, ~0.9 = corners).
uniform float vignette_radius : hint_range(0.0, 1.5) = 0.85;
// How gradual the falloff is.
uniform float vignette_softness : hint_range(0.01, 1.5) = 0.6;

group_uniforms chromatic_aberration;
// Max red/blue split at the very edge, in screen pixels. 0 = off.
uniform float aberration_px : hint_range(0.0, 6.0) = 1.4;
// Distance from center where the split starts (0 = center, 0.7 = corners).
uniform float aberration_start : hint_range(0.0, 0.7) = 0.3;

group_uniforms dither;
// Color steps per channel. Fewer = more visible dither pattern. 0 = off.
uniform float dither_levels : hint_range(0.0, 64.0) = 24.0;
// 0 = plain banding, 1 = full ordered dither between the steps.
uniform float dither_strength : hint_range(0.0, 1.0) = 1.0;

// 4x4 Bayer matrix: a fixed checker-like pattern of thresholds 0..15.
// WHY: when we cut the colors down to a few steps, smooth gradients
// (sky, the mine light) turn into hard bands. Nudging each pixel up or
// down by this pattern before rounding mixes neighbouring steps into a
// cross-hatch, which the eye blends back into a smooth gradient.
// That's the classic retro "dithered" look.
float bayer4(vec2 p) {
	int x = int(mod(p.x, 4.0));
	int y = int(mod(p.y, 4.0));
	int i = x + y * 4;
	const float m[16] = float[16](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);
	return m[i] / 16.0 - 0.5 + 1.0 / 32.0;
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 c = uv - 0.5;
	float dist = length(c) * 1.41421;  // 0 at center, ~1 at the corners

	// Chromatic aberration: red pushed outward, blue inward, only near edges.
	float edge = smoothstep(aberration_start, 1.0, dist);
	vec2 off = normalize(c + 0.00001) * aberration_px * edge * SCREEN_PIXEL_SIZE;
	vec3 col;
	col.r = texture(screen_tex, uv + off).r;
	col.g = texture(screen_tex, uv).g;
	col.b = texture(screen_tex, uv - off).b;

	// Vignette
	float v = smoothstep(vignette_radius, vignette_radius - vignette_softness, dist);
	col *= mix(1.0 - vignette_strength, 1.0, v);

	// Grain (changes grain_fps times per second, not every frame = filmic)
	float t = floor(TIME * grain_fps);
	vec2 gp = floor(FRAGCOORD.xy / grain_size);
	float n = hash(gp + t * 17.13) - 0.5;
	col += n * grain_amount;

	// Dither + reduce colors (last, so grain/vignette get dithered too)
	if (dither_levels > 0.5) {
		float steps = dither_levels - 1.0;
		col = floor(col * steps + 0.5 + bayer4(FRAGCOORD.xy) * dither_strength) / steps;
	}

	COLOR = vec4(col, 1.0);
}
