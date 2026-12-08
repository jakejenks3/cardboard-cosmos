class_name WebFiles
extends RefCounted
## Files in the web build, where there are no folders to pick from: a file goes
## to the browser (on an iPhone, the share sheet: Save to Files, Photos, ...)
## and comes from its file chooser. A phone only opens either inside a tap, so
## the page shows a real button for it (web/tt.js, ttFile).

## The JavaScriptBridge callback of the file chooser (it must stay referenced).
static var _picked = null
static var _on_pick: Callable
static var _saved = null
static var _on_saved: Callable
static var _copied = null
## Why the file picked last could not be used ("" when it could, or when the chooser was closed).
static var last_error: String = ""
static var _on_copied: Callable


static func available() -> bool:
	return OS.has_feature("web") and JavaScriptBridge.get_interface("ttFile") != null


## Hand `bytes` to the browser as a file called `file_name`. `label` is the button's text.
## `done` (optional) is called once the player has tapped the button.
static func save(file_name: String, mime: String, bytes: PackedByteArray, label: String = "Save it", done: Callable = Callable()) -> void:
	var f = JavaScriptBridge.get_interface("ttFile")
	if f == null:
		return
	_on_saved = done
	_saved = JavaScriptBridge.create_callback(WebFiles._did_save)
	f.save(file_name, mime, Marshalls.raw_to_base64(bytes), label, _saved)


static func _did_save(_args: Array) -> void:
	if _on_saved.is_valid():
		_on_saved.call()


## Put `text` on the clipboard: at once inside a tap, else a real button shows
## for the player to tap. `done` (optional) is called once it really is there.
static func copy(text: String, label: String = "Copy", done: Callable = Callable()) -> void:
	var w = JavaScriptBridge.get_interface("window")
	if w == null:
		return
	_on_copied = done
	_copied = JavaScriptBridge.create_callback(WebFiles._did_copy)
	w.ttCopy(text, label, _copied)


static func _did_copy(_args: Array) -> void:
	if _on_copied.is_valid():
		_on_copied.call()


## Let the player choose a file; `done` gets (file name, bytes), or ("", empty) if none.
## With `max_side`, a picture arrives as a JPEG no longer than that on its longer
## side, the right way up (a phone's photo, from the camera or the library).
static func pick(accept: String, label: String, done: Callable, max_side: int = 0) -> void:
	var f = JavaScriptBridge.get_interface("ttFile")
	if f == null:
		return
	_on_pick = done
	_picked = JavaScriptBridge.create_callback(WebFiles._got)
	f.pick(accept, label, _picked, max_side)


## (2026-11-30) The ghost camera (web/tt.js ttCam): the live camera in a 3:4 frame with `opts.ghost` (a photo's bytes)
## faint over it and rings at `opts.points` (shares of the frame) named `opts.words`. `done` as for `pick` (the picture
## comes as a JPEG no longer than `opts.maxSide`); its Library key opens the file chooser and answers the same way.
## False when the page has no camera to offer (then use `pick`).
static func camera(opts: Dictionary, done: Callable) -> bool:
	var c = JavaScriptBridge.get_interface("ttCam")
	if c == null or not bool(c.can()):
		return false
	var o = opts.duplicate()
	if o.get("ghost") is PackedByteArray:
		o.ghost = Marshalls.raw_to_base64(o.ghost)
	_on_pick = done
	_picked = JavaScriptBridge.create_callback(WebFiles._got)
	return bool(c.open(JSON.stringify(o), _picked))


## The picture picked last, again, no longer than `max_side` (the game could not take the larger one: an iPhone
## short of memory after a photo or two). `done` as for `pick`. False when there is no picture to read again.
static func again(max_side: int, done: Callable) -> bool:
	var f = JavaScriptBridge.get_interface("ttFile")
	if f == null:
		return false
	_on_pick = done
	_picked = JavaScriptBridge.create_callback(WebFiles._got)
	return bool(f.again(max_side, _picked))


## What became of the file picked last, as the page tells it (how it was read, its kind and size): for
## Settings -> Phone app, so a picture that would not load can be told apart from here.
static func last_pick() -> String:
	if not OS.has_feature("web"):
		return ""
	var v = JavaScriptBridge.eval("(window.ttFile && window.ttFile.last) || ''", true)
	return str(v) if v != null else ""


## What kind of picture these bytes are, by how they begin: "jpeg", "png", "webp", "heic" or "".
## A JPEG's width and height read from its header (nothing decoded), or (0, 0) when it is not a whole JPEG the
## game can open: a frame of kind SOF0 / SOF1 / SOF2 (baseline, extended, progressive) and the end marker last.
## (2026-11-28: the iPhone's "Could not read that image (jpeg, 373 KB)" for a second and third photo: opening,
## shrinking and saving one again took about 60 MB more of the game's memory, which a phone may not give. The
## page's own JPEG, already small enough, is now stored as it is: App.import_photo_bytes.)
static func jpeg_size(b: PackedByteArray) -> Vector2i:
	var n = b.size()
	if n < 16 or b[0] != 0xFF or b[1] != 0xD8:
		return Vector2i.ZERO
	# (the end marker, maybe followed by a little padding)
	var end_ok = false
	for k in range(n - 2, maxi(1, n - 34), -1):
		if b[k] == 0xFF and b[k + 1] == 0xD9:
			end_ok = true
			break
	if not end_ok:
		return Vector2i.ZERO
	var i = 2
	while i + 8 < n:
		if b[i] != 0xFF:
			return Vector2i.ZERO
		var m = b[i + 1]
		if m == 0xFF:
			i += 1
			continue
		if m == 0x01 or (m >= 0xD0 and m <= 0xD8):
			i += 2
			continue
		if m == 0xD9 or m == 0xDA:
			return Vector2i.ZERO
		var seg = (int(b[i + 2]) << 8) | int(b[i + 3])
		if seg < 2:
			return Vector2i.ZERO
		if m == 0xC0 or m == 0xC1 or m == 0xC2:
			var h = (int(b[i + 5]) << 8) | int(b[i + 6])
			var w = (int(b[i + 7]) << 8) | int(b[i + 8])
			if w <= 0 or h <= 0:
				return Vector2i.ZERO
			return Vector2i(w, h)
		if m >= 0xC3 and m <= 0xCF and m != 0xC4 and m != 0xC8 and m != 0xCC:
			# (lossless or arithmetic coding: not for the game's decoder)
			return Vector2i.ZERO
		i += 2 + seg
	return Vector2i.ZERO


static func kind_of(bytes: PackedByteArray) -> String:
	if bytes.size() < 12:
		return ""
	if bytes[0] == 0xFF and bytes[1] == 0xD8:
		return "jpeg"
	if bytes[0] == 0x89 and bytes[1] == 0x50 and bytes[2] == 0x4E and bytes[3] == 0x47:
		return "png"
	if bytes.slice(0, 4).get_string_from_ascii() == "RIFF":
		return "webp"
	if bytes.slice(4, 8).get_string_from_ascii() == "ftyp":
		return "heic"
	return ""


static func _got(args: Array) -> void:
	var file_name = str(args[0]) if args.size() > 0 else ""
	var b64 = str(args[1]) if args.size() > 1 else ""
	last_error = str(args[2]) if args.size() > 2 and args[2] != null else ""
	var bytes = Marshalls.base64_to_raw(b64) if b64 != "" else PackedByteArray()
	if _on_pick.is_valid():
		_on_pick.call(file_name, bytes)
