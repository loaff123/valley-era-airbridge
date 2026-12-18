float hash21(vec2 p){
	vec3 a = fract(p.xyx * vec3(.1031,.11369,.13787));
	a += dot(a, a.yzx + 19.19);
	return fract((a.x+a.y)*a.z);
}
float grain(vec2 p){
	vec2 i=floor(p), f=fract(p);
	f=f*f*(3.-2.*f);
	return mix(mix(hash21(i),hash21(i+vec2(1,0)),f.x),mix(hash21(i+vec2(0,1)),hash21(i+1.),f.x),f.y);
}
float field(vec2 p){
	return .52*grain(p)+.27*grain(p*2.12+6.1)+.14*grain(p*4.22)+.07*grain(p*9.3);
}
