shader_type spatial;
render_mode unshaded,fog_disabled;
uniform vec3 shell:source_color=vec3(.57,.76,1.);
uniform vec3 core:source_color=vec3(1.,.94,.86);
varying vec3 axis;
float hash3(vec3 p){
    p=fract(p*vec3(.1533,.1531,.1527));
    p+=dot(p,p.zxy+31.32);
    return fract((p.x+p.z)*p.y);
}
float dust(vec3 p){
    vec3 f=fract(p);vec3 i=floor(p);f=f*f*(3.-2.*f);
    vec3 x=vec3(1.,0.,0.),y=x.zxy,z=x.yzx;
    return mix(mix(mix(hash3(i),hash3(i+x),f.x),mix(hash3(i+y),hash3(i+x+y),f.x),f.y),mix(mix(hash3(i+z),hash3(i+z+x),f.x),mix(hash3(i+z+y),hash3(i+z+x+y),f.x),f.y),f.z);
}
void vertex(){axis=normalize(VERTEX);}
void fragment(){
    vec3 v=normalize(axis);
    float f=dust(v*4.1);
    float b=.57*f+.23*dust(v*11.+f)+.13*dust(v*33.+f)+.07*dust(v*113.);
    float seas=smoothstep(.276,.545,b)+.52*smoothstep(.621,.91,b);
    float edge=clamp(dot(NORMAL,VIEW),.0,1.);
    float terminator=.67+.31*max(0.,dot(v,normalize(vec3(-.93,.46,.27))));
    vec3 tone=mix(shell,core,.34+.39*seas+.18*edge);
    ALBEDO=tone*terminator*(1.25+.27*seas+.33*edge)+vec3(.46,.37,.28)*(1.-smoothstep(.0,.18,edge));
}
