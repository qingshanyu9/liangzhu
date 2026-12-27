shader_type spatial;
render_mode cull_disabled,diffuse_burley,specular_schlick_ggx;
uniform int chapter=5;
uniform int mode=0;
uniform float mirror_y=-128.;
uniform vec3 hero;
uniform vec4 resting_hand=vec4(0.);
varying vec3 p;
float rnd(vec2 k){
    vec3 v=fract(vec3(k.xyx)*vec3(.1031,.11369,.13787));
    v+=dot(v,v.yzx+19.19);
    return fract((v.x+v.y)*v.z);
}
float noise2(vec2 k){
    vec2 i=floor(k),f=fract(k);
    f=f*f*(3.-2.*f);
    return mix(mix(rnd(i),rnd(i+vec2(1.,0.)),f.x),mix(rnd(i+vec2(0.,1.)),rnd(i+1.),f.x),f.y);
}
void vertex(){
    p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}
void fragment(){
    if((CAMERA_VISIBLE_LAYERS & 16384u)!=0u && p.y<mirror_y-.011)discard;
    if(!FRONT_FACING)NORMAL=-NORMAL;
    vec3 c=COLOR.rgb;
    vec2 u=p.xz+vec2(.71,-.83)*p.y;
    float q=noise2(u*2.1);
    float grain=noise2(u*vec2(127.,3.35)+3.6*q);
    float vein=noise2(u*vec2(1.19,5.5)+q*2.2);
    float marble=1.-smoothstep(.002,.025,abs(vein+.17*grain-.61));
    float tooth=noise2(u*101.);
    float r=length((hero.xz-p.xz)*vec2(1.2,.9));
    float shade=1.-.62*(1.-smoothstep(.0,.41,r))*(1.-smoothstep(.0,.66,abs(hero.y-p.y)));
    if(mode==0){
        c*=.81+.16*q+.16*vein+.081*tooth;
        c+=vec3(.09,.085,.078)*marble;
        ROUGHNESS=.44+.19*vein+.09*tooth;
        EMISSION=c*vec3(.114,.148,.195)*shade;
    }else{
        c*=.68+.26*grain+.17*tooth+.18*q;
        ROUGHNESS=.49+.29*grain;
    }
    ALBEDO=c*shade;
}
