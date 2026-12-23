shader_type spatial;
// One lamp surface covers both ends of the car: warm white ahead, red behind.
uniform vec3 forward=vec3(0.0,0.0,-1.0);
uniform float power=0.0;
varying float ahead;
void vertex(){ahead=dot(VERTEX,forward);}
void fragment(){
	bool front=ahead>0.0;
	ALBEDO=front?vec3(.72,.72,.68):vec3(.30,.02,.015);
	ROUGHNESS=.25;
	EMISSION=(front?vec3(1.0,.92,.74)*3.2:vec3(1.0,.05,.02)*1.4)*power;
}
