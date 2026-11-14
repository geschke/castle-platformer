@warning_ignore_start("integer_division")
extends SceneTree
## Baut aus den Quellbildern die Tile-Atlanten für beide Grafikstile.
##
##   godot --headless --path . -s tools/build_tiles.gd
##
## Quellbilder liegen in assets/tiles/src/ (beliebige Größe, quadratisch, NAHTLOS):
##   stone.png       Mauerwerk für Wände, Böden, Decken
##   background.png  Hintergrundmauer (ohne Kollision, wird abgedunkelt)
##   wood.png        Holzplanken für Plattformen
## Fehlt ein Quellbild, wird ein Platzhalter erzeugt und dort abgelegt. Eigene Fotos also
## einfach unter demselben Namen hineinlegen und das Script erneut starten.
##
## Ergebnis:
##   assets/tiles/atlas_painted.png  32-px-Kacheln, weich ("gemalt")
##   assets/tiles/atlas_retro.png    16-px-Kacheln mit fester Palette, 2-fach vergrößert
## Beide haben dasselbe Layout, darum passt ein TileSet zu beiden.
##
## Mit `-- --tileset` wird zusätzlich assets/tiles/castle_tileset.tres neu gebaut.
## Das ist nur nötig, wenn sich das Layout unten ändert (vorher einmal
## `godot --headless --path . --import` ausführen, damit die PNGs importiert sind).
##
## Atlas-Layout (in Kacheln):
##   Spalten 0-3, Zeilen 0-3: Stein, 16 Varianten. Index = oben*1 + rechts*2 + unten*4 + links*8,
##                            ein Bit ist gesetzt, wenn auf der Seite ebenfalls Stein liegt.
##   Spalte 4, Zeile 0:       Hintergrundmauer
##   Spalten 4-7, Zeile 1:    Holz: einzeln, linkes Ende, Mitte, rechtes Ende

const TILE := 32
const DIR := "res://assets/tiles/"
const SRC_DIR := "res://assets/tiles/src/"
const ATLAS_SIZE := Vector2i(8, 4)

const BG_POS := Vector2i(4, 0)
const WOOD_ROW := 1
const WOOD_FIRST_COL := 4

## Retro-Palette: wenige, aufeinander abgestimmte Farben. Alles wird auf die nächste gerundet.
const PALETTE := [
	Color("0e0c12"), Color("1c1922"), Color("2a2633"), Color("3b3645"),
	Color("4f4958"), Color("67606f"), Color("837b88"), Color("a59ca6"),
	Color("c9bfc4"),
	Color("2b1d17"), Color("4a3123"), Color("6e4a30"), Color("94673f"), Color("b98c58"),
	Color("1d2230"), Color("2c3447"),
]


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(SRC_DIR)
	var stone := _source("stone.png", _make_bricks(Color("6d6672"), Color("2b2730"), 0.10))
	var background := _source("background.png", _make_bricks(Color("4a4a5c"), Color("1e1e28"), 0.06))
	var wood := _source("wood.png", _make_wood())

	_atlas(stone, background, wood, TILE, false).save_png(DIR + "atlas_painted.png")
	var retro := _atlas(stone, background, wood, TILE / 2, true)
	retro.resize(retro.get_width() * 2, retro.get_height() * 2, Image.INTERPOLATE_NEAREST)
	retro.save_png(DIR + "atlas_retro.png")
	print("Atlanten geschrieben: atlas_painted.png, atlas_retro.png")

	if "--tileset" in OS.get_cmdline_user_args():
		_build_tileset()
	quit()


# --- Quellbilder -------------------------------------------------------------

func _source(file: String, placeholder: Image) -> Image:
	var path := SRC_DIR + file
	if FileAccess.file_exists(path):
		return Image.load_from_file(path)
	placeholder.save_png(path)
	print("Platzhalter erzeugt: ", path)
	return placeholder


func _noise(seed_value: int, frequency: float) -> Image:
	var noise := FastNoiseLite.new()
	noise.seed = seed_value
	noise.frequency = frequency
	noise.fractal_octaves = 4
	return noise.get_seamless_image(64, 64)


## Mauerwerk, 64x64, nahtlos: zwei Steinreihen, die zweite um einen halben Stein versetzt.
func _make_bricks(base: Color, mortar: Color, variation: float) -> Image:
	var img := Image.create_empty(64, 64, false, Image.FORMAT_RGBA8)
	var grain := _noise(7, 0.08)
	for y in 64:
		var row := y / 32
		for x in 64:
			var bx := (x + row * 32) % 64  # Position innerhalb des Steins
			var by := y % 32
			var n := grain.get_pixel(x, y).r - 0.5
			if by < 3 or bx < 3:
				img.set_pixel(x, y, mortar.lightened(n * 0.2))
				continue
			# Jeder Stein bekommt eine eigene, leicht andere Helligkeit.
			var brick_id := row * 7 + int((x + row * 32) / 64.0)
			var tint := (fmod(brick_id * 0.618, 1.0) - 0.5) * variation * 2.0
			var c := base.lightened(tint + n * 0.25) if tint + n * 0.25 > 0.0 \
				else base.darkened(-(tint + n * 0.25))
			# Kanten des Steins etwas heller (oben/links) bzw. dunkler (unten/rechts).
			if by < 6 or bx < 6:
				c = c.lightened(0.08)
			elif by > 28 or bx > 60:
				c = c.darkened(0.15)
			img.set_pixel(x, y, c)
	return img


## Holzplanken, 64x64, nahtlos: zwei Bretter übereinander mit Maserung.
func _make_wood() -> Image:
	var img := Image.create_empty(64, 64, false, Image.FORMAT_RGBA8)
	var grain := _noise(3, 0.05)
	var base := Color("7a5233")
	for y in 64:
		for x in 64:
			var by := y % 32
			var n := grain.get_pixel(x, y).r
			var stripe := sin(y * 0.9 + n * 9.0) * 0.5 + 0.5
			var c := base.darkened(stripe * 0.25).lightened((n - 0.5) * 0.2)
			if by < 2:
				c = Color("2b1d17")
			elif by < 5:
				c = c.lightened(0.15)
			elif by > 29:
				c = c.darkened(0.3)
			img.set_pixel(x, y, c)
	return img


# --- Atlas -------------------------------------------------------------------

func _atlas(stone: Image, background: Image, wood: Image, size: int, retro: bool) -> Image:
	var atlas := Image.create_empty(ATLAS_SIZE.x * size, ATLAS_SIZE.y * size, false, Image.FORMAT_RGBA8)
	var stone_tile := _scaled(stone, size)
	var edge := maxi(1, size / 10)  # Breite der Kantenschattierung

	for mask in 16:
		var tile := stone_tile.duplicate() as Image
		_shade_edges(tile, mask, edge)
		_put(atlas, tile, Vector2i(mask % 4, mask / 4), size, retro)

	var bg := _scaled(background, size)
	_adjust(bg, 0.55)
	_put(atlas, bg, BG_POS, size, retro)

	# Holz: Bit 1 = links ist auch Holz, Bit 2 = rechts ist auch Holz.
	var wood_tile := _scaled(wood, size)
	for i in 4:
		var tile := wood_tile.duplicate() as Image
		var open_left := i == 2 or i == 3
		var open_right := i == 1 or i == 2
		if not open_left:
			_darken_rect(tile, Rect2i(0, 0, edge, size), 0.45)
		if not open_right:
			_darken_rect(tile, Rect2i(size - edge, 0, edge, size), 0.45)
		_put(atlas, tile, Vector2i(WOOD_FIRST_COL + i, WOOD_ROW), size, retro)
	return atlas


func _scaled(src: Image, size: int) -> Image:
	var img := src.duplicate() as Image
	img.convert(Image.FORMAT_RGBA8)
	img.resize(size, size, Image.INTERPOLATE_LANCZOS)
	return img


func _put(atlas: Image, tile: Image, cell: Vector2i, size: int, retro: bool) -> void:
	if retro:
		_quantize(tile)
	atlas.blit_rect(tile, Rect2i(0, 0, size, size), cell * size)


## Freie Seiten bekommen eine Kante: oben hell (Lauffläche), unten und seitlich dunkel.
func _shade_edges(tile: Image, mask: int, edge: int) -> void:
	var size := tile.get_width()
	var open_top := mask & 1 == 0
	var open_right := mask & 2 == 0
	var open_bottom := mask & 4 == 0
	var open_left := mask & 8 == 0
	if open_top:
		_lighten_rect(tile, Rect2i(0, 0, size, edge * 2), 0.25)
		tile.fill_rect(Rect2i(0, 0, size, maxi(1, edge / 2)), Color("0e0c12"))  # Umrisslinie
	if open_bottom:
		_darken_rect(tile, Rect2i(0, size - edge * 2, size, edge * 2), 0.4)
	if open_left:
		_darken_rect(tile, Rect2i(0, 0, edge, size), 0.35)
	if open_right:
		_darken_rect(tile, Rect2i(size - edge, 0, edge, size), 0.35)


func _lighten_rect(img: Image, r: Rect2i, amount: float) -> void:
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			img.set_pixel(x, y, img.get_pixel(x, y).lightened(amount))


func _darken_rect(img: Image, r: Rect2i, amount: float) -> void:
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			img.set_pixel(x, y, img.get_pixel(x, y).darkened(amount))


## Abdunkeln und leicht ins Blaue ziehen, damit der Hintergrund zurücktritt.
func _adjust(img: Image, brightness: float) -> void:
	for y in img.get_height():
		for x in img.get_width():
			var c := img.get_pixel(x, y)
			img.set_pixel(x, y, Color(c.r * brightness * 0.9, c.g * brightness * 0.95, c.b * brightness, 1.0))


func _quantize(img: Image) -> void:
	for y in img.get_height():
		for x in img.get_width():
			var c := img.get_pixel(x, y)
			var best: Color = PALETTE[0]
			var best_d := INF
			for p: Color in PALETTE:
				var d := (c.r - p.r) ** 2 + (c.g - p.g) ** 2 + (c.b - p.b) ** 2
				if d < best_d:
					best_d = d
					best = p
			img.set_pixel(x, y, best)


# --- TileSet -----------------------------------------------------------------

func _build_tileset() -> void:
	var ts := TileSet.new()
	ts.tile_size = Vector2i(TILE, TILE)
	ts.add_physics_layer()
	ts.set_physics_layer_collision_layer(0, 1)  # Ebene 1 = Welt
	ts.set_physics_layer_collision_mask(0, 0)
	ts.add_terrain_set()
	ts.set_terrain_set_mode(0, TileSet.TERRAIN_MODE_MATCH_SIDES)
	ts.add_terrain(0)
	ts.set_terrain_name(0, 0, "Stein")
	ts.set_terrain_color(0, 0, Color(0.6, 0.6, 0.7))
	ts.add_terrain(0)
	ts.set_terrain_name(0, 1, "Holz")
	ts.set_terrain_color(0, 1, Color(0.7, 0.45, 0.25))

	var src := TileSetAtlasSource.new()
	src.texture = load(DIR + "atlas_painted.png")
	src.texture_region_size = Vector2i(TILE, TILE)
	ts.add_source(src, 0)  # zuerst hinzufügen, sonst kennen die Kacheln Physik und Terrain nicht

	var h := TILE / 2.0
	var square := PackedVector2Array([Vector2(-h, -h), Vector2(h, -h), Vector2(h, h), Vector2(-h, h)])
	var sides := [
		TileSet.CELL_NEIGHBOR_TOP_SIDE, TileSet.CELL_NEIGHBOR_RIGHT_SIDE,
		TileSet.CELL_NEIGHBOR_BOTTOM_SIDE, TileSet.CELL_NEIGHBOR_LEFT_SIDE,
	]

	for mask in 16:
		var td := _create(src, Vector2i(mask % 4, mask / 4), square)
		td.terrain_set = 0
		td.terrain = 0
		for bit in 4:
			if mask & (1 << bit):
				td.set_terrain_peering_bit(sides[bit], 0)

	_create(src, BG_POS, PackedVector2Array())

	for i in 4:
		var td := _create(src, Vector2i(WOOD_FIRST_COL + i, WOOD_ROW), square)
		td.terrain_set = 0
		td.terrain = 1
		if i == 2 or i == 3:
			td.set_terrain_peering_bit(TileSet.CELL_NEIGHBOR_LEFT_SIDE, 1)
		if i == 1 or i == 2:
			td.set_terrain_peering_bit(TileSet.CELL_NEIGHBOR_RIGHT_SIDE, 1)

	var err := ResourceSaver.save(ts, DIR + "castle_tileset.tres")
	print("TileSet geschrieben: ", error_string(err))


func _create(src: TileSetAtlasSource, coords: Vector2i, collision: PackedVector2Array) -> TileData:
	src.create_tile(coords)
	var td := src.get_tile_data(coords, 0)
	if not collision.is_empty():
		td.add_collision_polygon(0)
		td.set_collision_polygon_points(0, 0, collision)
	return td
