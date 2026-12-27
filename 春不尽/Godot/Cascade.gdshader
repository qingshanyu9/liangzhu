shader_type spatial;
render_mode cull_back,depth_draw_never,diffuse_burley,specular_disabled;
global uniform float spring_time;
uniform sampler2D wave_map:filter_linear_mipmap,repeat_enable;
uniform vec3 mist:source_color=vec3(.22,.92,1.);
uniform bool foam=false;
uniform float mirror_y=-128.;
varying vec3 pos;
varying float age;
void vertex(){
    pos=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
    if(foam){
        age=fract(spring_time*(.89+.19*UV.x)+UV.x*121.118);
        float splash=4.*age*(1.-age);
        float spread=smoothstep(.67,.96,UV.x);
        VERTEX.x+=sin(52.7*UV.x)*age*(.06+.29*spread);
        VERTEX.y+=splash*(.12+.83*spread)-.14;
        VERTEX.z+=cos(69.3*UV.x)*age*(.06+.61*spread);
    }else{
        float ripple=sin(pos.y*3.7+spring_time*6.18+UV.x*47.3);
        float strength=.006+.047*smoothstep(.25,.99,UV.y);
        VERTEX.z+=strength*ripple;
        VERTEX.x+=strength*.82*cos(pos.y*4.1+spring_time*6.7+UV.x*83.71);
        age=.0;
    }
}
void fragment(){
    if((CAMERA_VISIBLE_LAYERS & 16384u)!=0u && pos.y<mirror_y-.017)discard;
    float t=spring_time*.89;
    float speed=UV.y-.37*t;
    vec2 st=vec2(pos.x*.893+.36*pos.z+UV.x*4.,speed);
    vec4 veil=texture(wave_map,st*vec2(.37,1.76)+vec2(0.,-.17*t));
    vec4 lines=texture(wave_map,st*vec2(1.36,6.47)+vec2(.016*veil.x,-.87*t));
    vec3 c=mix(COLOR.rgb,mist,.44);
    float air=smoothstep(.33,.86,.45*veil.r+.29*veil.g+.38*lines.b);
    float phase=UV.x;
    float fresnel=1.-clamp(abs(dot(VIEW,NORMAL)),.0,1.);
    float film=.80+.37*air+.24*lines.g;
    float alpha=.33+.16*phase+.24*air+.114*fresnel;
    if(foam){
        film=.96+.38*veil.x+.28*UV.y;
        alpha=.458*smoothstep(.0,.23,age)*(1.-smoothstep(.56,1.,age));
    }
    ALBEDO=c*film*.34;
    EMISSION=c*film*(.31+.24*air+.06*lines.a);
    ROUGHNESS=.64;
    ALPHA=alpha;
}
