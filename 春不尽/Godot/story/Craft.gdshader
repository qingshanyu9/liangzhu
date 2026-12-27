shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
global uniform float spring_time;
uniform int grain_class=0; // stone, cedar, lacquer, brass, bronze, lantern paper, earth, leaves, petals
uniform vec3 hero=vec3(0.);
varying vec3 local;
varying vec3 wpos;
varying vec3 base;
varying vec3 vertex_light;
float rnd(vec3 p){
    p=fract(p*vec3(.1031,.11369,.13787));
    p+=dot(p,p.yzx+19.19);
    return fract((p.x+p.y)*p.z);
}
float value3(vec3 p){
    vec3 i=floor(p);
    vec3 f=fract(p);
    f=f*f*(3.-f*2.);
    vec2 ax=mix(vec2(rnd(i),rnd(i+vec3(0,1,0))),vec2(rnd(i+vec3(1,0,0)),rnd(i+vec3(1,1,0))),f.x);
    i.z+=1.;
    vec2 bx=mix(vec2(rnd(i),rnd(i+vec3(0,1,0))),vec2(rnd(i+vec3(1,0,0)),rnd(i+vec3(1,1,0))),f.x);
    return mix(mix(ax.x,ax.y,f.y),mix(bx.x,bx.y,f.y),f.z);
}
void vertex(){
    vec3 p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
    if(grain_class==7 || grain_class==8){
        float amplitude=.014*sin(p.x*2.6+p.z*1.2+spring_time*1.76)+.007*sin(p.y*9.+spring_time*2.91);
        VERTEX.x+=amplitude;
        VERTEX.z-=amplitude*.53;
    }
    wpos=p;
    local=VERTEX;
    base=COLOR.rgb;
    vertex_light=NORMAL;
}
void fragment(){
    vec3 n=normalize((FRONT_FACING?1.:-1.)*NORMAL);
    float broad=value3(local*3.51);
    float fleck=value3(local*40.+vec3(.1,1.2,.56));
    float fine=value3(local*143.);
    float s=1.-max(.0,dot(n,VIEW));
    float rough=.71;
    float metal=.016;
    vec3 c=base;
    float height=fine;
    float scatter=.0;
    float energy=.012;
    if (grain_class==1 || grain_class==2) {
        float transverse=dot(abs(vertex_light),vec3(.58,.12,.30));
        float curve_sway=3.2*broad+.41*fleck;
        float rings=sin(local.x*199.+local.y*105.+local.z*25.+curve_sway+transverse);
        float satin=sin(local.x*613.+local.z*16.+curve_sway*2.1);
        float wave=.49+.27*rings+.18*satin+.39*(fine-.5);
        float cracks=smoothstep(.58,.93,wave);
        height=.68*wave+.357*fleck;
        c*=.83+.34*broad+.14*fine-.21*cracks;
        rough=(grain_class==1?.53:.41)+.17*(wave-.49);
        scatter=.046;
    } else if (grain_class==3 || grain_class==4) {
        c*=.81+.24*fleck+.15*fine;
        c=mix(c,c*vec3(.49,.83,.79),.4*smoothstep(.52,.87,1.-broad));
        rough=(grain_class==3?.245:.391)+.12*fine;
        metal=.76;
        energy=.046;
    } else if (grain_class==5) {
        float light=1.+.046*sin(spring_time*7.71+local.y*1.53)+.015*sin(spring_time*13.53);
        float wick=1.-smoothstep(.026,.14,length(local.xz));
        energy=(2.91+wick)*light;
        c=base*vec3(1.,.917,.802);
        scatter=.65;
    } else if (grain_class==7 || grain_class==8) {
        c*=.78+.29*fleck+.08*fine;
        rough=.84;
        scatter=.48;
        energy=grain_class==8?.124:.052;
    } else {
        float scar=.7*broad+.16*fleck+.14*fine;
        float fossil=smoothstep(.912,.997,cos(local.x*12.+local.z*9.35+broad*3.93+fleck*.61));
        float speck=1.-smoothstep(.08,.215,fine);
        c*=.697+.46*scar+.15*fine-.055*fossil-.24*speck;
        rough=.79-.15*fine;
        height=scar+.16*fine-.03*fossil;
        if(grain_class==6) {
            c=mix(c,vec3(.075,.055,.023),smoothstep(.41,.71,scar));
            rough=.912;
        }
    }
    vec2 shade=wpos.xz-hero.xz;
    float occlusion=1.-.49*(1.-smoothstep(.04,.54,length(shade)))*(1.-smoothstep(.0,.56,abs(wpos.y-hero.y)));
    c*=occlusion;
    float strength=grain_class==5?.08:.37;
    n=normalize(n+vec3(clamp(vec2(-dFdx(height),dFdy(height))*strength,vec2(-.081),vec2(.081)),0.));
    NORMAL=n;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
    // 顶点染色采用线性分量，GLES 在 sRGB 空间照明，单独补回暗部层次。
    vec3 ink_srgb=sqrt(max(c,vec3(0.)));
    c=mix(c,ink_srgb,.43);
#endif
    ALBEDO=c;
    BACKLIGHT=c*scatter;
    ROUGHNESS=rough;
    SPECULAR=.371;
    METALLIC=metal;
    EMISSION=c*energy;
}
