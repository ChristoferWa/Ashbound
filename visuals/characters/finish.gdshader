shader_type canvas_item;

uniform vec4 accent : source_color;
uniform int tier;
uniform float phase;
uniform float intensity = 1.0;

void fragment() {
	vec4 metal = texture(TEXTURE, UV);
	// Confine the enchantment to opaque equipment pixels.
	float energy = 0.13;
	if (tier >= 2) {
		float band = fract(UV.y + UV.x * 0.24 - phase);
		energy += 0.12 + (1.0 - smoothstep(0.0, 0.12, abs(band - 0.5))) * 0.47;
	}
	if (tier >= 3) {
		energy += 0.16 * step(0.65, sin(UV.y * 41.0 + phase * 6.283));
	}
	if (tier == 4) {
		float flare = max(0.0, sin(UV.y * 14.0 - phase * 12.566));
		metal.rgb += intensity * vec3(0.28, 0.22, 0.11) * flare * flare;
	}
	COLOR = vec4(metal.rgb + accent.rgb * energy * intensity, metal.a);
}
