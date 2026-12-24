extends Node
## Viewport controls affect this demo's main world, not the cached weapon view.
var arena: Node3D
var picker: OptionButton
func setup(owner_arena: Node3D):
	arena=owner_arena
	var column=VBoxContainer.new();column.name="Graphics";arena.cloud_review.tabs.add_child(column)
	var heading=Label.new();heading.text="EDGE SMOOTHING";column.add_child(heading)
	var description=Label.new();description.text="MSAA smooths geometry edges. Supersampling also smooths\nfoliage cutouts, but costs more performance.\nCompare while moving.";column.add_child(description)
	picker=OptionButton.new();column.add_child(picker)
	for title in ["Off", "2x MSAA", "4x MSAA", "Supersampling 125%", "Supersampling 150%", "2x MSAA + 125% supersampling"]:picker.add_item(title)
	picker.item_selected.connect(set_quality)
	set_quality(1)
func set_quality(index: int):
	index=clampi(index,0,5);picker.select(index)
	var viewport=arena.get_viewport()
	viewport.msaa_3d=[Viewport.MSAA_DISABLED,Viewport.MSAA_2X,Viewport.MSAA_4X,Viewport.MSAA_DISABLED,Viewport.MSAA_DISABLED,Viewport.MSAA_2X][index]
	viewport.screen_space_aa=Viewport.SCREEN_SPACE_AA_DISABLED
	viewport.scaling_3d_mode=Viewport.SCALING_3D_MODE_BILINEAR
	viewport.scaling_3d_scale=[1.0,1.0,1.0,1.25,1.5,1.25][index]
