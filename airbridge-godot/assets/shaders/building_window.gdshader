shader_type spatial;
#include "noise.gdshaderinc"
global uniform float night_factor;
uniform bool vehicle=false;
uniform float heat_ratio : hint_range(0,1)=1.;
varying float seed;
varying vec3 w;
void vertex(){
	w=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	seed=vehicle?.53:hash21(floor(MODEL_MATRIX[3].xz*2.));
}
void fragment(){
	float room=vehicle?.65:hash21(vec2(floor(w.y*.32),seed*55.));
	float on=smoothstep(seed*.36+.05,seed*.36+.32,night_factor)*heat_ratio;
	vec3 lamp=mix(vec3(1.,.233,.031),vec3(1.,.43,.094),room);
	ALBEDO=mix(vec3(.054,.107,.14),lamp,on*.55);
	EMISSION=lamp*(.025+on*(.78+room*1.24)*(.57+.42*seed)*mix(.23,1.,smoothstep(.10,.19,room)));
	ROUGHNESS=.22;
	METALLIC=.16;
}
