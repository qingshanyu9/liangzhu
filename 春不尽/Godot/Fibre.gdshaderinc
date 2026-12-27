// 依几何表面导数计算细凹凸，无需各片独立切线。高度单位米。
uniform sampler2D weave:filter_linear_mipmap,repeat_enable;
uniform int quality_level=3;
vec3 relief_normal(vec3 n,vec3 position,float h){
    vec3 u=dFdx(position);
    vec3 v=dFdy(position);
    vec3 tu=cross(v,n);
    vec3 tv=cross(n,u);
    float den=dot(u,tu);
    vec3 offset=sign(den)*(dFdx(h)*tu+dFdy(h)*tv)/max(.00000009,abs(den));
    return normalize(n-clamp(offset,vec3(-.31),vec3(.31)));
}

// 烟柳渡横桥的券石顺拱心分缝，桥台按矩形青石错缝。返回线性色和凹凸高度。
vec4 pier_asphalt(vec3 p,vec3 albedo,vec4 fleck){
    vec2 axis=vec2(p.z-.04,p.y+.55);
    float radial=length(axis);
    float ring=atan(axis.y,axis.x)*9.867606;
    vec2 tile=vec2(p.z*.916+.5*step(.5,fract(p.y*1.14)),p.y*2.28);
    float shape=0.;
    if(radial<6.674){
        tile=vec2(ring,(radial-6.06)/.56);
        if(radial<6.114)tile.y=(p.x-38.)*.529;
        shape=1.;
    }
    vec2 mask=fract(tile);
    vec2 dist=min(mask,1.-mask);
    float seam=smoothstep(.006,.037,min(dist.x*1.98,dist.y)+.016*(fleck.w-.5));
    vec2 id=floor(tile);
    float variety=fract(dot(sin(id*vec2(33.4,11.9)+13.51),vec2(27.641,418.37)));
    float wet=1.-smoothstep(-.82,.22,p.y+.38*fleck.y);
    vec3 c=albedo*vec3(.89,.947,.922)*(.51+.41*fleck.y+.36*variety+.15*shape);
    c=mix(c,vec3(.046,.083,.063),wet*(.41+.51*fleck.z));
    c*=.51+.49*seam;
    return vec4(c,.0086*seam+.0031*variety);
}
