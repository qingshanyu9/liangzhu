shader_type spatial;
render_mode cull_disabled, depth_draw_opaque, diffuse_burley, specular_schlick_ggx;
#if CURRENT_RENDERER == RENDERER_FORWARD_PLUS
render_mode sss_mode_skin;
#endif
uniform sampler2D cloth : source_color, hint_default_white, filter_linear_mipmap_anisotropic, repeat_disable;
uniform bool has_texture = true;
uniform int finish = 1;

void fragment() {
    vec3 n = normalize(NORMAL);
    if (dot(n, VIEW) < 0.0) n = -n;
    NORMAL = n;
    vec3 tex = has_texture ? texture(cloth, UV).rgb : vec3(1.0);
    vec3 tint = COLOR.rgb;
    if (OUTPUT_IS_SRGB) tint = pow(max(tint, vec3(0.0)), vec3(0.454545));
    vec3 dye = clamp(tex * tint, vec3(0.0), vec3(1.0));
    // 头饰和面部共用原画 UV。用暖色遮罩仅让皮肤部分扩散，瞳孔和眉睫保留清晰边缘。
    float skin = smoothstep(0.09,0.51,dye.r) * smoothstep(-0.04,0.09,dye.r-dye.b);
    float up = 0.5 + 0.5 * (INV_VIEW_MATRIX * vec4(n,0.0)).y;
    float edge = pow(1.0-clamp(dot(n, VIEW),0.0,1.0),3.0);
    ALBEDO = dye * (0.451 + edge*0.022);
    ROUGHNESS = 0.64 + skin*0.074;
    SPECULAR = 0.235 - skin*0.054;
    BACKLIGHT = dye*(0.039 + 0.015*skin)*vec3(1.0,0.63,0.49);
    EMISSION = dye*(0.449+0.073*skin)*(0.85 + 0.27*up);
#if CURRENT_RENDERER == RENDERER_FORWARD_PLUS
    SSS_STRENGTH = 0.16*skin;
#endif
}
