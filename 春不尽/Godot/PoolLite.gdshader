shader_type spatial;
render_mode cull_disabled,specular_disabled;
global uniform float spring_time;
// 极低画质使用不读屏幕颜色和深度的独立通道，节省安卓设备显存带宽。
uniform sampler2D wave_map:filter_linear_mipmap,repeat_enable;
uniform vec3 lagoon:source_color=vec3(.08,.63,.69);
uniform vec3 glint:source_color=vec3(.74,1.,.92);
uniform vec4 wake=vec4(0.);
uniform vec4 impact=vec4(0.);
varying vec3 point;
void vertex(){
    point=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}
void fragment(){
    vec2 q=point.xz;
    float t=spring_time;
    vec4 a=texture(wave_map,q*vec2(.096,.155)+vec2(-.015,.004)*t)-.5;
    vec4 b=texture(wave_map,q*vec2(.189,.236)+vec2(.033,-.017)*t+a.xy*.031)-.5;
    vec2 wave=a.xy*.143+b.xy*.094;
    float speed=smoothstep(.16,2.41,length(wake.zw));
    vec2 v=q-wake.xy;
    float dist=length(v);
    float trail=(1.-smoothstep(.03,1.93,dist))*speed;
    wave+=v/max(.012,dist)*sin(dist*25.-t*4.)*.19*trail;
    float ring=length(q-impact.xy)-impact.z*1.64;
    float ripple=sin(ring*28.)*.11*impact.w*smoothstep(-.67,-.13,ring)*(1.-smoothstep(.0,.27,ring));
    wave+=vec2(ripple);
    NORMAL=normalize((VIEW_MATRIX*vec4(wave.x,1.,wave.y,0.)).xyz);
    float edge=1.-clamp(dot(NORMAL,VIEW),.0,1.);
    vec3 c=mix(lagoon,glint,(.041+.56*edge*edge*edge)*(.78+.37*b.z));
    c*=.92+.27*a.w+.32*b.y;
    ALBEDO=c*.45;
    EMISSION=c*.63+glint*(trail*.26+.023*ripple);
    ROUGHNESS=.67;
}
