shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
uniform vec4 tone: source_color;
uniform float factor=1.0;
uniform bool stone=true;
varying vec3 pos;
float hash(vec3 x){
    x=fract(x*vec3(.1031,.1030,.0973));
    x+=dot(x,x.yxz+33.3);
    return fract((x.x+x.y)*x.z);
}
float strata(vec3 p){
    vec3 i=floor(p);vec3 f=fract(p);f=f*f*(3.-2.*f);
    vec2 l=mix(vec2(hash(i),hash(i+vec3(0,1,0))),vec2(hash(i+vec3(1,0,0)),hash(i+vec3(1,1,0))),f.x);
    i.z+=1.;
    vec2 h=mix(vec2(hash(i),hash(i+vec3(0,1,0))),vec2(hash(i+vec3(1,0,0)),hash(i+vec3(1,1,0))),f.x);
    return mix(mix(l.x,l.y,f.y),mix(h.x,h.y,f.y),f.z);
}
void vertex(){pos=VERTEX;}
void fragment(){
    float mineral=strata(pos*vec3(7.,14.,6.));
    float grain=strata(pos*vec3(88.,80.,61.));
    float band=sin(68.*pos.y+23.*pos.x+mineral*4.1+pos.z*12.);
    float grooves=.5+.5*sin(161.*length(pos.xz)+9.*mineral);
    float speckle=.65*mineral+.35*grain;
    float patina=stone ? (1.-smoothstep(.0,.186,abs(band)))*.15 : pow(grooves,3.)*.11;
    vec3 albedo=tone.rgb*(.65+.73*speckle-patina);
    ALBEDO=albedo*factor;
    ROUGHNESS=clamp((stone ? .63 : .42)+.16*(grain-.5),.1,.92);
    METALLIC=stone?.075:.17;
    NORMAL=normalize(NORMAL+clamp(vec3(-dFdx(grain),dFdy(grain),0.),vec3(-.2),vec3(.2))*.4);
}
