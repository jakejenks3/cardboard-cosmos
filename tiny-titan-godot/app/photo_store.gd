class_name PhotoStore
extends RefCounted
## Progress photos as they are SHOWN (added 2026-11-29): small pictures for lists, a few full ones for the
## compare, and the line-up transforms kept in the settings. Static helpers; they reach the App autoload when
## they are called (the files and the save are App's: app/app.gd, "Progress photos").
##
## SMALL PICTURES. A list must not hold a 1280 px texture per photo (Journey -> Body once decoded and kept
## every photo of the log at full size to draw them 30 x 40). `thumb(id, side)` is the photo no longer than
## `side` on its longer side: made ONCE from the full photo and kept as a small JPEG in <data>/thumbs
## ("<photo id>_<side>.jpg"), so the next start only reads the small file.
##   - <data>/thumbs is NOT the photo folder (<data>/photos): App._prune_photos lists only that folder, a
##     backup and the sync take photos by the ids the log names (App.photo_path), so a small picture is never
##     taken for a photo, exported, sent or pruned by them. `prune()` removes the small pictures of photos
##     that are gone.
##   - Making one opens the full photo (a few tens of milliseconds, more on a phone), so a list makes them one
##     at a time as its rows come on screen: `thumb_cached` (what is there already, cheap) and `take_turn`
##     (may one be made in this frame?). ui/widgets/photo_frame.gd does that.
##
## FULL PICTURES for the compare, the viewer and the saved picture: `full(id)`, a handful kept (`BIG_KEPT`),
## not App.photo_texture's two dozen.
##
## LINE-UP: settings.photoAlign = {photo id: {x, y, zoom}} (game/photo_pick.gd): `aligns`, `align_of`,
## `set_aligns`.

## The side of a small picture in a list row, and in a tile of the check-in form.
const ROW_SIDE = 128
const TILE_SIDE = 256
## The side of a picture of the flip-book (it changes every moment: a full photo each time would stutter).
const FLIP_SIDE = 720
## How many small textures (up to TILE_SIDE) are kept in memory, and how many bigger ones.
const SMALL_KEPT = 160
const BIG_KEPT = 6
## Small pictures made in one frame may take this long together (microseconds); the first is always made.
const TURN_USEC = 5000
const ALIGN_KEY = "photoAlign"

static var _small = {}
## Bigger textures, the one used last at the end: [[key, texture]].
static var _big = []
static var _dir_ok = false
static var _turn_frame = -1
static var _turn_spent = 0
static var _pruned = false


static func thumb_dir() -> String:
	return str(App.DATA_DIR) + "thumbs"


static func thumb_path(id, side: int) -> String:
	return "%s/%s_%d.jpg" % [thumb_dir(), str(id), side]


static func _key(id, side: int) -> String:
	return "%s|%d" % [str(id), side]


static func _big_get(key: String):
	for i in range(_big.size()):
		if str(_big[i][0]) == key:
			var hit = _big[i]
			_big.remove_at(i)
			_big.append(hit)
			return hit[1]
	return null


static func _big_put(key: String, tex) -> void:
	_big.append([key, tex])
	while _big.size() > BIG_KEPT:
		_big.remove_at(0)


static func _remember(id, side: int, tex) -> void:
	if side > TILE_SIDE:
		_big_put(_key(id, side), tex)
		return
	if _small.size() >= SMALL_KEPT:
		# (the controls on screen keep their own textures; what is asked for again is read from its small file)
		_small.clear()
	_small[_key(id, side)] = tex


## The small picture when it is there already: in memory, or as its file (read now). null when it has to
## be made first, and when the photo itself is not on this device.
static func thumb_cached(id, side: int = TILE_SIDE):
	if id == null or str(id) == "":
		return null
	var key = _key(id, side)
	if side > TILE_SIDE:
		var big = _big_get(key)
		if big != null:
			return big
	elif _small.has(key):
		return _small[key]
	# A small picture is only shown for a photo that is still here.
	if not App.has_photo(id):
		return null
	var path = thumb_path(id, side)
	if not FileAccess.file_exists(path):
		return null
	var img = Image.load_from_file(path)
	if img == null or img.is_empty():
		return null
	var tex = ImageTexture.create_from_image(img)
	_remember(id, side, tex)
	return tex


## The photo no longer than `side` on its longer side, as a texture: from memory, from its small file, or
## made now from the full photo (and its small file written). null when the photo is missing or unreadable.
static func thumb(id, side: int = TILE_SIDE):
	var have = thumb_cached(id, side)
	if have != null:
		return have
	if id == null or not App.has_photo(id):
		return null
	var started = Time.get_ticks_usec()
	var img = Image.load_from_file(App.photo_path(str(id)))
	if img == null or img.is_empty():
		return null
	var w = img.get_width()
	var h = img.get_height()
	var longest = maxi(w, h)
	if longest > side:
		# Halved while it is more than twice too big (each halving averages four pixels: no speckle), the
		# rest in one step.
		while maxi(img.get_width(), img.get_height()) >= side * 2 and mini(img.get_width(), img.get_height()) >= 4:
			img.shrink_x2()
		w = img.get_width()
		h = img.get_height()
		longest = maxi(w, h)
		if longest > side:
			var k = float(side) / float(longest)
			img.resize(maxi(1, int(round(w * k))), maxi(1, int(round(h * k))), Image.INTERPOLATE_BILINEAR)
	if img.get_format() != Image.FORMAT_RGB8:
		img.convert(Image.FORMAT_RGB8)
	if not _dir_ok:
		DirAccess.make_dir_recursive_absolute(thumb_dir())
		_dir_ok = true
	# (a small picture that cannot be written is simply made again next time)
	img.save_jpg(thumb_path(id, side), 0.82)
	var tex = ImageTexture.create_from_image(img)
	_remember(id, side, tex)
	_turn_spent += int(Time.get_ticks_usec() - started)
	return tex


## May a small picture be made in this frame? The first asker of a frame always may; after that only while
## the ones made in this frame took less than TURN_USEC together. (Lists ask before they call `thumb`.)
static func take_turn() -> bool:
	var f = Engine.get_process_frames()
	if f != _turn_frame:
		_turn_frame = f
		_turn_spent = 0
		return true
	return _turn_spent < TURN_USEC


## The whole photo as a texture (the compare, the viewer, the saved picture), or null when it is missing.
## Only a handful are kept; a photo shown again after that is opened again.
static func full(id):
	if id == null or str(id) == "":
		return null
	var key = _key(id, 0)
	var have = _big_get(key)
	if have != null:
		return have
	if not App.has_photo(id):
		return null
	var img = Image.load_from_file(App.photo_path(str(id)))
	if img == null or img.is_empty():
		return null
	var tex = ImageTexture.create_from_image(img)
	_big_put(key, tex)
	return tex


## Let go of every texture kept here (a phone short of memory; the small files stay).
static func forget() -> void:
	_small.clear()
	_big.clear()


## Remove the small pictures of photos that are no longer on this device. Once per run of the game is
## enough (`prune_once`): photos only go when a check-in is edited or deleted.
static func prune() -> int:
	var d = DirAccess.open(thumb_dir())
	if d == null:
		return 0
	var gone = 0
	for f in d.get_files():
		var name = str(f)
		if not name.ends_with(".jpg"):
			continue
		var cut = name.rfind("_")
		if cut <= 0:
			continue
		var id = name.substr(0, cut)
		if not App.has_photo(id):
			d.remove(name)
			gone += 1
	if gone > 0:
		forget()
	return gone


static func prune_once() -> void:
	if _pruned:
		return
	_pruned = true
	prune()


# ---------------------------------------------------------------------------
# Line-up (settings.photoAlign)
# ---------------------------------------------------------------------------

## The stored transforms: {photo id: {x, y, zoom}}.
static func aligns() -> Dictionary:
	var v = App.settings().get(ALIGN_KEY)
	return v if v is Dictionary else {}


## The transform a photo is shown with ({x: 0, y: 0, zoom: 1} when it was never moved).
static func align_of(id) -> Dictionary:
	return PhotoPick.align_of(aligns(), id)


## Store the transforms of these photos ({photo id: {x, y, zoom}}) in the settings. The transforms of
## photos the log no longer names are dropped on the way. Nothing is written when nothing changed.
static func set_aligns(changed: Dictionary) -> bool:
	var before = aligns()
	var keep = App.referenced_photo_ids()
	var out = PhotoPick.with_align(before, null, null, keep)
	for id in changed:
		out = PhotoPick.with_align(out, id, changed[id])
	if JSON.stringify(out) == JSON.stringify(PhotoPick.with_align(before, null, null)):
		return false
	App.update_settings({ALIGN_KEY: out})
	return true


# ---------------------------------------------------------------------------
# The reference day, the archive and the two points (2026-11-30)
# ---------------------------------------------------------------------------

## The reference check-in of an angle ({} when there is no photo of it).
static func ref_entry(angle: String) -> Dictionary:
	return PhotoPick.ref_entry(App.body(), angle, App.settings())


## The photo id of the reference of an angle, or null.
static func reference_photo(angle: String):
	return PhotoPick.photo_of(ref_entry(angle), angle)


## Make the check-ins of this day the reference.
static func set_reference(date: String) -> void:
	App.update_settings({PhotoPick.REF_KEY: date})


static func is_archived(entry_id) -> bool:
	return PhotoPick.archived(App.settings()).has(str(entry_id))


## Archive a check-in's photos (hidden from the compares; the check-in, its weight and its photos stay in the log and
## its backups) or bring them back.
static func set_archived(entry_id: String, on: bool) -> void:
	App.update_settings({PhotoPick.ARCHIVE_KEY: PhotoPick.with_archive(App.settings(), entry_id, on)})


## A photo's two points ([] when it has none).
static func points_of(photo_id) -> Array:
	return PhotoPick.points_of(App.settings(), photo_id)


static func set_points(photo_id: String, pts: Array) -> void:
	App.update_settings({PhotoPick.POINTS_KEY: PhotoPick.with_points(App.settings(), photo_id, pts)})


## Where the reference's two points of an angle are drawn in its frame (shares of the frame, its line-up applied), or
## [] when the reference has none.
static func reference_points(angle: String) -> Array:
	var rid = reference_photo(angle)
	var pts = points_of(rid)
	if pts.is_empty():
		return []
	return [PhotoPick.apply(align_of(rid), pts[0]), PhotoPick.apply(align_of(rid), pts[1])]


# ---------------------------------------------------------------------------
# The log's photos
# ---------------------------------------------------------------------------

## The check-in and the angle a photo belongs to: {"entry": check-in, "angle"}, or {} when no check-in
## names it.
static func owner_of(photo_id) -> Dictionary:
	if photo_id == null:
		return {}
	for e in App.body():
		for a in TT.PHOTO_ANGLES:
			if PhotoPick.photo_of(e, a) == str(photo_id):
				return {"entry": e, "angle": a}
	return {}
