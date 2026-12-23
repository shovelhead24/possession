extends "res://world/terrain_baseline_source.gd"
## Builds one corridor tile from heights sampled once on the shared 8 m lattice.
## Lattice heights equal `corridor_terrain.surface_height` exactly, so tiles,
## craters and neighbours agree. Only the many normal samples are interpolated.
const MARGIN := 3
var land: RefCounted
var first := Vector2i.ZERO
var side := 0
var grid := PackedFloat32Array()

func prepare(owner_land: RefCounted, key: Vector2i) -> void:
	land=owner_land;identity=land.identity;curve_to_ring=land.curve_to_ring;features=[]
	first=key*(TILE/STEP)-Vector2i.ONE*MARGIN
	side=TILE/STEP+1+MARGIN*2

func fill() -> void:
	# One extra ring of broad heights supplies the same 8 m gradient.
	var wide := side+2
	var broad := PackedFloat64Array();broad.resize(wide*wide)
	for z in wide:
		for x in wide: broad[z*wide+x]=land.broad_height(Vector2(first.x+x-1,first.y+z-1)*STEP)
	grid.resize(side*side)
	for z in side:
		for x in side:
			var i := (z+1)*wide+x+1
			var gradient := Vector2(broad[i+1]-broad[i-1],broad[i+wide]-broad[i-wide])/(2.0*STEP)
			grid[z*side+x]=land.detailed(Vector2(first.x+x,first.y+z)*STEP,broad[i],gradient)

func surface_height(p: Vector2, _spacing := 0.0) -> float:
	if grid.is_empty(): fill()
	var x := clampf(p.x/STEP-first.x,0.0,side-1.0);var z := clampf(p.y/STEP-first.y,0.0,side-1.0)
	var ix := mini(int(x),side-2);var iz := mini(int(z),side-2)
	var i := iz*side+ix
	return lerpf(lerpf(grid[i],grid[i+1],x-ix),lerpf(grid[i+side],grid[i+side+1],x-ix),z-iz)
