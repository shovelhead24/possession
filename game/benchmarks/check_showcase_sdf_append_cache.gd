extends SceneTree
## Exercise cache fallback independently of player scenes, saves and journals.
const Patch=preload("res://world/showcase_sdf_patch.gd")
const Recipe=preload("res://world/sdf_recipe.gd")
const Frame=preload("res://world/ring_frame.gd")
class Ground extends RefCounted:
 var height=500.0
 func surface_height(_point: Vector2) -> float:return height
 func sample_density(point: Vector3) -> float:return point.y-height
func verify(builder, base, info, features, title):
 var result=builder.build(base,info,features)
 var fresh=Patch.new();fresh.source=builder.source
 assert(var_to_bytes(result)==var_to_bytes(fresh.build(base,info,features)),"Cache changed mesh: "+title)
 assert(builder.cached_bytes<=Patch.CACHE_BYTES and builder.cell_order.size()<=Patch.CACHE_CELLS,"Unbounded field cache")
 print("APPEND_CACHE_EXACT ",title," columns=",builder.profile.reused_columns," normals=",builder.profile.reused_normals," bytes=",builder.cached_bytes)
 return result
func _initialize():
 var info={"arc":10000.0,"base":500.0,"lateral":10000.0}
 var uv=PackedVector2Array([Vector2(-25,-25),Vector2(0,-25),Vector2(-25,0),Vector2(0,0)])
 var vertices=PackedVector3Array();var normals=PackedVector3Array();var colors=PackedColorArray();var uv2=PackedVector2Array()
 for p in uv:
  vertices.append(Frame.position(info.arc+p.x,500,info.lateral+p.y)-Frame.position(info.arc,500,info.lateral))
  normals.append(Vector3.UP);colors.append(Color.WHITE);uv2.append(Vector2.ZERO)
 var base=[];base.resize(Mesh.ARRAY_MAX)
 base[Mesh.ARRAY_VERTEX]=vertices;base[Mesh.ARRAY_NORMAL]=normals;base[Mesh.ARRAY_COLOR]=colors
 base[Mesh.ARRAY_TEX_UV]=uv;base[Mesh.ARRAY_TEX_UV2]=uv2;base[Mesh.ARRAY_INDEX]=PackedInt32Array([0,2,1,1,2,3])
 var builder=Patch.new();builder.source=Ground.new()
 var hill=Recipe.feature("hill",Vector3(9987.5,500,9987.5));hill.radius=10.0;hill.amount=8.0
 var crater=Recipe.feature("carve",Vector3(9987.5,508,9987.5));crater.radius=3.0
 var deep=crater.duplicate(true);deep.y=480.0
 var high=crater.duplicate(true);high.y=540.0
 var current=[hill]
 verify(builder,base,info,current,"initial")
 for f in [crater,deep,high]:
  current.append(f);verify(builder,base,info,current,"append y="+str(f.y))
  assert(builder.profile.reused_columns>0,"Append lost exact prefix lattice")
 verify(builder,base,info,current.duplicate(true),"same recipe")
 assert(builder.profile.reused_cells==1 and builder.profile.rebuilt_cells==0)
 var modified=current.duplicate(true);modified[0].amount=9.0
 verify(builder,base,info,modified,"compacted dose changed")
 assert(builder.profile.reused_columns==0,"Changed prefix reused stale density")
 verify(builder,base,info,current.slice(0,2),"undo")
 verify(builder,base,info,current,"redo")
 var new_ground=Ground.new();new_ground.height=500.25;builder.source=new_ground
 verify(builder,base,info,current,"source changed")
 assert(builder.profile.reused_columns==0 and builder.profile.reused_cells==0)
 verify(builder,base.duplicate(true),info,current,"layout changed")
 assert(builder.profile.reused_columns==0 and builder.profile.reused_cells==0)
 print("SHOWCASE_APPEND_CACHE_PASS");quit()
