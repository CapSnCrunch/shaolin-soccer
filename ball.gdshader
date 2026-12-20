shader_type spatial;
varying vec3 radial;

void vertex(){
	radial = VERTEX;
}
void fragment(){
	vec3 p = normalize(radial);
	vec3 v = abs(p);
	float g = 1.618034;
	vec3 k = vec3(v.x+g*v.y, v.y+g*v.z, v.z+g*v.x)/1.902113;
	float d = max(k.x,max(k.y,k.z));
	float signed_edge = d - .932 + .009*sin(p.x*18.+p.y*14.+p.z*21.);
	float w = max(fwidth(signed_edge),.002);
	float seam = 1.-smoothstep(.003,.003+w,abs(signed_edge));
	float trim = 1.-smoothstep(.006,.006+w,abs(signed_edge+.021));
	ALBEDO = mix(vec3(.94,.94,.87),vec3(.045,.065,.085),max(seam,trim*.8));
	ROUGHNESS=.55;
}
