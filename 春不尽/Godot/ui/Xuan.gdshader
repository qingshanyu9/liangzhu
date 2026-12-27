shader_type canvas_item;
render_mode unshaded;

uniform vec4 dye : source_color = vec4(1.0, 0.9725, 0.89, 1.0);
uniform vec2 extent = vec2(467.0, 552.0);
uniform float seed = 0.0;
uniform float pressed = 1.0;

float hash2d(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * vec3(.1031, .1030, .0973));
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x+p3.y)*p3.z);
}
float noise(vec2 p) {
	vec2 f = fract(p);
	f = f*f*(3.0-2.0*f);
	vec2 cell = floor(p);
	vec2 dx = vec2(1.,0.);
	return mix(mix(hash2d(cell),hash2d(cell+dx),f.x),
		mix(hash2d(cell+dx.yx), hash2d(cell+vec2(1.)), f.x), f.y);
}
void fragment() {
	vec2 p = UV * extent;
	vec2 s = p+vec2(seed * 5.76, seed * 8.72);
	vec2 edge = min(UV, vec2(1.0)-UV)*extent;
	float dist = min(edge.x, edge.y);
	float cloud = noise(s*0.026)*0.67 + noise(s*0.089)*0.33;
	float tint = cloud*0.038 + 0.011*hash2d(floor(s*1.5)) + 0.022*noise(s*0.46);
	float fibers = noise(mat2(vec2(0.13,0.33),vec2(-0.048,1.24))*s);
	float grain = 0.006*(fibers-0.5);
	float dark = (1.0-smoothstep(0.0,5.0,dist)) * (0.022+0.034*cloud);
	float scuff = 0.005*(1.0-smoothstep(7.0,24.0,dist));
	float light = dot(UV-0.5,vec2(0.025,-0.042)) + 0.019*sin(8.*UV.x+UV.y);
	float fold = 0.;
	if(pressed>0.5) {
		float y = abs(UV.y-0.516)*extent.y;
		fold = -0.021*(1.0-smoothstep(0.0,11.,y)) + 0.016*(1.0-smoothstep(0.0,2.5,y));
	}
	vec3 rgb = dye.rgb+vec3(tint+grain+fold+light-0.048)-vec3(0.88,1.15,1.32)*(dark+scuff);
	COLOR = vec4(rgb,dye.a*COLOR.a);
}
