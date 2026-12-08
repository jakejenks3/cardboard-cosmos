extends SceneTree
## Unit test for how a picture becomes a progress photo (App.import_photo_bytes, WebFiles.jpeg_size).
## 2026-11-28, the iPhone: "Could not read that image (jpeg, 373 KB)" for the second and third photo. Opening,
## shrinking and saving a 1600 px picture again took about 60 MB more of the game's memory; a JPEG the phone's
## page already made small enough is now stored as it is.
##   godot --headless --path . --script res://tests/photo_test.gd   (with TINY_TITAN_DATA set to a throwaway folder)
## Prints PHOTO: X/Y passed and exits with 1 when anything fails.

var passed = 0
var total = 0


func ok(cond: bool, what: String, detail = "") -> void:
	total += 1
	if cond:
		passed += 1
	else:
		print("FAIL  %s  %s" % [what, str(detail)])


func _init() -> void:
	_run()


func _jpeg(w: int, h: int) -> PackedByteArray:
	var img = Image.create(w, h, false, Image.FORMAT_RGB8)
	for y in range(0, h, 7):
		for x in range(0, w, 7):
			img.set_pixel(x, y, Color(float(x % 255) / 255.0, float(y % 255) / 255.0, 0.4))
	return img.save_jpg_to_buffer(0.9)


func _run() -> void:
	var small = _jpeg(1000, 750)
	var big = _jpeg(1600, 1200)
	var tall = _jpeg(720, 1280)
	ok(WebFiles.jpeg_size(small) == Vector2i(1000, 750), "a JPEG's size from its header", WebFiles.jpeg_size(small))
	ok(WebFiles.jpeg_size(tall) == Vector2i(720, 1280), "a tall one", WebFiles.jpeg_size(tall))
	ok(WebFiles.jpeg_size(big) == Vector2i(1600, 1200), "a big one", WebFiles.jpeg_size(big))
	ok(WebFiles.jpeg_size(small.slice(0, small.size() / 2)) == Vector2i.ZERO, "a JPEG cut short (no end marker) is none")
	var png = Image.create(40, 30, false, Image.FORMAT_RGB8).save_png_to_buffer()
	ok(WebFiles.jpeg_size(png) == Vector2i.ZERO and WebFiles.jpeg_size(PackedByteArray([1, 2, 3])) == Vector2i.ZERO, "a PNG or a few bytes are none")
	var junk = PackedByteArray([0xFF, 0xD8]) + PackedByteArray(range(200).map(func(k): return k % 251)) + PackedByteArray([0xFF, 0xD9])
	ok(WebFiles.jpeg_size(junk) == Vector2i.ZERO, "a JPEG start and end around junk is none")

	await process_frame
	var app = root.get_node_or_null("App")
	if app == null:
		print("SKIP  the import: no App")
	else:
		var id = app.import_photo_bytes(small, "front.jpg")
		var stored = FileAccess.get_file_as_bytes(app.photo_path(id)) if id != "" else PackedByteArray()
		ok(id != "" and stored == small and app.photo_error == "", "a JPEG small enough is stored as it is, byte for byte", [id, stored.size(), small.size()])
		var tex = app.photo_texture(id) if id != "" else null
		ok(tex != null and tex.get_width() == 1000, "and shows as a photo")
		var id2 = app.import_photo_bytes(big, "side.jpg")
		var back = Image.load_from_file(app.photo_path(id2)) if id2 != "" else null
		ok(id2 != "" and back != null and maxi(back.get_width(), back.get_height()) == app.PHOTO_MAX_SIDE, "a bigger one is shrunk to the size photos are kept at", [id2, back.get_size() if back != null else null])
		ok(id2 != id, "each photo has its own id")
		var id3 = app.import_photo_bytes(junk, "back.jpg")
		ok(id3 == "" and app.photo_error != "", "junk is not stored, and the reason is said", app.photo_error)
		var id4 = app.import_photo_bytes(png, "x.png")
		ok(id4 != "" and app.photo_error == "", "a PNG still goes the long way (opened and saved as a JPEG)")
	print("PHOTO: %d/%d passed" % [passed, total])
	quit(0 if passed == total else 1)
