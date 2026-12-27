shader_type spatial;
render_mode cull_disabled,diffuse_burley,specular_schlick_ggx;
#include "res://Fibre.gdshaderinc"
uniform sampler2D paint:source_color,filter_linear_mipmap_anisotropic,repeat_disable;
uniform vec3 hero=vec3(0.);
uniform int kind=0;
uniform vec4 resting_hand=vec4(0.);
uniform int season=1;
uniform float mirror_y=-128.;
varying vec3 world;
varying vec3 lp;
varying vec3 axis;
float cell_hash(vec2 v){
    vec3 x=fract(v.xyx*vec3(.111,.113,.127));
    x+=dot(x,x.zxy+39.723);
    return fract((x.x+x.y)*x.z);
}
void vertex(){
    axis=MODEL_NORMAL_MATRIX*NORMAL;
    lp=VERTEX;
    world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}
void fragment(){
    if((CAMERA_VISIBLE_LAYERS & 16384u)!=0u && world.y<mirror_y-.011)discard;
    if(!FRONT_FACING)NORMAL=-NORMAL;
    vec3 c=COLOR.rgb;
    vec3 n=normalize(axis);
    vec3 k=abs(n);
    vec2 st=k.x>k.z?lp.zy:lp.xy;
    if(k.y>.72)st=lp.xz;
    vec2 unwrapped=lp.xz+vec2(.42,-.68)*lp.y;
    vec4 fine=texture(weave,st*vec2(.79,.87));
    vec4 wash=texture(weave,unwrapped*vec2(.076,.101));
    float bump=.0043*(fine.g-.5)+.0014*(fine.a-.5);
    float rough=.788;
    float metal=.0;
    float emiss=.018;
    float close=1.-smoothstep(4.,17.,length(VERTEX));
    if(kind==0||kind==1||kind==8||kind==9){
        vec2 w=(kind==1||kind==8)?vec2(lp.y,lp.x*.84+lp.z*.82):st;
        if(kind==9)w=k.y>.56?lp.zx:lp.zy;
        if(kind==8){
            w.x=lp.y+.18*(lp.x-lp.z);
            w.y=(lp.x*.83+lp.z)+.132*sin(lp.y*1.56+lp.x*1.6+lp.z*.87)+wash.g*.097;
        }
        vec4 fibers=texture(weave,w*vec2(.46,1.07));
        vec4 wide=texture(weave,w*vec2(.142,.223)+wash.r*.024);
        if(kind==8){
            float shade=.47*fibers.r+.29*wide.r+.16*wide.g+.08*wash.g;
            float crease=1.-smoothstep(.27,.42,shade);
            float lichen=smoothstep(.58,.74,.31*wash.r+.61*wide.g+.11*fine.b+.071*n.y);
            float dots=smoothstep(.74,.92,.75*fibers.b+.25*wide.g);
            c*=vec3(.93,.89,.86)*(.49+.89*shade+.19*fibers.g-.25*crease);
            c+=vec3(.116,.092,.061)*dots*close;
            c=mix(c,vec3(.129,.177,.113)*(.64+.68*fine.g),.67*lichen);
            bump=.025*(shade-.5)+.003*fine.a-.005*crease;
            rough=.78+.093*wide.g;
        }else{
            vec2 uv=fract(w*vec2(.36,1.57)+vec2(.017*wash.r,.031*wide.b));
            vec3 tint=textureGrad(paint,vec2(.006+uv.x*.988,.761+uv.y*.232),dFdx(w*.36),dFdy(w*.36)).rgb;
            float grain=.52*fibers.r+.32*wide.r+.16*wash.g;
            float mark=dot(tint,vec3(.78,.19,.03));
            c*=vec3(.678,.563,.48)*(.16+.98*grain+.246*fine.a+1.42*mark);
            if(kind==1)c*=vec3(1.05,.978,.94);
            bump=.0041*(fibers.r-.5)+.0016*(fine.a-.5)+.0031*mark;
            rough=clamp((kind==1?.417:(kind==9?.527:.603))+.082*fine.g+.076*(wide.b-.5),.37,.78);
        }
    }else if(kind==2){
        vec2 cell=vec2(st.x/.493+step(.5,fract(st.y/.318))*.5,st.y/.159);
        vec2 local=fract(cell);
        vec2 edge=min(local,1.-local);
        float seam=smoothstep(.015,.057,min(edge.x*2.93,edge.y)-.028*fine.a);
        float erode=smoothstep(.75,.92,1.-wash.g+.62*(cell_hash(floor(cell))-.53)+.047*fine.b);
        c=mix(c,c*vec3(.56,.58,.62),seam*erode*.71);
        c*=.677+.29*wash.g+.17*fine.g+.11*fine.a;
        bump+=.0057*seam*erode;
        rough=.89;
    }else if(kind==3||kind==6){
        c*=.486+.38*fine.g+.33*wash.g+.094*fine.a;
        bump+=.0041*(fine.b-.5);
        rough=kind==3?.557+.11*fine.b:.79;
    }else if(kind==4){
        float footprint=fwidth(UV.y);
        float line=fract(UV.y);
        float cap=smoothstep(.915-min(.23,.56*footprint),.984,line);
        float dark=1.-smoothstep(.015,.067+.42*footprint,line);
        float visible=(1.-smoothstep(.22,.77,footprint))*float(UV.x+UV.y>.001);
        c*=.77+.21*fine.g+.18*wash.g+.043*fine.a;
        c*=1.+visible*((cell_hash(floor(UV))-.5)*.17+.245*cap-.47*dark);
        c+=visible*vec3(.023,.025,.036)*cap;
        bump*=.43;
        rough=.442+.168*fine.b;
    }else if(kind==5){
        vec3 tx=texture(paint,UV).rgb;
        float gold=smoothstep(.046,.29,tx.r-tx.b);
        metal=.41*gold;
        rough=.81-.36*gold;
        c*=mix(tx,vec3(dot(tx,vec3(.333))),.11);
        bump=.0014*fine.a+.0017*gold;
        emiss=.061;
    }else if(kind==7){
        float patina=smoothstep(.65,.828,.68*fine.b+.32*wash.g);
        c=mix(c,vec3(.49,.241,.082),.33);
        c=mix(c*vec3(1.17,1.11,1.02),vec3(.076,.122,.101),patina*.59);
        metal=.76-.32*patina;
        rough=.24+.36*patina+.12*fine.b;
        bump=.0017*(fine.b-.5)+.0007*fine.a;
        emiss=.072;
    }
    if(season==2 && abs(world.x-38.)<1.89 && abs(world.z)<14. && world.y<6.617 && kind==3){
        vec4 wall=pier_asphalt(world,c,fine);
        c=wall.rgb;
        bump+=wall.a;
    }
    float r=length((hero.xz-world.xz)*vec2(1.18,.82));
    c*=1.-.58*(1.-smoothstep(.0,.35,r))*(1.-smoothstep(.0,.51,abs(hero.y-world.y)));
    if(resting_hand.w>0.){
        vec3 delta=(world-resting_hand.xyz)*vec3(1.,.62,1.);
        c*=1.-.34*resting_hand.w*(1.-smoothstep(.016,.105,length(delta)));
    }
    NORMAL=relief_normal(NORMAL,VERTEX,bump*close*(quality_level>=1?1.:0.));
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
    // 顶点染色采用线性分量，GLES 在 sRGB 空间照明，单独补回暗部层次。
    vec3 ink_srgb=sqrt(max(c,vec3(0.)));
    c=mix(c,ink_srgb,(kind==8?.79:.53));
#endif
    ALBEDO=c;
    METALLIC=metal;
    ROUGHNESS=rough;
    SPECULAR=.318;
    EMISSION=c*emiss;
}
