shader_type spatial;
render_mode cull_disabled, depth_draw_opaque, diffuse_burley, specular_schlick_ggx;

// 所有服色依然取自原贴图和线性顶点色。使用原模型的展开坐标，保留相关笔触。
uniform sampler2D cloth : source_color, hint_default_white, filter_linear_mipmap_anisotropic, repeat_disable;
uniform bool has_texture = true;
uniform int finish : hint_enum("Silk","Portrait","Hair","Embroidery","Pearl","Thread","Matte","Gilt") = 0;

uniform sampler2D rest_map : filter_nearest, repeat_disable;
varying vec3 cutting;

void vertex() {
    if (!has_texture && finish == 0) {
        ivec2 idx = ivec2(VERTEX_ID % 128, VERTEX_ID / 128);
        cutting = texelFetch(rest_map, idx, 0).rgb;
    } else {
        cutting = vec3(0.0);
    }
}

void fragment() {
    vec3 n = normalize(NORMAL);
    if (dot(n, VIEW) < 0.0) n = -n;
    NORMAL = n;
    vec3 tex = has_texture ? texture(cloth, UV).rgb : vec3(1.0);
    vec3 tint = COLOR.rgb;
    if (OUTPUT_IS_SRGB) tint = pow(max(tint, vec3(0.0)), vec3(0.454545));
    vec3 dye = clamp(tex * tint, vec3(0.0), vec3(1.0));
    float facing = clamp(dot(n, VIEW), 0.0, 1.0);
    float edge = pow(1.0 - facing, 3.0);
    float up = 0.5 + 0.5 * (INV_VIEW_MATRIX * vec4(n,0.0)).y;

    // 远处自动滤掉小于一像素的纹理起伏。经纬只影响高光，不重绘衣纹。
    float rough = 0.514;
    float spec = 0.314;
    float metal = 0.0;
    float bias = 0.718;
    float fill = 0.221;
    float cross_light = 0.039;
    float fuzz = 0.095;
    float stretch = 0.0;
    if (finish == 0 && has_texture) {
        vec2 warp = vec2(UV.x+0.18*UV.y,UV.y-0.12*UV.x) * vec2(114.0,154.0);
        vec2 keep = 1.0-smoothstep(vec2(0.165),vec2(0.49),fwidth(warp));
        float thread = dot(cos(TAU*warp),keep)*0.5;
        rough += 0.051 * thread;
        spec += 0.026 * thread;
        stretch = 0.31;
    } else if (finish == 0) {
        // 由静止版型贴合原服装，动作时面料随裙摆共同弯折。高光随经纬方向改变。
        vec3 p = cutting * vec3(131.0,175.0,139.0);
        vec3 ww = vec3(p.x+0.11*p.z,p.y+0.084*p.x,p.z-0.13*p.x);
        vec3 show = 1.0-smoothstep(vec3(0.13),vec3(0.50),fwidth(ww));
        float silk = dot(cos(TAU*ww),show)*0.333;
        float chamfer = cos(49.0*(cutting.x+0.91*cutting.z)) * cos(43.0*cutting.y);
        float petal = 0.5 + 0.5*cos(6.283*chamfer);
        float imp = smoothstep(0.38,0.92,petal)*(1.0-smoothstep(0.004,0.012,fwidth(cutting.y)));
        rough += 0.052*silk - 0.031*imp;
        spec += 0.042*silk + 0.034*imp;
        bias += 0.015*imp;
        stretch = 0.18;
    } else if (finish == 1) {
        // 面、衣领、帽发合在同一片 UV 上。暖色肌肤保留红调透光，
        // 眉眼和鬓角用相同的动态光源，但减弱反光，避免叠上油亮的白斑。
        float skin = smoothstep(0.09,0.51,dye.r) * smoothstep(-0.04,0.09,dye.r-dye.b);
        rough = 0.64 + skin*0.074;
        spec = 0.235 - skin*0.054;
        bias = 0.451;
        fill = 0.449 + 0.073*skin;
        cross_light = 0.039 + 0.015*skin;
        fuzz = 0.022;
    } else if (finish == 2) {
        // 长发的 V 轴沿发梢延伸，细笔触调节各束的粗糙度和高光。
        float stroke = smoothstep(0.43,0.88,tex.r);
        float tip = smoothstep(0.10,0.40,UV.y);
        rough = 0.483 - 0.114*stroke*tip;
        spec = 0.318 + 0.084*stroke;
        bias = 0.665;
        fill = 0.394;
        cross_light = 0.047;
        stretch = 0.72;
        fuzz = 0.07;
    } else if (finish == 3 || finish == 7) {
        // 织金与金丝轮廓由原有绣线网格构成。保留非金色丝线的柔和反光。
        float gold = finish==7 ? 1.0 : smoothstep(0.14,0.52,dye.g)*smoothstep(0.01,0.19,dye.r-dye.b);
        rough = 0.44 - 0.094*gold;
        spec = 0.39;
        metal = 0.44*gold;
        bias = 0.771;
        fill = 0.229;
        cross_light = 0.043*(1.0-gold);
        fuzz = 0.075;
    } else if (finish == 4) {
        rough = 0.30;
        spec = 0.43;
        fill = 0.21;
        cross_light = 0.045;
        fuzz = 0.0;
    } else if (finish == 5) {
        // 木偶的细线保留原颜色，在背光处也能辨出。
        rough = 0.48;
        spec = 0.245;
        bias = 0.61;
        fill = 0.412;
        cross_light = 0.09;
        fuzz = 0.045;
    } else if (finish == 6) {
        rough = 0.72;
        spec = 0.28;
        cross_light = 0.006;
        fuzz = 0.0;
    }
    // 在紫、橘两种偏色明显的夜景保留原绯红绢料与淡紫发丝的色相。
    if (finish == 0) {
        float red = smoothstep(0.055,0.265,dye.r-max(dye.g,dye.b));
        fill += 0.136*red;
        bias -= 0.110*red;
        spec -= 0.066*red;
    }
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
    // OpenGL 的混光空间与移动及桌面渲染不同，平衡日景背光处与直射光的明暗。
    float srgb_fill = pow(fill,finish == 0 ? 0.361 : 0.435);
    bias -= 0.858*(srgb_fill-fill);
    fill = srgb_fill;
    spec *= 0.83;
#endif
    ALBEDO = dye * (bias + edge*fuzz);
    METALLIC = metal;
    SPECULAR = spec;
    ROUGHNESS = rough;
    ANISOTROPY = stretch;
    ANISOTROPY_FLOW = vec2(1.0,0.0);
    BACKLIGHT = dye * cross_light * (finish==1 ? vec3(1.0,0.63,0.49) : vec3(1.0));
    // 微弱漫反射补色保住暗部笔触。主光、天光、接触阴影和反射仍由引擎计算。
    vec3 bounce = finish==2 ? vec3(1.055,0.98,1.067) : vec3(1.0);
    EMISSION = dye * bounce * fill * (0.85 + 0.27*up);
}
