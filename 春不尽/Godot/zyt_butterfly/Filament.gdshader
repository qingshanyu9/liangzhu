shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, shadows_disabled;
global uniform float spring_time;
void fragment() {
    float age=clamp(UV.y,0.,1.);
    float taper=pow(1.-age,1.39)*smoothstep(.0,.079,age);
    float angle=abs(dot(normalize(NORMAL),VIEW));
    float sheen=pow(angle,2.8)*.33+.052;
    float pulse=1.+.17*sin(age*21.-spring_time*5.6);
    vec3 c=COLOR.rgb*(sheen*taper*COLOR.a*pulse);
    ALBEDO=OUTPUT_IS_SRGB ? c : pow(max(c,vec3(0.)),vec3(1.49));
    ALPHA=1.;
}
