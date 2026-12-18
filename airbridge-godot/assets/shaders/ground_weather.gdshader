shader_type spatial;
render_mode cull_disabled;
#include "noise.gdshaderinc"
global uniform float snow_amount;
global uniform float rain_wetness;
uniform int paving=0;
uniform vec3 tint : source_color=vec3(1.);
varying vec3 w;
varying vec3 norm;
void vertex(){
	w=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	norm=normalize(MODEL_NORMAL_MATRIX*NORMAL);
}
void fragment(){
	vec2 uv=w.xz;
	vec3 axis=pow(abs(norm),vec3(4.));
	axis/=max(.001,axis.x+axis.y+axis.z);
	float rock=field(w.zy*.48)*axis.x+field(w.xz*.48)*axis.y+field(w.xy*.48)*axis.z;
	float broad=field(uv*.067);
	float speck=grain(uv*9.0);
	vec3 slate=mix(vec3(.016,.032,.043),vec3(.14,.15,.14),rock);
	vec3 meadow=mix(vec3(.023,.062,.039),vec3(.151,.133,.057),smoothstep(.24,.76,broad));
	float slope=1.-smoothstep(.68,.98,norm.y+.2*(rock-.55));
	vec3 col=mix(meadow,slate,slope)*(.68+.44*rock+.25*speck);
	float shine=.87;
	float wet=rain_wetness;
	if(paving>0){
		vec2 p=uv*vec2(1.33,2.5);
		p.x+=mod(floor(p.y),2.)*.5;
		p+=.045*vec2(rock,speck);
		vec2 q=fract(p)-.5;
		vec2 edges=(.5-abs(q))*vec2(1.,.56);
		float seam=min(edges.x,edges.y);
		float face=smoothstep(.008,.042,seam);
		float tile=hash21(floor(p));
		float quality=1.-smoothstep(.14,.65,length(fwidth(p)));
		float puddle=smoothstep(.43,.64,field(uv*.69)+.09*rock);
		float grit=mix(.85,.48,quality*(1.-face));
		col=mix(vec3(.092,.105,.116),vec3(.238,.224,.20),paving==2?.83:.18)*(grit+quality*(tile-.5)*.36);
		col*=.45+rock*.57+speck*.35;
		col*=1.-wet*(.32+.19*puddle);
		shine=mix(.78,.29-.21*puddle,wet);
		vec2 bumps=vec2(grain(uv*6.),grain(uv*7.31))-.5;
		NORMAL=normalize(NORMAL+(VIEW_MATRIX*vec4(bumps.x,0.,bumps.y,0.)).xyz*(.15-.11*puddle));
	}
	float snow=clamp(snow_amount*1.42,0.,1.)*smoothstep(.3,.85,snow_amount*.72+rock*.48+speck*.14-.39+.43*norm.y-slope*.39);
	ALBEDO=mix(col*tint,vec3(.66,.76,.83)*(.79+.23*rock),snow);
	ROUGHNESS=mix(shine,.87,snow);
	SPECULAR=.44;
}
