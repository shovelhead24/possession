extends RefCounted
## Procedural landform detail for coarse elevation data. Offline/worker use.
## Adds branching gullies that run down the slope of the supplied base surface.
## Every sample depends only on its own ring coordinate and the base gradient:
## no simulation, neighbours, tile borders or stored payload. Any two tiles
## that share a coordinate compute exactly the same height.
## Not used by the playable scene yet. See docs/handovers for evidence.
const Frame = preload("res://world/ring_frame.gd")

## Regional character. `cell` is the largest gully spacing in metres and must
## divide the circumference after every halving, or the ring wrap would show.
## `side` is how steep gully sides are relative to the slope they drain, so
## gentle ground gets shallow swales and only steep ground is cut deeply.
## `gain` scales `side` for each finer octave. `cap` limits the slope used for
## depth. Slopes (rise/run) below `slope_low` stay smooth.
const REGIONS := {
	"pastoral": {"cell":200.0,"octaves":3,"side":0.55,"gain":0.8,"cap":0.40,"slope_low":0.03,"slope_high":0.15},
	"upland": {"cell":200.0,"octaves":4,"side":0.60,"gain":0.8,"cap":0.45,"slope_low":0.04,"slope_high":0.25},
	"alpine": {"cell":400.0,"octaves":5,"side":0.65,"gain":0.8,"cap":0.60,"slope_low":0.08,"slope_high":0.45},
	"badlands": {"cell":200.0,"octaves":4,"side":1.20,"gain":0.75,"cap":0.50,"slope_low":0.02,"slope_high":0.08},
}
## How far one octave turns the direction of the next. Full strength makes the
## finest octave spin over centimetres and tears the surface into steps.
const BRANCHING := 0.5
## Stripes per cell. Neighbouring stripes fade into each other between cells.
const STRIPES := 1.5

static func valid(region: Dictionary) -> bool:
	var smallest: float = float(region.cell)/pow(2.0,int(region.octaves)-1)
	return is_zero_approx(fposmod(Frame.CIRCUMFERENCE,smallest)) and is_zero_approx(fposmod(Frame.CIRCUMFERENCE,float(region.cell)))

static func hash_cell(x: int, z: int, octave: int) -> int:
	# Integer mixing only: identical on every platform and thread.
	var h: int = (x*374761393+z*668265263+octave*1274126177)&0xffffffff
	h = ((h^(h>>13))*1103515245)&0xffffffff
	return h^(h>>16)

## Returns (height offset, gully mask). Mask: -1 channel floor, +1 crest.
## `gradient` is d(height)/d(arc), d(height)/d(lateral) of the base surface.
static func sample(arc: float, lateral: float, gradient: Vector2, region: Dictionary) -> Vector2:
	var base_slope := gradient.length()
	var fade := smoothstep(float(region.slope_low),float(region.slope_high),base_slope)
	if fade <= 0.0: return Vector2.ZERO
	var x := fposmod(arc,Frame.CIRCUMFERENCE)
	var cell: float = region.cell
	var side_slope: float = float(region.side)*minf(base_slope,float(region.cap))*fade
	var gain: float = region.gain
	var slope_x: float = gradient.x
	var slope_z: float = gradient.y
	var height := 0.0
	var mask := 0.0
	var mask_weight := 0.0
	var weight := 1.0
	for octave in int(region.octaves):
		var steep := sqrt(slope_x*slope_x+slope_z*slope_z)
		if steep < 0.000001: break
		# Across-slope axis: stripes are constant downhill.
		var side_x := -slope_z/steep
		var side_z := slope_x/steep
		var px := x/cell
		var pz := lateral/cell
		var ix := floori(px)
		var iz := floori(pz)
		var wrap_cells := roundi(Frame.CIRCUMFERENCE/cell)
		var cosine := 0.0
		var sine := 0.0
		var total := 0.0
		for dz in range(-1,2):
			for dx in range(-1,2):
				var h := hash_cell(posmod(ix+dx,wrap_cells),iz+dz,octave)
				# Pivots stay in the middle of a cell, so a compact radius of one
				# cell always finds at least one and never needs a wider search.
				var ox := px-(ix+dx)-(0.3+0.4*float(h&0xffff)/65535.0)
				var oz := pz-(iz+dz)-(0.3+0.4*float((h>>16)&0xffff)/65535.0)
				var w := 1.0-ox*ox-oz*oz
				if w <= 0.0: continue
				w *= w
				var phase := TAU*STRIPES*(ox*side_x+oz*side_z)
				cosine += cos(phase)*w
				sine += sin(phase)*w
				total += w
		cosine /= total
		sine /= total
		# Restore contrast where neighbouring stripes partly cancel.
		var magnitude := maxf(sqrt(cosine*cosine+sine*sine),0.4)
		cosine /= magnitude
		sine /= magnitude
		var amplitude := side_slope*weight*cell/(TAU*STRIPES)
		height += amplitude*cosine
		mask += cosine*weight*cell
		mask_weight += weight*cell
		# Finer gullies drain into this octave: bend the slope they follow.
		var bend := -side_slope*weight*sine*BRANCHING
		slope_x += bend*side_x
		slope_z += bend*side_z
		weight *= gain
		cell *= 0.5
	return Vector2(height,mask/maxf(mask_weight,0.000001)*fade)
