@warning_ignore_start("integer_division")
extends SceneTree
## Builds the tile edge atlases and the TileSets of every room theme (assets/tiles/themes.json,
## read through scripts/themes.gd): one atlas per edge style, one TileSet per theme, look and tone.
##
##   godot --headless --path . -s tools/build_tiles.gd               -> assets/tiles/atlas_<edges>.png
##   godot --headless --path . --import                              -> Godot imports the new PNGs
##   godot --headless --path . -s tools/build_tiles.gd -- --tileset  -> tilesets/<theme>_<look>_<tone>.tres
##
## An atlas holds only the SHAPE of every tile: its outline, rim light, dark joint and inner
## shading band. Edge styles: "rough" (castle stone, irregular) and "straight" (school, almost
## straight cuts); both atlases have the same layout and the same wood tiles, so a room keeps its
## tiles when its theme changes. The surface itself (stone, wood, background, floor) is NOT baked
## in: assets/tiles/tile_fill.gdshader lays the large seamless texture of the look over the tiles
## in world coordinates. That way neighbouring tiles always fit together and
## the texture only repeats every 20 x 14 tiles. The look follows tools/art/preview_edges.py.
##
## Atlas layout (32 px tiles):
##   rows 0..3: stone. column = terrain mask (top*1 + right*2 + bottom*4 + left*8, a bit is set
##              when that side borders stone too), row = variant (other outline profiles)
##   row 4:     wood. column = type * VARIANTS + variant, type 0 = single, 1 = left end
##              (connects right), 2 = middle, 3 = right end (connects left)
##   row 5:     column 0 = background (no shape, plain surface)
## Pixel encoding: R = brightness factor / 2 (0.5 = unchanged), G = extra light added,
## A = coverage (outside the outline the background shows through). The collision is always
## the full square; only the look is irregular.

const TILE := 32
const DIR := "res://assets/tiles/"
const SHADER := "res://assets/tiles/tile_fill.gdshader"
const VARIANTS := 4
const ATLAS_SIZE := Vector2i(16, 6)
const WOOD_ROW := 4
const BG_POS := Vector2i(0, 5)
const SEED := 5

## Outline: depth = BASE + AMP * profile^1.3 px into the tile (profile 0..1).
## Stone per edge style: [AMP_TOP (walking surfaces stay calm), AMP (sides and bottom)].
const STONE_BASE := 1.0
const STONE_AMPS := {"rough": [3.0, 5.5], "straight": [0.4, 0.8]}
const WOOD_BASE := 1.0
const WOOD_AMP_TOP := 1.0    # planks are straighter
const WOOD_AMP := 2.0
## Shading (light from top left), as in tools/art/edge_render.py.
const LIGHT := 0.30          # brightness change at lit/shaded edges
const LIGHT_ADD := 12.0 / 255.0
const LIGHT_WIDTH := 2.0     # px
const AO := 0.22             # darker band inside the outline
const AO_WIDTH := 5.0        # px
const JOINT := 0.55          # dark joint right at the outline
const JOINT_WIDTH := 1.3     # px
const PROFILES := 6          # outline profiles per side kind
## Background surface: about 25 % darker and a touch cooler than the texture, so Arnold's
## dark trousers stand out (the texture files stay as they are). Color.WHITE = unchanged.
const BG_TINT := Color(0.70, 0.74, 0.84)
## The floor surface (cobblestones, linoleum ...) is alternative tile Themes.FLOOR_ALT of every
## stone tile (same shape, other surface, no terrain, so the terrain painter never picks it;
## tools/room_builder.gd swaps it in afterwards).
const Themes := preload("res://scripts/themes.gd")


func _initialize() -> void:
	if "--tileset" in OS.get_cmdline_user_args():
		_build_tilesets()
	else:
		for edges in STONE_AMPS:
			_build_atlas(edges).save_png(DIR + "atlas_%s.png" % edges)
			print("Atlas written: atlas_%s.png" % edges)
		print("Now run `godot --headless --path . --import`, then `-- --tileset`")
	quit()


# --- Outline profiles --------------------------------------------------------

## A periodic outline profile over one tile edge (32 values, 0..1). All profiles start and end
## near the same value, so any two tiles fit together at their border.
func _profile(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var amps: Array[float] = []
	for k in 5:
		amps.append(rng.randf_range(-1.0, 1.0) / (k + 1))
	var out := PackedFloat32Array()
	for x in TILE:
		var v := 0.4
		for k in 5:
			v += 0.45 * amps[k] * sin(PI * (k + 1) * (x + 0.5) / TILE)
		out.append(clampf(v, 0.0, 1.0))
	return out


func _depths(profile: PackedFloat32Array, base: float, amp: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for v in profile:
		out.append(base + amp * pow(v, 1.3))
	return out


# --- Atlas -------------------------------------------------------------------

func _build_atlas(edges: String) -> Image:
	var amp_top: float = STONE_AMPS[edges][0]
	var amp: float = STONE_AMPS[edges][1]
	var atlas := Image.create_empty(ATLAS_SIZE.x * TILE, ATLAS_SIZE.y * TILE, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED
	var pool := []  # outline profiles
	for i in PROFILES:
		pool.append(_profile(rng))
	var pick := func() -> PackedFloat32Array: return pool[rng.randi() % PROFILES]

	for variant in VARIANTS:
		for mask in 16:
			var sides := {}
			if mask & 1 == 0:
				sides["top"] = _depths(pick.call(), STONE_BASE, amp_top)
			if mask & 2 == 0:
				sides["right"] = _depths(pick.call(), STONE_BASE, amp)
			if mask & 4 == 0:
				sides["bottom"] = _depths(pick.call(), STONE_BASE, amp)
			if mask & 8 == 0:
				sides["left"] = _depths(pick.call(), STONE_BASE, amp)
			_put(atlas, _shape_tile(sides), Vector2i(mask, variant))
		for type in 4:
			var sides := {
				"top": _depths(pick.call(), WOOD_BASE, WOOD_AMP_TOP),
				"bottom": _depths(pick.call(), WOOD_BASE, WOOD_AMP),
			}
			if type == 0 or type == 1:
				sides["left"] = _depths(pick.call(), WOOD_BASE, WOOD_AMP)
			if type == 0 or type == 3:
				sides["right"] = _depths(pick.call(), WOOD_BASE, WOOD_AMP)
			_put(atlas, _shape_tile(sides), Vector2i(type * VARIANTS + variant, WOOD_ROW))
	_put(atlas, _shape_tile({}), BG_POS)
	return atlas


## One tile's shape. sides: "top"/"right"/"bottom"/"left" -> outline depth per pixel along
## that edge (only the sides that border air).
func _shape_tile(sides: Dictionary) -> Image:
	var img := Image.create_empty(TILE, TILE, false, Image.FORMAT_RGBA8)
	# light direction per side: top lit most, left a bit, bottom/right in shadow
	var light_sign := {"top": 1.0, "left": 0.5, "bottom": -1.0, "right": -0.5}
	for y in TILE:
		for x in TILE:
			var px := x + 0.5
			var py := y + 0.5
			var edge := INF   # distance to the nearest outline
			var light := 0.0
			for side in sides:
				var depth: PackedFloat32Array = sides[side]
				var d: float
				match side:
					"top":
						d = py - depth[x]
					"bottom":
						d = TILE - py - depth[x]
					"left":
						d = px - depth[y]
					_:
						d = TILE - px - depth[y]
				edge = minf(edge, d)
				light += light_sign[side] * clampf(1.0 - d / LIGHT_WIDTH, 0.0, 1.0)
			light = clampf(light, -1.0, 1.0)
			var alpha := clampf(edge + 0.5, 0.0, 1.0)
			var inner := clampf(1.0 - edge / AO_WIDTH, 0.0, 1.0)
			var joint := clampf(1.0 - edge / JOINT_WIDTH, 0.0, 1.0)
			var shade := (1.0 + LIGHT * light) * (1.0 - AO * inner) * (1.0 - JOINT * joint)
			img.set_pixel(x, y, Color(shade / 2.0, LIGHT_ADD * maxf(light, 0.0), 0.0, alpha))
	return img


func _put(atlas: Image, tile: Image, cell: Vector2i) -> void:
	atlas.blit_rect(tile, Rect2i(0, 0, TILE, TILE), cell * TILE)


# --- TileSets ----------------------------------------------------------------

func _build_tilesets() -> void:
	var shader: Shader = load(SHADER)
	if shader == null:
		push_error("the shader is not imported yet: run `godot --headless --path . --import` first")
		return
	DirAccess.make_dir_recursive_absolute(DIR + "tilesets")
	for theme in Themes.theme_ids():
		var atlas: Texture2D = load(DIR + "atlas_%s.png" % Themes.edges(theme))
		if atlas == null:
			push_error("atlas_%s.png is not imported yet: run `godot --headless --path . --import` first" % Themes.edges(theme))
			return
		for look in Themes.looks(theme):
			for tone in Themes.tones(theme, look):
				var materials := {}
				for layer in Themes.LAYERS + [Themes.FLOOR]:
					var path := Themes.texture_path(theme, look, tone, layer)
					if path == "":
						continue   # only the floor is optional
					var fill: Texture2D = load(path)
					if fill == null:
						push_error("missing texture %s (not imported?)" % path)
						return
					var mat := ShaderMaterial.new()
					mat.shader = shader
					mat.set_shader_parameter("fill", fill)
					if layer == "background" and tone != "outdoor":
						mat.set_shader_parameter("tint", BG_TINT)
					materials[layer] = mat
				var out := Themes.tileset_path(theme, look, tone)
				var err := ResourceSaver.save(_tileset(atlas, materials), out)
				print("TileSet written: %s (%s)" % [out.get_file(), error_string(err)])


func _tileset(atlas: Texture2D, materials: Dictionary) -> TileSet:
	var ts := TileSet.new()
	ts.tile_size = Vector2i(TILE, TILE)
	ts.add_physics_layer()
	ts.set_physics_layer_collision_layer(0, 1)  # layer 1 = world
	ts.set_physics_layer_collision_mask(0, 0)
	ts.add_terrain_set()
	ts.set_terrain_set_mode(0, TileSet.TERRAIN_MODE_MATCH_SIDES)
	ts.add_terrain(0)
	ts.set_terrain_name(0, 0, "Stone")
	ts.set_terrain_color(0, 0, Color(0.6, 0.6, 0.7))
	ts.add_terrain(0)
	ts.set_terrain_name(0, 1, "Wood")
	ts.set_terrain_color(0, 1, Color(0.7, 0.45, 0.25))

	var src := TileSetAtlasSource.new()
	src.texture = atlas
	src.texture_region_size = Vector2i(TILE, TILE)
	ts.add_source(src, 0)  # add first, otherwise the tiles don't know about physics and terrains

	var h := TILE / 2.0
	var square := PackedVector2Array([Vector2(-h, -h), Vector2(h, -h), Vector2(h, h), Vector2(-h, h)])
	var sides := [
		TileSet.CELL_NEIGHBOR_TOP_SIDE, TileSet.CELL_NEIGHBOR_RIGHT_SIDE,
		TileSet.CELL_NEIGHBOR_BOTTOM_SIDE, TileSet.CELL_NEIGHBOR_LEFT_SIDE,
	]
	for variant in VARIANTS:
		for mask in 16:
			# Several tiles with the same terrain bits: set_cells_terrain_connect picks one at random.
			var td := _create(src, Vector2i(mask, variant), square, materials["stone"])
			td.terrain_set = 0
			td.terrain = 0
			for bit in 4:
				if mask & (1 << bit):
					td.set_terrain_peering_bit(sides[bit], 0)
			if materials.has(Themes.FLOOR):
				var alt := src.create_alternative_tile(Vector2i(mask, variant), Themes.FLOOR_ALT)
				var floor_data := src.get_tile_data(Vector2i(mask, variant), alt)
				floor_data.material = materials[Themes.FLOOR]
				floor_data.add_collision_polygon(0)
				floor_data.set_collision_polygon_points(0, 0, square)
		for type in 4:
			var td := _create(src, Vector2i(type * VARIANTS + variant, WOOD_ROW), square, materials["wood"])
			td.terrain_set = 0
			td.terrain = 1
			if type == 2 or type == 3:
				td.set_terrain_peering_bit(TileSet.CELL_NEIGHBOR_LEFT_SIDE, 1)
			if type == 1 or type == 2:
				td.set_terrain_peering_bit(TileSet.CELL_NEIGHBOR_RIGHT_SIDE, 1)
	_create(src, BG_POS, PackedVector2Array(), materials["background"])
	return ts


func _create(src: TileSetAtlasSource, coords: Vector2i, collision: PackedVector2Array, mat: Material) -> TileData:
	src.create_tile(coords)
	var td := src.get_tile_data(coords, 0)
	td.material = mat
	if not collision.is_empty():
		td.add_collision_polygon(0)
		td.set_collision_polygon_points(0, 0, collision)
	return td
