extends SceneTree
## Rebuild the Windows icon locally with Godot's own SVG rasterizer.
const SIZES := [16, 32, 48, 64, 128, 256]

func _initialize() -> void:
	var art := FileAccess.get_file_as_string("res://assets/icon.svg")
	var offset := 6 + 16 * SIZES.size()
	var icon := StreamPeerBuffer.new()
	var layers := PackedByteArray()
	icon.put_u16(0)
	icon.put_u16(1)
	icon.put_u16(SIZES.size())
	for side: int in SIZES:
		var raster := Image.new()
		if raster.load_svg_from_string(art, 2.) != OK:
			quit(1)
			return
		raster.resize(side, side, Image.INTERPOLATE_LANCZOS)
		var payload := _dib(raster)
		icon.put_u8(side % 256)
		icon.put_u8(side % 256)
		icon.put_u16(0)
		icon.put_u16(1)
		icon.put_u16(32)
		icon.put_u32(payload.size())
		icon.put_u32(offset + layers.size())
		layers.append_array(payload)
	var file := FileAccess.open("res://assets/icon.ico", FileAccess.WRITE)
	if file == null:
		quit(1)
		return
	file.store_buffer(icon.data_array)
	file.store_buffer(layers)
	file.close()
	print("ICON ", SIZES, " save root ", ProjectSettings.globalize_path("user://saves"))
	quit(0)

# Store BGRA DIBs with an AND mask so older Windows shell readers also
# display small icons without needing an embedded PNG decoder.
func _dib(raster: Image) -> PackedByteArray:
	var side := raster.get_width()
	var stride := ceili(side / 32.0) * 4
	var mask := PackedByteArray()
	mask.resize(stride * side)
	var header := StreamPeerBuffer.new()
	for n in [40, side, side * 2, 0x00200001, 0, side * side * 4, 0, 0, 0, 0]:
		header.put_u32(n)
	raster.convert(Image.FORMAT_RGBA8)
	raster.flip_y()
	var pixels := raster.get_data()
	for y in side:
		for x in side:
			var offset := (y * side + x) * 4
			var red := pixels[offset]
			pixels[offset] = pixels[offset + 2]
			pixels[offset + 2] = red
			if pixels[offset + 3] == 0:
				mask[y * stride + (x >> 3)] |= 128 >> (x % 8)
	return header.data_array + pixels + mask
