shader_type spatial;
#include "noise.gdshaderinc"
global uniform float ice_edge;
global uniform float night_factor;
uniform sampler2D depth_texture : hint_depth_texture, repeat_disable, filter_nearest;
varying vec3 w;
void vertex(){
	w=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	VERTEX.y+=.046*sin(w.z*1.8+TIME*1.1+w.x*.6)+.035*sin(w.x*2.4+w.z*1.2-TIME*.68);
}
void fragment(){
	vec2 p=w.xz;
	float t=TIME*.37;
	vec2 a=p*vec2(.68,2.94)+vec2(t,-t);
	vec2 b=vec2(p.x*.81+p.y*.55,p.y*4.2-p.x*.25)-vec2(.4*t,t*1.94);
	float r=field(a);
	float r2=grain(b);
	float depth=textureLod(depth_texture, SCREEN_UV,0.).r;
	vec4 v=INV_PROJECTION_MATRIX*vec4(SCREEN_UV*2.-1.,depth,1.);
	float water_depth=abs(v.z/max(.00001,v.w)-VERTEX.z);
	float shore=max(0.,21.-abs(p.x));
	float dist=min(shore,water_depth*2.);
	float moss=smoothstep(.1,9.,dist+1.5*field(p*.23));
	vec3 base=mix(vec3(.027,.146,.119),vec3(.006,.066,.058),moss);
	base*=.52+.53*r+.22*r2;
	float froth=(1.-smoothstep(.0,.95,dist)) * smoothstep(.39,.72,r*.65+r2*.48);
	float ice=ice_edge*(1.-smoothstep(2.7,6.3,dist+5.*field(p*.92)-2.6));
	float streak=pow(max(0.,cos(p.y*.46+4.*r)),18.)*smoothstep(7.,19.,abs(p.x))*night_factor;
	EMISSION=vec3(1.,.46,.13)*streak*pow(r2,3.)*(1.-ice)*1.09+ice*vec3(.17,.24,.28)*(.61+.43*r);
	ALBEDO=mix(base,vec3(.55,.73,.78),clamp(froth*.76+ice*(.74+.24*r),0.,1.));
	ROUGHNESS=mix(.19+.14*r,.62,ice);
	SPECULAR=.66;
	METALLIC=.09;
	vec3 n=normalize(vec3((r-.5)*.34,1.,(r2-.5)*.36+(r-.5)*.18));
	NORMAL=normalize((VIEW_MATRIX*vec4(mix(n,vec3(0.,1.,0.),ice),0.)).xyz);
}
