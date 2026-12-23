extends RefCounted
## Read-only window over a raw 16-bit elevation file. Seeks to the rows it
## needs, so an 80 MB source costs a few hundred KB of memory.
var values := PackedFloat32Array()
var width := 0
var rows := 0
var mpp := 1.0
var centre := Vector2.ZERO
var first_x := 0
var first_z := 0

## `at` is (arc, lateral) metres from the source's camera pixel.
func open(folder: String, id: String, at: Vector2, half: float) -> bool:
	var meta: Variant = JSON.parse_string(FileAccess.get_file_as_string(folder+"/"+id+".json"))
	var file := FileAccess.open(folder+"/"+id+".r16",FileAccess.READ)
	if not meta is Dictionary or not file: return false
	mpp = meta.m_per_px
	var margin := ceili(half/mpp)+4
	centre = Vector2(float(meta.camera_px[0])+at.x/mpp,float(meta.camera_px[1])-at.y/mpp)
	first_x = floori(centre.x)-margin
	first_z = floori(centre.y)-margin
	width = margin*2+2
	rows = width
	if first_x < 0 or first_z < 0 or first_x+width > int(meta.w) or first_z+rows > int(meta.h): return false
	values.resize(width*rows)
	for z in rows:
		file.seek(((first_z+z)*int(meta.w)+first_x)*2)
		var bytes := file.get_buffer(width*2)
		for x in width: values[z*width+x] = float(bytes.decode_u16(x*2))/float(meta.h_scale)
	return true

## What the game uses now: straight lines between source samples.
func bilinear(p: Vector2) -> float:
	var x := centre.x+p.x/mpp-first_x
	var z := centre.y-p.y/mpp-first_z
	var ix := floori(x);var iz := floori(z);var k := iz*width+ix
	return lerpf(lerpf(values[k],values[k+1],x-ix),lerpf(values[k+width],values[k+width+1],x-ix),z-iz)

static func weights(t: float) -> Vector4:
	# Catmull-Rom passes through every source height with a continuous slope.
	return Vector4(((-t+2.0)*t-1.0)*t,(3.0*t-5.0)*t*t+2.0,((-3.0*t+4.0)*t+1.0)*t,(t-1.0)*t*t)*0.5

static func slopes(t: float) -> Vector4:
	return Vector4((-3.0*t+4.0)*t-1.0,(9.0*t-10.0)*t,(-9.0*t+8.0)*t+1.0,(3.0*t-2.0)*t)*0.5

## (height, d/darc, d/dlateral)
func smooth(p: Vector2) -> Vector3:
	var x := centre.x+p.x/mpp-first_x
	var z := centre.y-p.y/mpp-first_z
	var ix := floori(x);var iz := floori(z)
	var wx := weights(x-ix);var sx := slopes(x-ix)
	var wz := weights(z-iz);var sz := slopes(z-iz)
	var result := Vector3.ZERO
	for j in 4:
		var k := (iz+j-1)*width+ix-1
		var row := Vector4(values[k],values[k+1],values[k+2],values[k+3])
		var h := row.dot(wx)
		result += Vector3(h*wz[j],row.dot(sx)*wz[j],h*sz[j])
	return Vector3(result.x,result.y/mpp,-result.z/mpp)
