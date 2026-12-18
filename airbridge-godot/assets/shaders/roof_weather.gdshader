shader_type spatial;
#include "noise.gdshaderinc"
global uniform float snow_amount;
global uniform float rain_wetness;
uniform sampler2D tiles : source_color, hint_default_white, filter_linear_mipmap_anisotropic;
uniform vec3 tint : source_color = vec3(1.0);
uniform float heat_ratio : hint_range(0.,1.)=1.;
varying vec3 w;
varying float slope;
void vertex(){
	w=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	slope=normalize(MODEL_NORMAL_MATRIX*NORMAL).y;
}
void fragment(){
	float graininess=field(w.xz*.85)+.24*grain(w.xz*7.);
	// Warm rooms melt thin frost sooner than unheated roofs.
	float drift=snow_amount*(1.37-.47*heat_ratio)+.33*(graininess-.65);
	float powder=smoothstep(.02,.95,drift)*smoothstep(.17,.75,slope)*smoothstep(0.,.13,snow_amount);
	vec3 tile=texture(tiles,UV).rgb*tint;
	ALBEDO=mix(tile*(1.-.26*rain_wetness),vec3(.69,.78,.86)*(.75+.28*graininess),powder);
	ROUGHNESS=mix(.8-.44*rain_wetness,.91,powder);
}
