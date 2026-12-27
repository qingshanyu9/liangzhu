shader_type spatial;
render_mode cull_disabled,diffuse_burley,specular_schlick_ggx;
global uniform float spring_time;
uniform int palette=1;
uniform int plant=0;
uniform vec3 hero;
uniform float gust=.043;
uniform float mirror_y=-128.;
uniform int quality_level=3;
varying vec3 world;
varying float pulse;
void vertex(){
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
}
void fragment(){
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
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
    // 顶点染色采用线性分量，GLES 在 sRGB 空间照明，单独补回暗部层次。
    vec3 ink_srgb=sqrt(max(c,vec3(0.)));
    c=mix(c,ink_srgb,.71);
#endif
    ALBEDO=c;
    BACKLIGHT=c*(.41+.11*top);
    ROUGHNESS=.73-.14*top;
    SPECULAR=.25;
    EMISSION=c*(.063+.082*graz+.043*UV.x);
}
