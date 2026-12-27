shader_type spatial;
render_mode cull_disabled,diffuse_burley,specular_schlick_ggx;
global uniform float spring_time;
varying vec3 tint;
varying float brightness;
varying float visible_part;
uniform vec3 shadeA:source_color=vec3(1.,.68,.78);
uniform vec3 shadeB:source_color=vec3(1.,.94,.89);
uniform bool motes = false;
uniform vec3 wake=vec3(0.);
uniform float gust=0.;
uniform float floor_y=-1.;
uniform bool terrace=false;
mat3 orient(float a,float b,float c){
    float s=sin(a),u=sin(b),v=sin(c);
    float x=cos(a),y=cos(b),z=cos(c);
    return mat3(vec3(x*y,s*y,-u),vec3(x*u*v-s*z,s*u*v+x*z,y*v),vec3(x*u*z+s*v,s*u*z-x*v,y*z));
}
void vertex(){
    vec4 random=INSTANCE_CUSTOM;
    vec3 start=MODEL_MATRIX[3].xyz;
    float phase=6.28318*random.x;
    float freq=.72+.67*random.y;
    float t=(spring_time*.82+random.z*461.)*freq;
    float base=floor_y;
    float height=motes?13.:17.3;
    if(terrace && start.x>47.56 && abs(start.z-1.89)<12.7)base=1.761;
    float h=motes?mod(start.y+.079*t,height):mod(start.y-.77*t+2.16,height+2.16)-2.16;
    float airborne=motes?1.:smoothstep(-.046,.33,h);
    vec3 pos=vec3(start.x,base+h,start.z);
    float breeze=.69*sin(.34*spring_time-.197*start.x+.174*start.z);
    float near_person=1.-smoothstep(.15,2.18,length(pos-wake));
    float speed=.5+.99*random.w;
    pos.x+=sin(t*.83+phase)*.68+1.45*cos(t*.32-random.y)+breeze*speed;
    pos.z+=sin(t*.52+random.y)*.94+cos(t*.26+random.z)*.45+.27*breeze;
    pos.y+=airborne*(.13*sin(t*1.78+phase)+.17*breeze);
    if(!motes)pos.y=max(base+.012+.008*cos(phase+t*1.27),pos.y);
    pos+=(pos-wake+.61*vec3(.69,1.,.62))*near_person*gust*.58;
    float a=sin(phase+t*.75)*2.14+.27*t;
    mat3 tumble=orient(a,.78*sin(t*1.55+phase)+.55*t,t*.77+phase);
    mat3 skim=orient(.034*sin(t),phase+t*.138,.023*sin(t+phase));
    mat3 turn=skim*(1.-airborne)+tumble*airborne;
    brightness=.69+.31*sin(phase+spring_time*freq*1.47);
    float sz=.045+.039*random.w;
    if(motes){sz=(.0038+.012*random.w)*brightness;}
    visible_part=(motes?smoothstep(.13,.39,h):smoothstep(-2.14,-1.23,h))*(1.-smoothstep(height-1.,height,h))*smoothstep(.32,1.1,distance(CAMERA_POSITION_WORLD,pos));
    VERTEX=pos-start+turn*VERTEX*sz*visible_part;
    NORMAL=turn*NORMAL;
    tint=mix(shadeA,shadeB,random.y);
}
void fragment(){
    if(!FRONT_FACING)NORMAL=-NORMAL;
    if(motes){
        ALBEDO=vec3(0.);
        EMISSION=tint*(2.3+brightness*2.6);
        ROUGHNESS=1.;
    }else{
        float stem=smoothstep(.0,.76,UV.y);
        float rib=pow(max(0.,cos((UV.x-.5)*18.5+sin(UV.y*4.))),11.);
        ALBEDO=tint*mix(vec3(.73,.47,.50),vec3(1.15,1.,1.),stem)*(.94+.06*rib);
        ROUGHNESS=.69;
        SPECULAR=.27;
        BACKLIGHT=ALBEDO*.42;
        EMISSION=ALBEDO*(.12+.12*stem);
    }
}
