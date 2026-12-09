extends RefCounted
## Build-local accelerators for the unchanged, authoritative SDF recipe.
## Keep the original script identity stable for existing terrain saves/caches.
const Recipe=preload("res://world/sdf_recipe.gd")
const Base=preload("res://world/sdf_arena_expanded.gd")
const Mountain=preload("res://world/mountain_infill.gd")

static func prepare(features: Array) -> Array:
	# Derived state is local to a build, never serialized in an edit recipe.
	# In particular Mountain.grid() hashes the feature and locks its RAM cache;
	# resolving it once avoids doing that work for every lattice/normal sample.
	var result := []
	for f in features:
		var state := {"bounds":Recipe.bounds(f),"additive":f.kind in ["hill","lower"] and f.has("amount")}
		if state.additive:
			state.brush={"centre":Vector2(f.x,f.z),"angle":-deg_to_rad(f.yaw),"aspect":float(f.get("aspect",1)),"square":f.get("shape","circle")=="square","radius":float(f.radius),"amount":float(f.amount),"sign":-1.0 if f.kind=="hill" else 1.0}
		if f.kind=="mountain": state.mountain_grid=Mountain.grid(f)
		result.append(state)
	return result

static func brush_delta(p: Vector2, brush: Dictionary) -> float:
	# A brush's height delta depends only on X/Z. In particular the common zero
	# yaw brush needs no Vector3 rotation or per-sample feature reconstruction.
	var q=p-brush.centre
	if brush.angle!=0.0:
		var rotated=Vector3(q.x,0,q.y).rotated(Vector3.UP,brush.angle)
		q=Vector2(rotated.x,rotated.z)
	q=Vector2(q.x,q.y/brush.aspect)
	var radial=maxf(absf(q.x),absf(q.y)) if brush.square else q.length()
	var weight=1.0-smoothstep(0.0,brush.radius,radial)
	return brush.amount*weight*brush.sign

static func prepare_column(features: Array, prepared: Array, p: Vector2) -> Array:
	# A vertical lattice column shares its support tests and mountain heights.
	# Compose still applies every operation in recipe order at the original Y.
	var result := []
	for i in features.size():
		var state: Dictionary=prepared[i].duplicate()
		state.inside=state.bounds.has_point(p)
		if features[i].kind=="mountain" and state.inside:
			state.mountain_sample=Mountain.sample(features[i],p,state.mountain_grid)
		elif state.additive and state.inside:
			state.additive_delta=brush_delta(p,state.brush)
		result.append(state)
	return result

static func compose_column(origin: Vector3, count: int, spacing: float, height: float, features: Array, column: Array, supplied:=PackedFloat64Array()) -> PackedFloat64Array:
	# Apply each operation in its original order, but resolve a column's constant
	# brush/mountain delta once rather than looking up every old brush at every Y.
	# Retain doubles here: reusing packed float32 mesh samples as a recipe prefix
	# would round intermediate densities and change later nonlinear operations.
	var values=supplied.duplicate()
	if values.is_empty():
		values.resize(count)
		for y in count:
			var p=origin+Vector3(0,y,0)*spacing
			values[y]=p.y-height
	for i in features.size():
		var state: Dictionary=column[i]
		if not state.inside or features[i].kind=="trees":continue
		if state.has("additive_delta"):
			var delta: float=state.additive_delta
			for y in count:values[y]+=delta
		elif state.has("mountain_sample"):
			var delta: float=state.mountain_sample
			for y in count:values[y]-=delta
		else:
			var one_feature=[features[i]];var one_state=[state]
			for y in count:
				values[y]=compose(origin+Vector3(0,y,0)*spacing,values[y],one_feature,one_state)
	return values

static func compose(p: Vector3, d: float, features: Array, prepared: Array=[]) -> float:
	var ready := not prepared.is_empty() and prepared.size()==features.size()
	for feature_index in features.size():
		var f: Dictionary=features[feature_index]
		if f.kind=="trees": continue
		if ready:
			if prepared[feature_index].has("inside"):
				if not prepared[feature_index].inside: continue
			elif not prepared[feature_index].bounds.has_point(Vector2(p.x,p.z)): continue
		elif not Recipe.bounds(f).has_point(Vector2(p.x,p.z)): continue
		if ready and prepared[feature_index].additive:
			d+=float(prepared[feature_index].additive_delta) if prepared[feature_index].has("additive_delta") else brush_delta(Vector2(p.x,p.z),prepared[feature_index].brush)
			continue
		if f.kind=="mountain":
			if ready and prepared[feature_index].has("mountain_sample"):
				d-=float(prepared[feature_index].mountain_sample)
			else:
				d-=Mountain.sample(f,Vector2(p.x,p.z),prepared[feature_index].mountain_grid if ready else Mountain.grid(f))
			continue
		if ready and prepared[feature_index].has("additive_delta"):
			d+=float(prepared[feature_index].additive_delta);continue
		var before := d
		var q := (p-Vector3(f.x,f.y,f.z)).rotated(Vector3.UP,-deg_to_rad(f.yaw))
		var brush_q := Vector2(q.x,q.z/float(f.get("aspect",1)))
		var radial := maxf(absf(brush_q.x),absf(brush_q.y)) if f.get("shape","circle")=="square" else brush_q.length()
		var weight := 1.0-smoothstep(0.0,f.radius,radial)
		# Brush height deltas compose additively; later strokes never move an old cut.
		if f.has("amount") and f.kind in ["hill","lower"]:
			d += float(f.amount)*weight*(-1.0 if f.kind=="hill" else 1.0)
			continue
		match f.kind:
			"hill":
				d=minf(d,maxf(p.y-(f.y+f.height*weight),radial-f.radius))
			"lower":
				d=maxf(d,-maxf(f.y-f.height*weight-p.y,radial-f.radius))
			"flatten":
				d=lerpf(d,p.y-f.y,weight)
			"carve":
				d=maxf(d,-(q.length()-f.radius))
			"ridge", "tunnel":
				if f.has("end_x"):
					var a := Vector3(f.x,f.y,f.z);var b := Vector3(f.end_x,f.end_y,f.end_z)
					var axis := b-a;var length := maxf(axis.length(),.01);axis/=length
					var relative := p-(a+b)*.5
					var axial := relative.dot(axis)
					var distance := Vector2((relative-axis*axial).length()-f.radius,absf(axial)-length*.5)
					var cylinder := distance.max(Vector2.ZERO).length()+minf(maxf(distance.x,distance.y),0)
					d=maxf(d,-cylinder) if f.kind=="tunnel" else minf(d,cylinder)
					continue
				# Quadratic spline, tessellated deterministically into eight capsules.
				var curve := INF
				var a := Vector3(-f.length*.5,0,0)
				for i in range(1,9):
					var t := i/8.0
					var b := Vector3(lerpf(-f.length*.5,f.length*.5,t),0,4*t*(1-t)*f.bend)
					var ab := b-a
					curve=minf(curve,(q-a-ab*clampf((q-a).dot(ab)/ab.length_squared(),0,1)).length()-f.radius)
					a=b
				d=minf(d,curve) if f.kind=="ridge" else maxf(d,-curve)
			"bridge":
				var deck := Base.box(q+Vector3(0,f.thickness*.5,0),Vector3(f.length*.5,f.thickness*.5,f.width*.5))
				for sign_value in [-1.0,1.0]:
					var support := Base.box(q-Vector3(sign_value*(f.length*.5-f.thickness),-f.height*.5,0),Vector3(f.thickness*.5,f.height*.5,f.width*.5))
					deck=minf(deck,support)
				d=minf(d,deck)
		if f.has("amount"): d=lerpf(before,d,1.0-exp(-float(f.amount)))
	return d
