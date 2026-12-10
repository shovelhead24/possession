extends RefCounted
## Derived meshes only. One replaceable file per initial tile, never a save.
## Startup's single terrain worker owns this instance. Never used by live edits.
const LIMIT=16*1024*1024
var directory: String
var version: String
var hits=0
var written=0

func _init(folder="user://possession-edit-columns-v1"):
	directory=folder
	if DirAccess.make_dir_recursive_absolute(directory)!=OK:
		directory=""
		return
	# Source.identity already covers the DEM, recipe, mesher and Godot version.
	for script in ["terrain_drive_cuts","sdf_field_cache","ring_frame","terrain_drive_edit_cache","wilderness_edit_columns"]:
		var hash_code=FileAccess.get_sha256("res://world/"+script+".gd")
		if hash_code.is_empty():
			directory=""
			return
		version+=hash_code

func path(key: Vector2i) -> String:
	return directory.path_join("%d_%d.bin"%[key.x,key.y])

func digest(identity: String,key: Vector2i,ordered: Array,payload: PackedByteArray) -> PackedByteArray:
	var hash_context=HashingContext.new()
	hash_context.start(HashingContext.HASH_SHA256)
	hash_context.update(var_to_bytes([version,identity,key,ordered]))
	hash_context.update(payload)
	return hash_context.finish()

func read(identity: String,key: Vector2i,ordered: Array) -> Dictionary:
	if directory.is_empty() or not FileAccess.file_exists(path(key)):return {}
	var file=FileAccess.open(path(key),FileAccess.READ)
	if not file or file.get_length()<=32 or file.get_length()>LIMIT+32:return {}
	var signature=file.get_buffer(32)
	var payload=file.get_buffer(file.get_length()-32)
	if signature!=digest(identity,key,ordered,payload):return {}
	var parts: Variant=bytes_to_var(payload)
	if not parts is Dictionary or parts.size()>625:return {}
	for column in parts:
		var part=parts[column]
		if not column is Vector2i or not part is Dictionary:return {}
		if not part.get("vertices") is PackedVector3Array or not part.get("normals") is PackedVector3Array or not part.get("indices") is PackedInt32Array:return {}
		if part.vertices.size()!=part.normals.size() or part.indices.size()%3:return {}
		for i in part.indices:
			if i<0 or i>=part.vertices.size():return {}
	hits+=1
	return parts

func write(identity: String,key: Vector2i,ordered: Array,parts: Dictionary):
	if directory.is_empty() or parts.is_empty():return
	var meshes={}
	for column in parts:
		var p=parts[column]
		meshes[column]={"vertices":p.vertices,"normals":p.normals,"indices":p.indices}
	var payload=var_to_bytes(meshes)
	if payload.size()>LIMIT:return
	var temp=path(key)+".%d.tmp"%OS.get_process_id()
	var file=FileAccess.open(temp,FileAccess.WRITE)
	if not file:return
	file.store_buffer(digest(identity,key,ordered,payload))
	file.store_buffer(payload)
	file.flush()
	var ok=file.get_error()==OK
	file.close()
	if ok and DirAccess.rename_absolute(temp,path(key))==OK:
		written+=1
	else:
		DirAccess.remove_absolute(temp)
