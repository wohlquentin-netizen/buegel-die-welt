shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform vec3 fabric_color : source_color = vec3(0.35, 0.72, 1.0);
uniform vec3 dust_color : source_color = vec3(0.85, 0.77, 0.65);
uniform vec3 scorch_color : source_color = vec3(0.07, 0.04, 0.025);
uniform float pattern_type = 0.0;
uniform float roughness_value = 0.86;
uniform float rim_strength = 0.35;
uniform vec3 rim_color : source_color = vec3(0.75, 0.9, 1.0);

varying vec3 local_pos;
varying vec3 local_normal;

void vertex() {
	local_pos = VERTEX;
	local_normal = NORMAL;
}

float fabric_pattern(vec3 d) {
	// 0: Baumwolle (Leinwandbindung), 1: Seide, 2: Jeans (Köper),
	// 3: Samt, 4: Wolle, 5: Leinen
	float weave = 0.94 + 0.06 * sin(d.x * 195.0 + d.z * 85.0) * sin(d.y * 195.0 - d.z * 65.0);
	float satin = 0.91 + 0.09 * sin(d.y * 34.0 + d.x * 13.0) * sin(d.z * 11.0 + 1.3);
	float twill = 0.86 + 0.14 * sin((d.x + d.y * 0.65 + d.z * 0.9) * 132.0);
	float velvet = 0.9 + 0.1 * sin(d.x * 27.0 + d.y * 19.0) * sin(d.z * 31.0 + 0.7);
	float wool = 0.88 + 0.12 * sin(d.x * 52.0 + sin(d.z * 29.0) * 2.6) * sin(d.z * 58.0 + d.y * 21.0);
	float linen = 0.92 + 0.08 * sin(d.x * 122.0) * sin(d.y * 122.0) + 0.04 * sin(d.z * 28.0);
	float pat = weave;
	if (pattern_type > 0.5 && pattern_type < 1.5) {
		pat = satin;
	} else if (pattern_type > 1.5 && pattern_type < 2.5) {
		pat = twill;
	} else if (pattern_type > 2.5 && pattern_type < 3.5) {
		pat = velvet;
	} else if (pattern_type > 3.5 && pattern_type < 4.5) {
		pat = wool;
	} else if (pattern_type > 4.5) {
		pat = linen;
	}
	return pat;
}

void fragment() {
	vec3 d = normalize(local_pos);
	float pat = fabric_pattern(d);

	// COLOR.r = Glattheit (1 = fertig gebügelt), COLOR.g = Brandfleck
	float smooth_f = clamp(COLOR.r, 0.0, 1.0);
	float scorch = clamp(COLOR.g, 0.0, 1.0);

	vec3 fabric = fabric_color * pat;
	float dust_noise = 0.93 + 0.07 * sin(d.x * 17.0 + d.y * 11.0) * sin(d.z * 23.0 + 0.6);
	float crease_dark = 0.78 + 0.22 * smooth_f;
	vec3 dusty = dust_color * dust_noise * crease_dark;

	vec3 col = mix(dusty, fabric, smoothstep(0.12, 0.82, smooth_f));

	// Brandfleck: dunkler Kern, glühender Rand
	float burn_core = smoothstep(0.12, 0.72, scorch);
	float burn_ring = smoothstep(0.06, 0.38, scorch) * (1.0 - smoothstep(0.38, 0.78, scorch));
	col = mix(col, scorch_color, burn_core);
	col += vec3(0.5, 0.12, 0.02) * burn_ring;

	ALBEDO = col;
	ROUGHNESS = mix(roughness_value + 0.07, roughness_value, smooth_f);
	SPECULAR = 0.35;

	// Seide bekommt im glatten Zustand einen weichen Glanz
	if (pattern_type > 0.5 && pattern_type < 1.5) {
		ROUGHNESS = mix(0.62, 0.27, smooth_f);
		SPECULAR = 0.65;
		METALLIC = 0.05 * smooth_f;
	}

	// Samt wirkt an den Rändern weicher
	if (pattern_type > 2.5 && pattern_type < 3.5) {
		float fluff = smoothstep(-0.15, 0.75, dot(normalize(local_normal), normalize(local_pos)));
		ALBEDO *= mix(0.82, 1.08, fluff);
	}

	// Zarter Randglanz, der mit dem Glätten stärker wird
	float rim = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 3.0);
	EMISSION = rim_color * rim * rim_strength * (0.35 + 0.65 * smooth_f);
	// Brandflecken glimmen leicht
	EMISSION += vec3(0.35, 0.08, 0.015) * burn_ring * 0.8;
}
