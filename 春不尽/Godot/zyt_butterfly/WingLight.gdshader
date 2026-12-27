shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

// 直接读取 GLB 中的 1254 × 1254 蝶翼原画。
uniform sampler2D drawing : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float underside : hint_range(0.0, 1.0) = 0.0;
uniform float light_power : hint_range(0.0, 2.0) = 1.0;
uniform float shimmer : hint_range(0.0, 1.0) = 0.4;
uniform float phase = 0.0;

void fragment() {
    vec3 painted = texture(drawing, UV).rgb;
    vec3 tex = OUTPUT_IS_SRGB ? painted : pow(max(painted,vec3(0.0)),vec3(0.45455));
    float ink = dot(tex,vec3(0.2126,0.7152,0.0722));
    vec3 dark = vec3(0.075,0.079,0.15);
    tex = mix(dark + tex * 0.42, tex, smoothstep(0.03,0.39,ink));
    // 蝶翼取原画的浅粉、天青和墨线，保留薄翼透光。
    float d = dot(normalize(NORMAL),normalize(vec3(-0.34,0.59,0.74)));
    float fresnel = pow(1.0 - clamp(dot(VIEW,NORMAL),0.0,1.0),2.2);
    float fan = abs(UV.x-.5);
    float w = .5+.5*sin(11.0*fan-8.0*UV.y+phase);
    vec3 pearl = mix(vec3(.82,.93,1.0),vec3(1.0,.85,.90),w);
    float lum = .72 + .127*clamp(.52+.49*d,0.0,1.0) + .092*light_power - .11*underside;
    vec3 trans = mix(vec3(.97,.985,1.0),vec3(.845,.932,1.0),underside);
    vec3 res = tex * lum * trans;
    res += pearl*(.03+.12*fresnel)*light_power*(.59+.24*shimmer);
    res += (.009+.017*shimmer)*light_power*vec3(.55,.79,.96)*smoothstep(.37,.98,ink);
    res = clamp(res,vec3(.0),vec3(1.0));
    vec3 hue=OUTPUT_IS_SRGB ? res : pow(res,vec3(2.2));
    float scales=.5+.5*sin(489.0*UV.x+12.7*sin(125.*UV.y));
    ALBEDO=hue*.78;
    ROUGHNESS=.41+.24*scales;
    METALLIC=.105;
    SPECULAR=.45;
    RIM=.28;
    RIM_TINT=.44;
    BACKLIGHT=hue*.66;
    EMISSION=hue*(.34+.13*light_power)+.073*fresnel*pearl;
}
