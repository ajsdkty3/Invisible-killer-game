shader_type canvas_item;

uniform float invisible_amount : hint_range(0.0, 1.0) = 0.0;
uniform float pulse_speed : hint_range(0.0, 10.0) = 3.2;
uniform float distortion_strength : hint_range(0.0, 8.0) = 1.8;


float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453123);
}


void vertex() {
	if (invisible_amount <= 0.0) {
		return;
	}

	float t = TIME * pulse_speed;
	float wobble = sin(VERTEX.y * 0.22 + t * 2.1) + cos(VERTEX.x * 0.18 - t * 1.7);
	VERTEX.xy += normalize(vec2(VERTEX.x + 0.01, VERTEX.y + 0.01)) * wobble * distortion_strength * invisible_amount * 0.35;
}


void fragment() {
	vec4 base = COLOR;
	if (invisible_amount <= 0.0) {
		COLOR = base;
		return;
	}

	float t = TIME * pulse_speed;
	float n = hash(UV * 18.0 + vec2(t * 0.3, -t * 0.25));
	float band = sin((UV.y + t * 0.12) * 24.0) * 0.5 + 0.5;
	float edge_distance = min(min(UV.x, 1.0 - UV.x), min(UV.y, 1.0 - UV.y));
	float inner = smoothstep(0.0, 0.16, edge_distance);
	float edge_glow = 1.0 - smoothstep(0.05, 0.2, edge_distance);
	float shimmer = mix(0.78, 1.12, n) + band * 0.06;

	vec3 tint = mix(base.rgb, vec3(0.78, 0.94, 1.0), 0.52);
	tint += vec3(0.2, 0.3, 0.38) * edge_glow * invisible_amount;
	float alpha = mix(base.a, 0.22 + band * 0.05, invisible_amount);
	alpha *= mix(0.72, 1.0, inner);

	COLOR = vec4(tint * shimmer, alpha);
}
