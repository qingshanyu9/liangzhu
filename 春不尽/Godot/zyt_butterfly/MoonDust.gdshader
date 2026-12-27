shader_type spatial;
render_mode unshaded, blend_add, cull_back, depth_draw_never, shadows_disabled;
varying flat vec4 sparkle;
varying flat float motif;
varying flat vec3 origin;
varying flat float radius;
void vertex() {
    sparkle=INSTANCE_CUSTOM;
    motif=COLOR.a;
    origin=MODELVIEW_MATRIX[3].xyz;
    radius=.5*length(MODELVIEW_MATRIX[0].xyz);
}
void fragment(){
    // Integrate the light of a small sphere along a view ray. The volume and
    // centre stay with the animated wing bones, including in water reflections.
    vec3 axis=normalize(VERTEX);
    vec3 closest=origin-axis*dot(origin,axis);
    float q=clamp(dot(closest,closest)/max(1e-9,radius*radius),0.,1.);
    float chord=sqrt(max(.0,1.-q));
    float mist=exp(-6.4*q)*chord;
    float heat=.67*mist;
    if(motif>=.25) {
        float hot=exp(-136.*q)+.24*exp(-24.*q);
        float edge=.47*pow(max(.0,dot(normalize(NORMAL),VIEW)),21.);
        heat=hot+.104*mist+edge*smoothstep(.55,.95,motif);
    }
    float energy=heat*sparkle.a*2.34;
    vec3 c=sparkle.rgb*energy+max(.0,energy-.71)*.19;
    ALBEDO=OUTPUT_IS_SRGB ? c : pow(max(c,vec3(0.)),vec3(1.76));
    ALPHA=1.;
}
