shader_type spatial;
render_mode cull_disabled,diffuse_burley,specular_schlick_ggx;
global uniform float spring_time;
#include "res://Fibre.gdshaderinc"
uniform float mirror_y=-128.;
uniform float waterline=-1.3;
uniform int layer=0;
uniform int season=1;
uniform vec3 hero;
uniform vec4 resting_hand=vec4(0.);
varying vec3 world;
varying vec3 anchor;
varying float height;
void vertex(){
    world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
    anchor=VERTEX;
    height=COLOR.a;
    if(layer==3){
        float fl=spring_time*1.56+world.x*2.1+world.z*.85+sin(1.28*world.x-.47*spring_time)*1.8;
        float gust=.69*sin(fl)+.18*sin(2.18*fl)+.13*cos(fl*.5);
        VERTEX.x+=height*height*gust*.081;
        VERTEX.z+=height*(.029*cos(fl*1.21)-.02);
        VERTEX.y-=height*height*.013*abs(gust);
        // 叶尖轻轻避开鞋和衣摆，根部仍留在草坡上。
        vec2 away=world.xz-hero.xz;
        float touch=(1.-smoothstep(.06,.46,length(away)))*(1.-smoothstep(.17,.66,abs(world.y-hero.y)));
        VERTEX.xz+=away/max(.079,length(away))*(.098*height*touch);
        VERTEX.y-=.064*height*touch;
    }else if(layer==5 || layer==6 || layer==8){
        // 同一水纹逐顶点推起叶片和露珠。风向随时间微偏，不改变花茎的着生点。
        float lapping=sin(dot(world.xz,vec2(2.31,.86))+1.82*spring_time);
        float tacking=sin(dot(world.xz,vec2(-1.24,3.083))-.99*spring_time);
        float d=length(world.xz-hero.xz);
        float wake=(1.-smoothstep(.07,1.65,d))*(1.-smoothstep(.01,.95,abs(world.y-hero.y)));
        float swell=.0059*lapping+.0031*tacking+.012*wake*sin(6.7*d-3.95*spring_time);
        if(layer==8){
            // 实例的三个轴各自有独立的亚厘米缩放。
            vec3 a=MODEL_MATRIX[0].xyz, b=MODEL_MATRIX[1].xyz, c=MODEL_MATRIX[2].xyz;
            VERTEX+=swell*vec3(a.y,b.y,c.y)/max(vec3(.0000001),vec3(dot(a,a),dot(b,b),dot(c,c)));
        }else if(layer==5){
            VERTEX.y+=swell;
        }else{
            VERTEX.x+=.0042*tacking;
            VERTEX.y+=.23*swell;
        }
    }
}
void fragment(){
    if((CAMERA_VISIBLE_LAYERS & 16384u)!=0u && world.y<mirror_y-.011)discard;
    if(!FRONT_FACING)NORMAL=-NORMAL;
    vec3 n=normalize((INV_VIEW_MATRIX*vec4(NORMAL,0.)).xyz);
    vec3 c=COLOR.rgb;
    vec3 up=(VIEW_MATRIX*vec4(0,1,0,0)).xyz;
    // 高池外侧是低水位岩岸，边缘有少量渗水。
    vec2 bank=abs(world.xz-vec2(60.56,1.89))-vec2(13.,12.7);
    float terrace=season==1?1.-smoothstep(.0,.53,max(bank.x,bank.y)):.0;
    float water=mix(waterline,1.761,terrace);
    float wet=1.-smoothstep(-.04,.32,world.y-water);
    float edge=1.-clamp(dot(NORMAL,VIEW),.0,1.);
    vec3 light=vec3(0.);
    float gloss=.18;
    float bump=.0;
    vec2 coord=anchor.xz+anchor.y*vec2(.73,-.59);
    vec2 front=anchor.xy*.74;
    vec2 side=anchor.zy*.74;
    vec4 surface=texture(weave,coord*.719);
    if(layer==3){
        NORMAL=normalize(NORMAL*.23+.93*up);
        c*=vec3(.58,.62,.72)*(.89+.15*sin(world.x*1.7+world.z));
        light+=c*(.08+.061*height);
        BACKLIGHT=.32*c;
        gloss=.26+.14*height;
    }else if(layer==5){
        vec2 r=UV*2.-1.;
        float t=min(length(r),1.);
        float a=atan(r.x+.000001,r.y);
        float leaf=surface.b;
        float fleck=texture(weave,coord*4.79).g;
        float spoke=15.*a+.65*sin(4.*a+2.6*t)+.27*sin(7.*a+1.3*t)+.39*sin(6.7*t);
        float width=length(fwidth(r))*15./max(.043,t);
        float main_mask=1.-smoothstep(.86,3.91,width);
        float rib=cos(spoke);
        float crest=smoothstep(.917-.08*min(width,1.),1.,rib)*main_mask;
        float branching=.0;
        if(quality_level>=2){
            float fork=cos(83.*t-3.*acos(clamp(rib,-.999,.999))+.46*sin(21.*a)+.35*fleck);
            branching=smoothstep(.75,.993,fork)*(1.-smoothstep(.48,1.67,width))*smoothstep(-.65,.73,rib);
        }
        float damage=smoothstep(.74,.95,surface.r*.6+fleck*.46);
        float rim=smoothstep(.916,.992,t);
        c*=vec3(.63,.69,.77)*(.82+.29*leaf+.135*fleck+.042*rib*main_mask+.083*t);
        c+=vec3(.050,.080,.022)*(.43+.57*t)*(crest+.49*branching)*(1.-rim);
        c=mix(c,vec3(.126,.069,.018),.51*rim*damage);
        c+=vec3(.035,.052,.013)*rim*(.48+fleck);
        NORMAL=normalize(up*.25+NORMAL*.86);
        light+=c*.062;
        gloss=.48+.21*leaf+.113*fleck;
        bump=.00128*crest+.00038*branching+.00069*(surface.g+fleck-.9);
        BACKLIGHT=c*.17;
    }else if(layer==6){
        NORMAL=normalize(up*.25+NORMAL*.8);
        c*=vec3(.86,.61,.69)*(.88+.19*surface.g);
        light+=vec3(.038,.007,.006)+c*.083;
        BACKLIGHT=c*.36;
        gloss=.33+.06*surface.b;
    }else if(layer==8){
        // 莲叶表面的水珠只有几毫米，依靠曲面镜面反射和边缘透光显形。
        float f=edge*edge;
        c=mix(vec3(.023,.106,.066),vec3(.44,.66,.63),f);
        light+=c*(.081+.22*f);
        BACKLIGHT=vec3(.28,.36,.27);
        gloss=.937;
    }else if(layer==2||layer==7){
        vec4 dust=texture(weave,coord*.198);
        c*=vec3(.57,.65,.71)*(.48+.37*dust.b+.32*surface.g+.165*surface.a+.159*dust.g);
        if(layer==7){
            float lichen=smoothstep(.24,.76,dust.g*.41+surface.b*.38+dust.b*.31);
            vec3 soil=season==4?vec3(.148,.063,.018):vec3(.039,.041,.021);
            c=mix(soil,c*.56+.028,.38+.62*lichen);
            c*=.49+.51*dust.b+.26*surface.g+.27*surface.a;
        }
        c=mix(c,c*vec3(.53,.75,.89),wet);
        light+=c*.049;
        bump=.018*(surface.g-.5)+.005*(surface.a-.5)+.007*(dust.b-.5);
        gloss=.19+.12*dust.g+.35*wet;
    }else{
        vec2 line=vec2(.86*anchor.x+.64*anchor.z-.147*anchor.y,anchor.y*.49+anchor.z*.31);
        vec4 dust=texture(weave,coord*.134);
        vec4 veins=texture(weave,line*vec2(.16,.34)+dust.g*.055);
        // 崖面沿岩层三个方向采样，避免竖壁上延展成横条。
        if(quality_level>=2 && layer!=1){
            vec3 blends=n*n;
            blends=blends*blends;
            blends/=max(.0001,blends.x+blends.y+blends.z);
            vec4 a=texture(weave,front);
            vec4 b=texture(weave,side);
            surface=surface*blends.y+a*blends.z+b*blends.x;
        }
        veins.r=.61*veins.g+.23*veins.b+.16*surface.g;
        float u=clamp(n.y*.77+.19+veins.r*.16,.0,1.);
        float angle=.43*veins.r+.24*surface.g+.33*dust.b;
        float plane=smoothstep(.29,.77,angle);
        float trace=1.-smoothstep(.006,.021,abs(veins.r+.16*surface.g+.086*dust.r-.55));
        c*=.217+.39*plane+.23*veins.b+.36*surface.g+.23*dust.b+.123*surface.a+.096*u;
        c=mix(c,vec3(.31,.46,.43),.124*plane*u);
        c+=vec3(.076,.067,.048)*trace*plane*u;
        c*=1.-.19*(1.-smoothstep(.0,.021,abs(veins.r+.26*dust.b+.038*surface.g-.428)));
        if(layer==0 || layer==4){
            c=mix(c,c*vec3(.78,.75,.77),.64*(1.-u));
            if(season<3)c=mix(c,vec3(dot(c,vec3(.22,.61,.17))),.33);
            c=mix(c,c*vec3(.53,.81,.96),wet*.84);
            light+=c*vec3(.064,.117,.141)*(.63+wet);
            light+=vec3(.04,.09,.092)*edge*edge*u;
        }
        if(layer==1){
            vec4 broad=texture(weave,coord*vec2(.046,.064));
            vec4 crevice=texture(weave,line*vec2(.051,.19)+broad.b*.096);
            float strata=.45*broad.g+.37*crevice.g+.18*surface.g;
            c=COLOR.rgb*(.34+.67*broad.g+.37*crevice.g+.21*surface.g);
            vec3 green=season==4?vec3(.142,.046,.016):vec3(.047,.091,.054);
            float fertile=smoothstep(.21,.83,.38*u+.53*strata+.26*broad.b);
            c=mix(c,green*(.65+.72*surface.g),.37*fertile);
            c*=.78+.34*plane;
            light+=c*.079;
        }
        if(layer==4){
            float dist=length((world.xz-hero.xz)*vec2(1.,.81));
            float shad=(1.-smoothstep(.02,.48,dist))*(1.-smoothstep(.0,.59,abs(hero.y-world.y)));
            c*=1.-.58*shad;
        }

        float lichen=smoothstep(.52,.817,.48*surface.b+.27*(1.-veins.r)+.24*dust.b+.15*wet);
        c=mix(c,mix(vec3(.031,.063,.044),vec3(.151,.2,.096),surface.a),.49*lichen*(season<3?.94:.36));
        bump=.024*(veins.r-.5)+.021*(surface.g-.5)+.0037*(surface.a-.5)+.0096*lichen+.003*trace;
        // 湿石上的微观凹凸在远处合成更宽的高光。
        bump*=1.-.38*wet;
        gloss=.18+.115*surface.b+wet*(.335-.065*smoothstep(2.,9.,length(VERTEX)));
        if(layer==1){bump*=.38;gloss=.16;}
        if(layer==4)bump*=.76;
    }
    if(season==2 && abs(world.x-38.)<1.89 && abs(world.z)<14. && world.y<6.617 && layer==0){
        vec4 wall=pier_asphalt(world,c,surface);
        c=wall.rgb;
        bump+=wall.a;
    }
    if(resting_hand.w>0.){
        vec3 delta=(world-resting_hand.xyz)*vec3(1.,.62,1.);
        c*=1.-.32*resting_hand.w*(1.-smoothstep(.016,.096,length(delta)));
    }
    float fade=quality_level>=1?(1.-smoothstep(5.,15.,length(VERTEX))):.0;
    NORMAL=relief_normal(NORMAL,VERTEX,bump*fade);
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
    // 顶点染色采用线性分量，GLES 在 sRGB 空间照明，单独补回暗部层次。
    vec3 ink_srgb=sqrt(max(c,vec3(0.)));
    c=mix(c,ink_srgb,(layer==1?.67:.53));
#endif
    ALBEDO=max(c,vec3(0.));
    EMISSION=light;
    SPECULAR=.32+.12*wet;
    ROUGHNESS=1.-gloss;
}
