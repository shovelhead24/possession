// See grass_ahead.gd.
uniform vec3 ahead=vec3(0.0);
float grass_stretch(vec3 offset){
 float along=max(0.0,dot(offset,ahead)/max(length(offset),.01));
 return 1.0+along*along;
}
