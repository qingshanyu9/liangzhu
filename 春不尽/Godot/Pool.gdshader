shader_type spatial;
render_mode cull_disabled,depth_draw_always,specular_disabled;
global uniform float spring_time;
uniform sampler2D bed:hint_depth_texture,filter_nearest,repeat_disable;
uniform sampler2D riverbed:hint_screen_texture,filter_linear,repeat_disable;
uniform sampler2D image:filter_linear,repeat_disable;
uniform sampler2D wave_map:filter_linear_mipmap,repeat_enable;
uniform bool available=false;
uniform vec4 wake=vec4(0.);
uniform vec4 impact=vec4(0.);
uniform float mirror_y=-128.;
uniform int season=1;
uniform int quality_level=3;
uniform vec3 lagoon : source_color=vec3(.08,.63,.69);
uniform vec3 glint : source_color=vec3(.74,1.,.92);
varying vec3 point;
float rng(vec2 p){
    vec3 k=fract(p.xyx*vec3(.113,.109,.171));
    k+=dot(k,k.yxz+34.171);
    return fract((k.x+k.z)*k.y);
}
float depth_at(vec2 uv,mat4 proj,float far_depth){
    float z=textureLod(bed,uv,0.).r;
    vec4 clip=proj*vec4(uv*2.-1.,mix(far_depth,1.,z),1.);
    return -clip.z/max(.00001,clip.w);
}
void vertex(){
    point=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}
void fragment(){
    vec2 q=point.xz;
    float t=spring_time;
    vec4 low=texture(wave_map,q*vec2(.095,.154)+vec2(-.014,.004)*t)-.5;
    vec4 high=texture(wave_map,q*vec2(.182,.282)+vec2(.023,-.017)*t+low.xy*.032)-.5;
    vec2 flow=low.xy*.125+high.xy*.083+low.zw*.057;
    if(quality_level>=2){
        vec4 fine=texture(wave_map,q.yx*vec2(.418,.384)+vec2(.039,.013)*t+flow*.21)-.5;
        flow+=fine.xy*.039+fine.zw*.014;
    }
    float froth=0.;
    // 落花触水的环纹随透视缩短。随机相位固定在世界坐标中，不跟着镜头滑动。
    if(quality_level>=1){
        vec2 cell=floor(q/3.96);
        float seed=rng(cell);
        vec2 v=(fract(q/3.96)-.32-.36*vec2(seed,rng(cell+35.32)))*3.96;
        float radius=length(v);
        float life=fract(t*.227+seed*9.72);
        float ring=radius-life*1.5;
        float fade=smoothstep(-.49,-.12,ring)*(1.-smoothstep(.0,.12,ring));
        float pulse=sin(49.*ring)*fade*(1.-smoothstep(.19,.81,life));
        flow+=v/max(.01,radius)*pulse*.073;
    }
    if(impact.w>0.){
        vec2 v=q-impact.xy;
        float h=length(v);
        float k=h-impact.z*1.64;
        flow+=v/max(.01,h)*sin(29.*k)*.17*impact.w*smoothstep(-.78,-.12,k)*(1.-smoothstep(.0,.27,k));
    }
    vec2 tail=wake.xy-q;
    if(dot(tail,tail)<6.8 && dot(wake.zw,wake.zw)>.0025){
        vec2 heading=normalize(wake.zw);
        float abeam=abs(dot(tail,vec2(-heading.y,heading.x)));
        float aft=dot(tail,heading);
        float speed=length(wake.zw);
        float wake_factor=smoothstep(-.34,.11,aft)*(1.-smoothstep(.38,2.4,aft))*smoothstep(.13,2.82,speed);
        float bow=abeam-.218-.381*aft+.083*high.x;
        float swell=sin(bow*36.-t*7.+low.x*2.);
        float edge=1.-smoothstep(.001,.15+.06*aft,abs(bow));
        float tracks=.42*(1.-smoothstep(.041,.31,abs(bow+.23)));
        froth=wake_factor*(edge+tracks)*(.49+.32*swell+.56*high.y);
        flow+=wake_factor*normalize(tail+vec2(.000001))*swell*(edge+tracks)*.22;
    }
    vec3 normal=normalize((VIEW_MATRIX*vec4(flow.x,1.,flow.y,0.)).xyz);
    float view_z=-VERTEX.z;
    float depth=depth_at(SCREEN_UV,INV_PROJECTION_MATRIX,CLIP_SPACE_FAR);
    float dy=max(0.,depth-view_z);
    float shore=1.-smoothstep(.0,.41,dy);
    float distance_fade=1.-smoothstep(12.,42.,view_z);
    vec2 ripple=(VIEW_MATRIX*vec4(flow.x,0.,flow.y,0.)).xy;
    vec2 distuv=ripple*vec2(.089,.184)*distance_fade;
    distuv.y+=flow.x*.106*distance_fade;
    vec2 uv=SCREEN_UV+distuv*(1.-shore)*.71;
    float bent=depth_at(uv,INV_PROJECTION_MATRIX,CLIP_SPACE_FAR);
    vec3 under=textureLod(riverbed,bent>view_z?uv:SCREEN_UV,0.).rgb;
    // 水体有按实测深度分通道的吸收，水浅处可见真实水底，水深处保留体散射。
    vec3 absorption=season==4?vec3(.77,1.02,1.28):vec3(1.5,.79,.66);
    vec3 transmittance=exp(-absorption*min(dy,17.));
    vec3 scattered=lagoon*(.86+.19*low.w+.26*high.w);
    float focus=1.-smoothstep(.0,.094,abs(high.x*.48+low.w+low.y*.27));
    float caustics=.86+.56*focus*smoothstep(.03,.41,dy);
    vec3 pool=mix(scattered,under*caustics,transmittance);
    float ndv=clamp(dot(normal,VIEW),.0,1.);
    float fresnel=.039+.961*pow(1.-ndv,5.);
    vec3 reflection=mix(glint*.68,lagoon,.32);
    if(available && abs(mirror_y-point.y)<.08){
        vec2 coord=vec2(SCREEN_UV.x,1.-SCREEN_UV.y)+distuv*(1.-.74*shore)*1.31;
        reflection=texture(image,clamp(coord,vec2(.002),vec2(.998))).rgb;
    }
    reflection*=vec3(.81,.92,.96);
    reflection=reflection/(1.+.29*reflection);
    float reflected=(.214+.69*fresnel)*(1.-shore*.31);
    vec3 water=mix(pool,reflection,reflected);
    float foam=smoothstep(.014,.031,dy)*(1.-smoothstep(.044,.13+.062*low.z,dy))*smoothstep(-.025,.37,low.y+high.x*.52);
    vec3 sparkle=glint*(foam*.22+.69*froth);
    NORMAL=normal;
    ALBEDO=water*.204;
    EMISSION=water*.765+sparkle;
    SPECULAR=.0;
    ROUGHNESS=.86;
    ALPHA=1.;
}

void light(){
    float lambert=max(.0,dot(NORMAL,LIGHT));
    DIFFUSE_LIGHT+=ALBEDO*LIGHT_COLOR*ATTENUATION*lambert/PI;
    float sun=max(.0,dot(NORMAL,normalize(LIGHT+VIEW)));
    float highlights=pow(sun,510.)*1.8+pow(sun,91.)*.031;
    SPECULAR_LIGHT+=LIGHT_COLOR*ATTENUATION*highlights*.33;
}
