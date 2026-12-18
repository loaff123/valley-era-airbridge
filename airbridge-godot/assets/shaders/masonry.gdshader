shader_type spatial;
render_mode cull_disabled;
#include "noise.gdshaderinc"
global uniform float snow_amount;
global uniform float rain_wetness;
uniform vec3 color : source_color;
uniform int kind=0;
varying vec3 w;
varying vec3 n;
void vertex(){
	w=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	n=normalize(MODEL_NORMAL_MATRIX*NORMAL);
}
void fragment(){
	vec2 p=abs(n.y)>.61?w.xz:vec2(w.x+w.z,w.y);
	float stain=field(p*.68);
	float grit=grain(p*17.);
	vec3 c=color*(.72+.43*stain+.17*grit);
	vec2 u=p*(kind==1?vec2(2.64,6.6):vec2(1.23,2.61));
	u.x+=floor(u.y)*.5;
	vec2 edge=.5-abs(fract(u)-.5);
	float joints=1.-smoothstep(.005,.058,min(edge.x,edge.y*.6));
	float lod=1.-smoothstep(.2,.9,length(fwidth(u)));
	if(kind!=0){
		c*=1.+lod*(hash21(floor(u))-.5)*.38;
		c=mix(c,kind==1?vec3(.24,.187,.135):c*.26,joints*lod*.78);
	}
	float snow=snow_amount*smoothstep(.36,.82,n.y+.32*(stain-.5));
	ALBEDO=mix(c,vec3(.69,.78,.87)*(.9+.17*grit),snow);
	ROUGHNESS=.84-.36*rain_wetness;
}
