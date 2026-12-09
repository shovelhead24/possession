extends SceneTree
## Prepared and column-prepared evaluators must preserve the original recipe,
## including arbitrary ordering, legacy brushes, nonlinear cuts and boundaries.
const Recipe=preload("res://world/sdf_recipe.gd")
const Prepared=preload("res://world/sdf_prepared_recipe.gd")
func _initialize():
 var features=[]
 for kind in Recipe.TYPES:
  var f=Recipe.feature(kind,Vector3(9988.3,507.2,9162.3))
  f.radius=12.0;f.yaw=37.0;f.aspect=1.3
  if kind=="mountain":f.radius=20.0;f.erosion_steps=0
  if kind in ["ridge","tunnel"]:f.bend=4.0
  features.append(f)
 var brush=Recipe.feature("hill",Vector3(9998,502,9163));brush.amount=7.3;brush.shape="ellipse";brush.yaw=72.3;brush.aspect=1.7;features.append(brush)
 var lower=Recipe.feature("lower",Vector3(9995,507,9161));lower.amount=2.4;lower.shape="square";lower.yaw=21.4;lower.aspect=.7;features.append(lower)
 var tunnel=Recipe.feature("tunnel",Vector3(9980,506,9157))
 tunnel.end_x=10020;tunnel.end_y=510;tunnel.end_z=9170;features.append(tunnel)
 var count=0
 for sequence in [features,reverse(features)]:
  var prepared=Prepared.prepare(sequence)
  for dz in range(-26,27,3):
   for dx in range(-26,27,3):
    var p=Vector3(9988.3+dx,0,9162.3+dz)
    var column=Prepared.prepare_column(sequence,prepared,Vector2(p.x,p.z))
    var origin=Vector3(p.x,478,p.z)
    var bulk=Prepared.compose_column(origin,20,3.0,504.0,sequence,column)
    var prefix=sequence.size()/2
    var first=Prepared.compose_column(origin,20,3.0,504.0,sequence.slice(0,prefix),column.slice(0,prefix))
    var appended=Prepared.compose_column(origin,20,3.0,504.0,sequence.slice(prefix),column.slice(prefix),first)
    for y in range(478,538,3):
     p.y=y
     var original=Recipe.compose(p,p.y-504.0,sequence)
     assert(original==Prepared.compose(p,p.y-504.0,sequence,prepared),"Prepared evaluation changed density")
     assert(original==Prepared.compose(p,p.y-504.0,sequence,column),"Column evaluation changed density")
     assert(original==bulk[(y-478)/3],"Bulk column evaluation changed density")
     assert(original==appended[(y-478)/3],"Cached prefix evaluation changed density")
     count+=1
 print("SDF_PREPARED_RECIPE_PASS exact_samples=",count)
 quit()
func reverse(value: Array) -> Array:
 var result=value.duplicate();result.reverse();return result
