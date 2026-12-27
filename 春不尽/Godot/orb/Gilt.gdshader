shader_type spatial;
render_mode diffuse_burley,specular_schlick_ggx;
uniform vec4 gold :source_color=vec4(1.0,0.77,0.36,1.0);
uniform float finish=0.29;
uniform float purity=0.88;
uniform float recess=0.0;
varying vec3 radial;
void vertex(){
    radial=normalize(MODEL_NORMAL_MATRIX*VERTEX);
}
void fragment(){
    vec3 v=normalize((INV_VIEW_MATRIX*vec4(VIEW,0.0)).xyz);
    vec3 n=normalize((INV_VIEW_MATRIX*vec4(NORMAL,0.0)).xyz);
    vec3 r=reflect(-v,n);
    float back=smoothstep(-0.2,0.76,dot(radial,n));
    float cavity=(0.52+0.48*back)*(1.0-0.47*recess);
    float sky=smoothstep(-0.16,0.48,r.y);
    float broad=smoothstep(0.62,1.0,dot(r,normalize(vec3(-0.46,0.83,0.34))));
    float glint=smoothstep(0.66,1.0,dot(r,normalize(vec3(0.44,0.2,-0.7))));
    vec3 fill=mix(vec3(.052,.03,.014),vec3(.44,.38,.32),sky);
    fill+=vec3(0.72,0.64,0.52)*(broad+glint*.65);
    RADIANCE=vec4(fill*cavity,.85);
    vec3 alloy=gold.rgb*vec3(.88,.67,.55)*COLOR.rgb;
    ALBEDO=alloy*(0.80+0.20*back);
    METALLIC=purity;
    ROUGHNESS=clamp(finish,.235,.47);
    SPECULAR=.47;
    AO=0.65+0.35*back;
    AO_LIGHT_AFFECT=.35;
    EMISSION=alloy*.042*cavity;
}
