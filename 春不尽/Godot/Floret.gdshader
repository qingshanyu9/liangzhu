shader_type spatial;
render_mode cull_disabled,diffuse_burley,specular_schlick_ggx;
global uniform float spring_time;
#include "res://Fibre.gdshaderinc"
uniform vec3 hero=vec3(-100.);
uniform float mirror_y=-128.;
uniform int chapter=1;
varying vec3 world;
varying vec3 dye;
varying float green;
varying float spray;
void vertex(){
    vec3 a=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
    float gust=sin(spring_time*1.44+a.x*.96+a.z*.36)+.3*sin(spring_time*2.64+a.y*2.);
    float t=max(0.,VERTEX.y);
    vec3 motion=vec3(1.0,.25,.53)*t*t*.039*gust;
    vec3 near=a-(hero+vec3(.0,1.09,.0));
    float contact=1.-smoothstep(.12,.64,length(near));
    motion+=normalize(near+vec3(.0001))*contact*.11*t;
    mat3 basis=mat3(MODEL_MATRIX);
    vec3 sq=vec3(dot(basis[0],basis[0]),dot(basis[1],basis[1]),dot(basis[2],basis[2]));
    VERTEX+=transpose(basis)*motion/max(sq,vec3(.00001));
    world=a+motion;
    green=smoothstep(.0,.09,COLOR.g-COLOR.r);
    dye=INSTANCE_CUSTOM.rgb;
    spray=INSTANCE_CUSTOM.a;
}
void fragment(){
    if((CAMERA_VISIBLE_LAYERS & 16384u)!=0u && world.y<mirror_y-.011)discard;
    vec3 n=normalize(FRONT_FACING?NORMAL:-NORMAL);
    vec3 up=(VIEW_MATRIX*vec4(0.,1.,0.,0.)).xyz;
    vec3 c=COLOR.rgb;
    float leaf=green;
    float fiber=sin(world.x*202.+world.y*113.+world.z*44.)*sin(world.y*83.-world.z*55.);
    float variability=.89+.17*spray+.043*fiber;
    float lamp=step(.58,c.r)*step(.12,c.g)*step(c.b,.13);
    float petal=smoothstep(.14,.56,c.r+c.b)*(1.-leaf);
    float canopy=.90+.12*sin(world.x*1.44+world.y*2.23)*sin(world.z*2.412);
    c*=mix(vec3(.82),dye,.67+.26*petal);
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
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
    // 顶点染色采用线性分量，GLES 在 sRGB 空间照明，单独补回暗部层次。
    vec3 ink_srgb=sqrt(max(c,vec3(0.)));
    c=mix(c,ink_srgb,.61);
#endif
    ALBEDO=c;
    ROUGHNESS=.78-.13*petal;
    SPECULAR=.27;
    EMISSION=c*(.063+.087*petal+.04*grazing+.076*lamp);
    BACKLIGHT=c*(.26+.22*petal);
}
