extends SceneTree
const Backend=preload("res://world/showcase_sdf_edits.gd")
const Patch=preload("res://world/showcase_sdf_patch.gd")
const Source=preload("res://world/showcase_height_source.gd")
const Recipe=preload("res://world/sdf_recipe.gd")
func _initialize():
 var info=JSON.parse_string(FileAccess.get_file_as_string("res://assets/showcases/manifest.json"))[0]
 var node=(load("res://assets/showcases/"+info.id+".scn") as PackedScene).instantiate()
 var source=Source.new();assert(source.load_site(info,node))
 var visual: MeshInstance3D
 for child in node.get_children():
  if child is MeshInstance3D and not child.material_override and child.mesh:visual=child;break
 var arrays=visual.mesh.surface_get_arrays(0)
 var uv: PackedVector2Array=arrays[Mesh.ARRAY_TEX_UV]
 var point=Vector2(info.arc+uv[312].x,info.lateral+uv[312].y)
 var height=source.surface_height(point)
 var feature=Recipe.feature("carve",Vector3(point.x,height,point.y));feature.radius=4
 var builder=Patch.new();builder.source=source
 var result=builder.build(arrays,info,[feature])
 print("PATCH_TEST vertices=",result[Mesh.ARRAY_VERTEX].size()," triangles=",result[Mesh.ARRAY_INDEX].size()/3)
 assert(result[Mesh.ARRAY_INDEX].size()>arrays[Mesh.ARRAY_INDEX].size());node.free();quit()
