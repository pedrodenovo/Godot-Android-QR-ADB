@tool
class_name QREncoder
extends RefCounted

const VERSION := 3
const SIZE := 29 # 17 + 4 * VERSION
const DATA_CODEWORDS := 55
const EC_CODEWORDS := 15
const FORMAT_L_MASK0 := 0x77C4 # ECC Level L (01) + Mask 0 (000) com BCH e XOR 0x5412


static func generate_texture(text: String, module_px: int = 8, quiet_zone: int = 4) -> ImageTexture:
	var bytes := text.to_utf8_buffer()
	assert(bytes.size() <= 53, "QREncoder (v3-L) supports up to 53 UTF-8 bytes.")

	var data_cw := _encode_data(bytes)
	var ec_cw := _compute_rs_ecc(data_cw, EC_CODEWORDS)

	var all_bits: Array[int] = []
	for b in data_cw:
		_push_bits(all_bits, b, 8)
	for b in ec_cw:
		_push_bits(all_bits, b, 8)

	# Matriz: -1 = vazio, 0 = branco, 1 = preto
	var grid: Array = []
	var is_func: Array = []
	for y in SIZE:
		var row: Array[int] = []
		var frow: Array[bool] = []
		row.resize(SIZE)
		frow.resize(SIZE)
		row.fill(0)
		frow.fill(false)
		grid.append(row)
		is_func.append(frow)

	_draw_function_patterns(grid, is_func)
	_place_data_bits(grid, is_func, all_bits)
	_apply_mask0(grid, is_func)
	_draw_format_bits(grid, FORMAT_L_MASK0)

	return _grid_to_texture(grid, module_px, quiet_zone)


static func _encode_data(bytes: PackedByteArray) -> PackedByteArray:
	var bits: Array[int] = []
	_push_bits(bits, 0b0100, 4)        # Byte mode
	_push_bits(bits, bytes.size(), 8)  # Character count
	for b in bytes:
		_push_bits(bits, b, 8)

	# Terminator (até 4 zeros)
	var max_bits := DATA_CODEWORDS * 8
	for _i in mini(4, max_bits - bits.size()):
		bits.append(0)

	# Alinha para múltiplo de 8
	while bits.size() % 8 != 0:
		bits.append(0)

	var out := PackedByteArray()
	for i in range(0, bits.size(), 8):
		var val := 0
		for j in 8:
			val = (val << 1) | bits[i + j]
		out.append(val)

	# Pad codewords alternando 0xEC e 0x11
	var pad_toggle := true
	while out.size() < DATA_CODEWORDS:
		out.append(0xEC if pad_toggle else 0x11)
		pad_toggle = not pad_toggle

	return out


static func _push_bits(bits: Array[int], value: int, count: int) -> void:
	for i in range(count - 1, -1, -1):
		bits.append((value >> i) & 1)


static func _gf_mul(a: int, b: int) -> int:
	var res := 0
	for _i in 8:
		if b & 1:
			res ^= a
		var hi := a & 0x80
		a = (a << 1) & 0xFF
		if hi:
			a ^= 0x1D # Polinômio primitivo 0x11D
		b >>= 1
	return res


static func _compute_rs_ecc(data: PackedByteArray, ec_count: int) -> PackedByteArray:
	# Polinômio gerador em GF(256)
	var gen: Array[int] = [1]
	var root := 1
	for _i in ec_count:
		var next_gen: Array[int] = []
		next_gen.resize(gen.size() + 1)
		next_gen.fill(0)
		for j in gen.size():
			next_gen[j] ^= gen[j]
			next_gen[j + 1] ^= _gf_mul(gen[j], root)
		gen = next_gen
		root = _gf_mul(root, 2)

	var rem: Array[int] = []
	rem.resize(ec_count)
	rem.fill(0)

	for b in data:
		var factor := b ^ rem[0]
		rem.remove_at(0)
		rem.append(0)
		for j in ec_count:
			rem[j] ^= _gf_mul(gen[j + 1], factor)

	var out := PackedByteArray()
	for r in rem:
		out.append(r)
	return out


static func _set_func(grid: Array, is_func: Array, x: int, y: int, val: int) -> void:
	if x >= 0 and x < SIZE and y >= 0 and y < SIZE:
		grid[y][x] = val
		is_func[y][x] = true


static func _draw_finder(grid: Array, is_func: Array, ox: int, oy: int) -> void:
	for dy in range(-1, 8):
		for dx in range(-1, 8):
			var dark := false
			if dx >= 0 and dx <= 6 and dy >= 0 and dy <= 6:
				var border := (dx == 0 or dx == 6 or dy == 0 or dy == 6)
				var center := (dx >= 2 and dx <= 4 and dy >= 2 and dy <= 4)
				dark = border or center
			_set_func(grid, is_func, ox + dx, oy + dy, 1 if dark else 0)


static func _draw_alignment(grid: Array, is_func: Array, cx: int, cy: int) -> void:
	for dy in range(-2, 3):
		for dx in range(-2, 3):
			var d := maxi(absi(dx), absi(dy))
			_set_func(grid, is_func, cx + dx, cy + dy, 1 if (d == 0 or d == 2) else 0)


static func _draw_function_patterns(grid: Array, is_func: Array) -> void:
	# 3 Finder patterns + separadores
	_draw_finder(grid, is_func, 0, 0)
	_draw_finder(grid, is_func, SIZE - 7, 0)
	_draw_finder(grid, is_func, 0, SIZE - 7)

	# Alignment pattern (Version 3: centro em 22, 22)
	_draw_alignment(grid, is_func, 22, 22)

	# Timing patterns
	for i in range(8, SIZE - 8):
		var v := 1 if (i % 2 == 0) else 0
		_set_func(grid, is_func, i, 6, v)
		_set_func(grid, is_func, 6, i, v)

	# Dark module fixo
	_set_func(grid, is_func, 8, 4 * VERSION + 9, 1)

	# Reserva áreas de Format Info
	for i in 9:
		if not is_func[8][i]:
			_set_func(grid, is_func, i, 8, 0)
		if not is_func[i][8]:
			_set_func(grid, is_func, 8, i, 0)
	for i in 8:
		_set_func(grid, is_func, SIZE - 1 - i, 8, 0)
	for i in 7:
		_set_func(grid, is_func, 8, SIZE - 1 - i, 0)


static func _place_data_bits(grid: Array, is_func: Array, bits: Array[int]) -> void:
	var bit_idx := 0
	var upward := true
	var col := SIZE - 1

	while col > 0:
		if col == 6:
			col -= 1 # Pula coluna do timing pattern
		for i in SIZE:
			var row := (SIZE - 1 - i) if upward else i
			for dx in 2:
				var x := col - dx
				if not is_func[row][x]:
					grid[row][x] = bits[bit_idx] if bit_idx < bits.size() else 0
					bit_idx += 1
		upward = not upward
		col -= 2


static func _apply_mask0(grid: Array, is_func: Array) -> void:
	for y in SIZE:
		for x in SIZE:
			if not is_func[y][x] and ((x + y) % 2 == 0):
				grid[y][x] ^= 1


static func _draw_format_bits(grid: Array, fmt: int) -> void:
	# Cópia 1 (ao redor do finder superior esquerdo)
	var coords1: Array[Vector2i] = [
		Vector2i(0, 8), Vector2i(1, 8), Vector2i(2, 8), Vector2i(3, 8),
		Vector2i(4, 8), Vector2i(5, 8), Vector2i(7, 8), Vector2i(8, 8),
		Vector2i(8, 7), Vector2i(8, 5), Vector2i(8, 4), Vector2i(8, 3),
		Vector2i(8, 2), Vector2i(8, 1), Vector2i(8, 0)
	]
	# Cópia 2 (inferior esquerdo + superior direito)
	var coords2: Array[Vector2i] = [
		Vector2i(8, SIZE - 1), Vector2i(8, SIZE - 2), Vector2i(8, SIZE - 3),
		Vector2i(8, SIZE - 4), Vector2i(8, SIZE - 5), Vector2i(8, SIZE - 6),
		Vector2i(8, SIZE - 7), Vector2i(SIZE - 8, 8), Vector2i(SIZE - 7, 8),
		Vector2i(SIZE - 6, 8), Vector2i(SIZE - 5, 8), Vector2i(SIZE - 4, 8),
		Vector2i(SIZE - 3, 8), Vector2i(SIZE - 2, 8), Vector2i(SIZE - 1, 8)
	]

	for i in 15:
		var bit := (fmt >> (14 - i)) & 1
		var c1 := coords1[i]
		var c2 := coords2[i]
		grid[c1.y][c1.x] = bit
		grid[c2.y][c2.x] = bit


static func _grid_to_texture(grid: Array, module_px: int, quiet_zone: int) -> ImageTexture:
	var total := SIZE + quiet_zone * 2
	var img_size := total * module_px
	var img := Image.create(img_size, img_size, false, Image.FORMAT_RGB8)
	img.fill(Color.WHITE)

	for y in SIZE:
		for x in SIZE:
			if grid[y][x] == 1:
				var rect := Rect2i(
					(x + quiet_zone) * module_px,
					(y + quiet_zone) * module_px,
					module_px,
					module_px
				)
				img.fill_rect(rect, Color.BLACK)

	return ImageTexture.create_from_image(img)
