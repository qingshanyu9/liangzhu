shader_type spatial;
render_mode cull_disabled,diffuse_burley,specular_schlick_ggx;
global uniform float spring_time;
uniform int family : hint_enum("Ink","Thicket","Floret","Fall")=0;
uniform int kind=0;
uniform int quality_level=3;
uniform float wind=0.;
uniform float luminous=0.;
uniform vec3 hero=vec3(-100.);
uniform float richness=1.;
uniform vec3 wash:source_color=vec3(1.);
uniform float tint=0.;
uniform float mirror_y=-128.;
uniform int palette=1;
uniform int plant=0;
uniform float gust=0.;
uniform int chapter=1;
uniform vec3 shadeA:source_color=vec3(1.,.68,.78);
uniform vec3 shadeB:source_color=vec3(1.,.94,.89);
uniform bool motes = false;
uniform vec3 wake=vec3(0.);
uniform float floor_y=-1.;
uniform bool terrace=false;
varying vec3 world;
varying float pulse;
varying vec4 branch_tint;

mat3 orient(float a,float b,float c){
    float s=sin(a),u=sin(b),v=sin(c);
    float x=cos(a),y=cos(b),z=cos(c);
    return mat3(vec3(x*y,s*y,-u),vec3(x*u*v-s*z,s*u*v+x*z,y*v),vec3(x*u*z+s*v,s*u*z-x*v,y*z));
}
void vertex(){
    world=vec3(0.);
    pulse=1.;
    branch_tint=vec4(1.);
    if(family==0){
        // Ink
        world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
        float t=spring_time*1.27+world.x*1.24+world.z*.49+world.y;
        float wave=sin(t)+.63*sin(t*.41+spring_time*.49);
        float amount=kind==5?wind*UV.y:wind;
        VERTEX+=amount*vec3(wave,.42*sin(t*1.21)+.26*cos(t*1.753),.66*cos(t*.81));
        pulse=1.+.109*sin(world.x*1.88+world.y*.7)*cos(world.y*.46+world.z*1.48)+.061*wave;
    }else if(family==1){
        // Thicket
        world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
        float tip=plant==5?UV.y:clamp(UV.x*.69+UV.y*.26,.0,1.);
        float t=spring_time*1.33+world.z*.82+world.x*.93+world.y*.161;
        float b=sin(t)+.36*sin(t*1.7+.71*spring_time)+.24*cos(world.y*1.47+spring_time*.54);
        float n=.77*tip+.34*tip*tip;
        vec3 away=world-hero;
        float brush=1.-smoothstep(.06,.79,length(away));
        VERTEX+=gust*n*vec3(b,.19*cos(t*1.57),.58*sin(t*1.17+spring_time*.57));
        VERTEX+=normalize(away+vec3(.00001))*tip*.079*brush;
        pulse=.87+.133*sin(world.x*2.7+cos(world.y*3.3)+world.z*.95)+.054*sin(world.z*6.41+world.x*3.46+world.y*5.1+spring_time*.6);
    }else if(family==2){
        // Floret
        vec3 a=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
        float breeze_curve=sin(spring_time*1.44+a.x*.96+a.z*.36)+.3*sin(spring_time*2.64+a.y*2.);
        float t=max(0.,VERTEX.y);
        vec3 motion=vec3(1.0,.25,.53)*t*t*.039*breeze_curve;
        vec3 near=a-(hero+vec3(.0,1.09,.0));
        float contact=1.-smoothstep(.12,.64,length(near));
        motion+=normalize(near+vec3(.0001))*contact*.11*t;
        mat3 basis=mat3(MODEL_MATRIX);
        vec3 sq=vec3(dot(basis[0],basis[0]),dot(basis[1],basis[1]),dot(basis[2],basis[2]));
        VERTEX+=transpose(basis)*motion/max(sq,vec3(.00001));
        world=a+motion;
        pulse=smoothstep(.0,.09,COLOR.g-COLOR.r);
        branch_tint.rgb=INSTANCE_CUSTOM.rgb;
        branch_tint.a=INSTANCE_CUSTOM.a;
    }else if(family==3){
        // Fall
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
        pulse=.69+.31*sin(phase+spring_time*freq*1.47);
        float sz=.045+.039*random.w;
        if(motes){sz=(.0038+.012*random.w)*pulse;}
        float visible_part=(motes?smoothstep(.13,.39,h):smoothstep(-2.14,-1.23,h))*(1.-smoothstep(height-1.,height,h))*smoothstep(.32,1.1,distance(CAMERA_POSITION_WORLD,pos));
        VERTEX=pos-start+turn*VERTEX*sz*visible_part;
        NORMAL=turn*NORMAL;
        branch_tint.rgb=mix(shadeA,shadeB,random.y);
    }
}
void fragment(){
    if(family==0){
        // Ink
        if((CAMERA_VISIBLE_LAYERS & 16384u)!=0u && world.y<mirror_y-.011)discard;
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
            radiance+=2.71*amber*(.961+.04*sin(spring_time*2.1+world.x));
            rough=.54;
        }else if(kind==4){
            metal=.76;
            rough=.31;
        }else if(luminous>.1){
            float face=.84+.16*(1.-rim*rim);
            radiance+=face*luminous*(.944+.058*sin(spring_time*2.23+world.x+world.z*.62));
        }
        vec2 delta=(hero.xz-world.xz)*vec2(1.18,.82);
        float ao=1.-.53*(1.-smoothstep(.0,.35,length(delta)))*(1.-smoothstep(.0,.54,abs(hero.y-world.y)));
        c=mix(c,c*wash,tint)*ao;
        c=max(vec3(0.),mix(vec3(dot(c,vec3(.2126,.7152,.0722))),c,richness));
        NORMAL=n;
        ALBEDO=c;
        BACKLIGHT=(kind==3||kind==5||kind==6)?c*.39:vec3(.0);
        METALLIC=metal;
        SPECULAR=.318;
        ROUGHNESS=rough;
        EMISSION=c*radiance;
    }else if(family==1){
        // Thicket
        if((CAMERA_VISIBLE_LAYERS & 16384u)!=0u && world.y<mirror_y-.011)discard;
        vec3 c=COLOR.rgb;
        vec3 n=normalize(FRONT_FACING?NORMAL:-NORMAL);
        vec3 up=VIEW_MATRIX[1].xyz;
        float fiber=cos(122.*UV.y+world.x*3.43)*.037*(1.-smoothstep(.008,.025,fwidth(UV.y)));
        float leaf=clamp(c.g-c.r+.32,.0,1.);
        float graz=pow(1.-clamp(abs(dot(n,VIEW)),0.,1.),3.);
        float top=smoothstep(.19,.94,UV.y);
        c*=pulse*(.97+.075*top+fiber);
        c+=vec3(.029,.027,.0017)*top*leaf;
        if(plant==5)c*=.69+.43*top;
        NORMAL=normalize(n*.52+up*.65);
        ALBEDO=c;
        BACKLIGHT=c*(.41+.11*top);
        ROUGHNESS=.73-.14*top;
        SPECULAR=.25;
        EMISSION=c*(.063+.082*graz+.043*UV.x);
    }else if(family==2){
        // Floret
        if((CAMERA_VISIBLE_LAYERS & 16384u)!=0u && world.y<mirror_y-.011)discard;
        vec3 n=normalize(FRONT_FACING?NORMAL:-NORMAL);
        vec3 up=(VIEW_MATRIX*vec4(0.,1.,0.,0.)).xyz;
        vec3 c=COLOR.rgb;
        float leaf=pulse;
        float fiber=sin(world.x*202.+world.y*113.+world.z*44.)*sin(world.y*83.-world.z*55.);
        float variability=.89+.17*branch_tint.a+.043*fiber;
        float lamp=step(.58,c.r)*step(.12,c.g)*step(c.b,.13);
        float petal=smoothstep(.14,.56,c.r+c.b)*(1.-leaf);
        float canopy=.90+.12*sin(world.x*1.44+world.y*2.23)*sin(world.z*2.412);
        c*=mix(vec3(.82),branch_tint.rgb,.67+.26*petal);
        c*=variability*canopy;
        if (chapter==1){
            c*=mix(vec3(.94,1.035,1.24),vec3(1.08,.90,.974),petal);
            c+=vec3(.036,.003,.021)*petal;
        }
        if (chapter==3)c+=vec3(.049,.092,.2)*petal;
        // 沿单瓣 UV 顺势画出细脉，瓣尖透暖光，避开绿色萼片和枝梗。
        if(UV.y>.018){
            float band=UV.x*2.-1.;
            float spread=band*(9.3-2.4*UV.y);
            float filament=cos(6.28318*(spread+.21*sin(2.7*UV.y+band*2.3)));
            float vein=smoothstep(.69,.97,filament)*smoothstep(.12,.54,UV.y)*(1.-smoothstep(.68,.97,UV.y));
            c*=1.-.094*vein;
            c+=vec3(.061,.037,.021)*smoothstep(.73,1.,UV.y);
        }
        float grazing=pow(clamp(1.-abs(dot(VIEW,n)),0.,1.),3.);
        NORMAL=normalize(n*.87+up*.39);
        ALBEDO=c;
        ROUGHNESS=.78-.13*petal;
        SPECULAR=.27;
        EMISSION=c*(.063+.087*petal+.04*grazing+.076*lamp);
        BACKLIGHT=c*(.26+.22*petal);
    }else if(family==3){
        // Fall
        if(!FRONT_FACING)NORMAL=-NORMAL;
        if(motes){
            ALBEDO=vec3(0.);
            EMISSION=branch_tint.rgb*(2.3+pulse*2.6);
            ROUGHNESS=1.;
        }else{
            float stem=smoothstep(.0,.76,UV.y);
            float rib=pow(max(0.,cos((UV.x-.5)*18.5+sin(UV.y*4.))),11.);
            ALBEDO=branch_tint.rgb*mix(vec3(.73,.47,.50),vec3(1.15,1.,1.),stem)*(.94+.06*rib);
            ROUGHNESS=.69;
            SPECULAR=.27;
            BACKLIGHT=ALBEDO*.42;
            EMISSION=ALBEDO*(.12+.12*stem);
        }
    }
}
