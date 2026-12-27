shader_type canvas_item;
render_mode unshaded;
/* One low-frequency screen sample behind stationery; the outer world continues
   to move, while the strokes on the leaf stay sharp. */
uniform sampler2D scenery : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform float blur_level = 2.4;
uniform float amount = 0.54;
void fragment() {
	vec2 s = SCREEN_UV - vec2(0.5);
	float vig = smoothstep(0.18,0.54,dot(s,s));
	vec3 sample_rgb = textureLod(scenery,SCREEN_UV,blur_level).rgb;
	vec3 shadow = vec3(0.072,0.060,0.074);
	COLOR = vec4(mix(sample_rgb,shadow,amount + vig*0.19),COLOR.a);
}

