shader_type sky;
uniform vec3 horizon:source_color=vec3(1.,.92,.84);
uniform vec3 zenith:source_color=vec3(.3,.72,.9);
uniform vec3 beam:source_color=vec3(1.,.93,.71);
uniform vec3 star_dir=vec3(.8,.4,.2);
uniform bool nocturne=false;
float random2(vec2 p){
    vec3 q=fract(vec3(p.xyx)*vec3(.1031,.103,.0973));
    q+=dot(q,q.yzx+33.33);
    return fract((q.x+q.y)*q.z);
}
float soft(vec2 p){
    vec2 uv=fract(p);uv=uv*uv*(3.-2.*uv);vec2 v=floor(p);
    return mix(mix(random2(v),random2(v+vec2(1.,0.)),uv.x),mix(random2(v+vec2(0,1)),random2(v+vec2(1)),uv.x),uv.y);
}
void sky(){
    vec3 d=EYEDIR;
    vec3 c=mix(horizon,zenith,pow(clamp(d.y*1.42,0.,1.),.58));
    float sun=max(0.,dot(d,normalize(star_dir)));
    vec2 uv=d.xz/max(.078,d.y+.096)*vec2(2.18,5.67);
    float u=soft(uv+vec2(soft(uv*.7),soft(uv*.94)));
    float v=.54*u+.27*soft(2.21*uv+u)+.13*soft(3.58*uv-3.*u)+.06*soft(7.4*uv);
    float cloud=smoothstep(.42,.84,v)*smoothstep(-.016,.118,d.y);
    c=mix(c,mix(beam,vec3(.81),.18)*(.79+.4*u),cloud*(nocturne?.27:.69));
    c+=beam*(.032/(1.04-sun)+.28*pow(sun,59.));
    if(nocturne){
        vec2 q=vec2(atan(d.z,d.x),asin(d.y))*199.;
        float a=random2(floor(q));
        float intensity=1.-smoothstep(.012,.16,distance(fract(q),vec2(.5)));
        c+=smoothstep(.958,.999,a)*intensity*vec3(.78,.85,1.)*3.*(1.-cloud);
    }else{
        c+=beam*3.78*smoothstep(.9993,.99982,sun)*(1.-cloud*.82);
    }
    COLOR=c;
}
