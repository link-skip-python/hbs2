float cells(vec3 p) {
	return abs(noise(p) - 0.5) * 2.0;
}

vec3 tissue_face(int t, vec3 p, float seed, out float rough, out float h) {
	float n1 = noise(p * 300.0);
	float n2 = noise(p * 240.0);
	float n3 = noise(p * 60.0 + seed);
	rough = 0.3;
	h = n1 * 0.3;
	vec3 c;
	if (t == 0) {
		float pores = smoothstep(0.25, 0.05, cells(p * 260.0));
		c = mix(vec3(0.80, 0.70, 0.52), vec3(0.62, 0.42, 0.30), n2 * 0.6) * (1.0 - pores * 0.45);
		c = mix(c, vec3(0.45, 0.06, 0.04), pores * 0.5);
		rough = 0.45;
		h = 1.0 - pores;
	} else if (t == 22) {
		c = mix(vec3(0.70, 0.42, 0.12), vec3(0.42, 0.06, 0.03), smoothstep(0.35, 0.75, n2 + n1 * 0.3));
		rough = 0.25;
		h = 0.4 * n1;
	} else if (t == 2 || t == 13) {
		float bundle = cells(p * 170.0 + n3);
		float sheath = smoothstep(0.08, 0.0, abs(bundle - 0.55));
		c = mix(vec3(0.50, 0.062, 0.050), vec3(0.38, 0.040, 0.034), n2) * (0.93 + 0.14 * n1);
		c = mix(c, vec3(0.50, 0.26, 0.20), sheath * 0.12);
		rough = 0.28;
		h = 0.6 * (1.0 - sheath * 0.4) + 0.15 * n1;
	} else if (t == 1 || t == 3 || t == 14) {
		c = mix(vec3(0.82, 0.80, 0.74), vec3(0.70, 0.72, 0.78), n2);
		rough = 0.18;
		h = 0.2 * n1;
	} else if (t == 4) {
		c = mix(vec3(0.36, 0.028, 0.024), vec3(0.20, 0.012, 0.010), n2);
		rough = 0.12;
	} else if (t == 5) {
		c = mix(vec3(0.13, 0.012, 0.022), vec3(0.07, 0.006, 0.012), n2);
		rough = 0.12;
	} else if (t == 6) {
		float f = smoothstep(0.32, 0.22, cells(p * 600.0));
		c = mix(vec3(0.74, 0.62, 0.45), vec3(0.92, 0.86, 0.70), f);
		rough = 0.35;
		h = f;
	} else if (t == 7) {
		c = mix(vec3(0.55, 0.36, 0.33), vec3(0.47, 0.29, 0.27), n2);
		rough = 0.3;
	} else if (t == 8 || t == 9) {
		c = mix(vec3(0.86, 0.78, 0.70), vec3(0.80, 0.68, 0.60), n2);
		rough = 0.3;
	} else if (t == 10) {
		c = vec3(0.72, 0.62, 0.52);
	} else if (t == 11) {
		c = vec3(0.55, 0.52, 0.48);
		rough = 0.05;
	} else if (t == 12) {
		c = mix(vec3(0.92, 0.88, 0.76), vec3(0.85, 0.76, 0.58), n2);
		rough = 0.25;
	} else if (t == 15) {
		float a = cells(p * 520.0);
		c = mix(vec3(0.66, 0.26, 0.25), vec3(0.42, 0.10, 0.10), smoothstep(0.2, 0.7, n2 + n3 * 0.4));
		c *= 0.6 + 0.4 * smoothstep(0.1, 0.4, a);
		rough = 0.35;
		h = smoothstep(0.1, 0.45, a);
	} else if (t == 16) {
		c = mix(vec3(0.42, 0.065, 0.050), vec3(0.30, 0.038, 0.030), n2);
		rough = 0.3;
	} else if (t == 17) {
		float l = smoothstep(0.1, 0.0, abs(cells(p * 150.0) - 0.6));
		c = mix(vec3(0.30, 0.065, 0.042), vec3(0.42, 0.12, 0.07), l);
		rough = 0.15;
		h = l * 0.3;
	} else if (t == 18) {
		c = mix(vec3(0.60, 0.30, 0.22), vec3(0.36, 0.22, 0.10), smoothstep(0.4, 0.7, n3));
		rough = 0.2;
	} else if (t == 19) {
		c = mix(vec3(0.66, 0.42, 0.28), vec3(0.48, 0.20, 0.14), n2);
		rough = 0.35;
	} else if (t == 20) {
		c = mix(vec3(0.42, 0.10, 0.07), vec3(0.56, 0.20, 0.15), n2);
		rough = 0.25;
	} else {
		c = mix(vec3(0.70, 0.52, 0.42), vec3(0.55, 0.32, 0.26), n2);
		rough = 0.3;
	}
	return c;
}
