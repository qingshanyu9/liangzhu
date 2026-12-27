shader_type spatial;
render_mode cull_disabled,diffuse_burley,specular_schlick_ggx;
global uniform float spring_time;
uniform int kind=0;
uniform int quality_level=3;
uniform float wind=0.;
uniform float luminous=0.;
uniform vec3 hero=vec3(-100.);
uniform float richness=1.;
uniform vec3 wash:source_color=vec3(1.);
uniform float tint=0.;
uniform float mirror_y=-128.;
varying vec3 pos;
varying float pulse;
void vertex(){
    pos=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
    float t=spring_time*1.27+pos.x*1.24+pos.z*.49+pos.y;
    float wave=sin(t)+.63*sin(t*.41+spring_time*.49);
    float amount=kind==5?wind*UV.y:wind;
    VERTEX+=amount*vec3(wave,.42*sin(t*1.21)+.26*cos(t*1.753),.66*cos(t*.81));
    pulse=1.+.109*sin(pos.x*1.88+pos.y*.7)*cos(pos.y*.46+pos.z*1.48)+.061*wave;
}
void fragment(){
    if((CAMERA_VISIBLE_LAYERS & 16384u)!=0u && pos.y<mirror_y-.011)discard;
    vec3 n=normalize(FRONT_FACING?NORMAL:-NORMAL);
    float rim=1.-clamp(dot(n,VIEW),.0,1.);
    vec3 c=COLOR.rgb;
    float rough=.74;
    float metal=.0;
    float radiance=.022;
    if(kind==3||kind==5||kind==6){
        n=normalize(n*.61+VIEW_MATRIX[1].xyz*.57);
        c*=pulse;
        rough=.61;
        radiance=.071+.18*rim*rim;
        BACKLIGHT=.37*c;
    }else if(kind==7){
        float amber=smoothstep(.082,.301,c.r-c.b)*smoothstep(.38,.75,c.r);
        c=mix(c,vec3(1.,.49,.122),amber*.57);
        radiance+=2.71*amber*(.961+.04*sin(spring_time*2.1+pos.x));
        rough=.54;
    }else if(kind==4){
        metal=.76;
        rough=.31;
    }else if(luminous>.1){
        float face=.84+.16*(1.-rim*rim);
        radiance+=face*luminous*(.944+.058*sin(spring_time*2.23+pos.x+pos.z*.62));
    }
    vec2 delta=(hero.xz-pos.xz)*vec2(1.18,.82);
    float ao=1.-.53*(1.-smoothstep(.0,.35,length(delta)))*(1.-smoothstep(.0,.54,abs(hero.y-pos.y)));
    c=mix(c,c*wash,tint)*ao;
    c=max(vec3(0.),mix(vec3(dot(c,vec3(.2126,.7152,.0722))),c,richness));
    NORMAL=n;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
    // 顶点染色采用线性分量，GLES 在 sRGB 空间照明，单独补回暗部层次。
    vec3 ink_srgb=sqrt(max(c,vec3(0.)));
    c=mix(c,ink_srgb,.69);
#endif
    ALBEDO=c;
    BACKLIGHT=(kind==3||kind==5||kind==6)?c*.39:vec3(.0);
    METALLIC=metal;
    SPECULAR=.318;
    ROUGHNESS=rough;
    EMISSION=c*radiance;
}
