extends RefCounted
# Home-made 7x7 arcade letters. Each letter is 7 rows, one byte a row, left-most dot in the top bit.

const DOTS := {
	"A": "386cc6c6fec6c6", "B": "fcc6c6fcc6c6fc", "C": "3c66c0c0c0663c", "D": "f8ccc6c6c6ccf8", "E": "fec0c0fcc0c0fe",
	"F": "fec0c0fcc0c0c0", "G": "3e60c0cec6663e", "H": "c6c6c6fec6c6c6", "I": "7e18181818187e", "J": "06060606c6c67c",
	"K": "c6ccd8f0f8dcce", "L": "c0c0c0c0c0c0fe", "M": "c6eefefed6c6c6", "N": "c6e6f6fedecec6", "O": "7cc6c6c6c6c67c",
	"P": "fcc6c6c6fcc0c0", "Q": "7cc6c6c6decc7a", "R": "fcc6c6cef8dcce", "S": "78ccc07c06c67c", "T": "7e181818181818",
	"U": "c6c6c6c6c6c67c", "V": "c6c6c6ee7c3810", "W": "c6c6d6fefeeec6", "X": "c6ee7c387ceec6", "Y": "6666663c181818",
	"Z": "fe0e1c3870e0fe", "0": "384cc6c6c66438", "1": "1838181818187e", "2": "7cc60e3c78e0fe", "3": "7e0c183c06c67c",
	"4": "1c3c6cccfe0c0c", "5": "fcc0fc0606c67c", "6": "3c60c0fcc6c67c", "7": "fec60c18303030", "8": "7cc6c67cc6c67c",
	"9": "7cc6c67e060c78", "!": "18181818180018", "?": "7cc60e1c180018", ".": "00000000001818", ",": "00000000181830",
	":": "00181800181800", "-": "0000007e000000", "+": "0018187e181800", "=": "00007e007e0000", "/": "060c183060c080",
	"%": "62660c18306646", "'": "18183000000000",
}

var sheet: ImageTexture
var _at := {}

func _init() -> void:
	var img := Image.create_empty(DOTS.size() * 8, 8, false, Image.FORMAT_RGBA8)
	img.fill(Color(1, 1, 1, 0))
	var i := 0
	for ch in DOTS:
		_at[ch] = i
		for row in 7:
			var bits := (DOTS[ch] as String).substr(row * 2, 2).hex_to_int()
			for c in 8:
				if bits & (0x80 >> c):
					img.set_pixel(i * 8 + c, row, Color.WHITE)
		i += 1
	sheet = ImageTexture.create_from_image(img)

# The largest dot size, in half steps, that fits `text` into `w`.
static func fit(text: String, size: int, w: float) -> float:
	var px := maxf(1.5, snappedf(float(size) * 0.1, 0.5))
	while w > 0.0 and px > 1.0 and float(text.length()) * 8.0 * px - px > w:
		px -= 0.5
	return px

func put(on: CanvasItem, at: Vector2, text: String, px: float, col: Color) -> void:
	for i in text.length():
		var slot: int = _at.get(text[i], -1)
		if slot >= 0:
			on.draw_texture_rect_region(sheet, Rect2(at.x + float(i) * 8.0 * px, at.y, 8.0 * px, 7.0 * px), Rect2(slot * 8, 0, 8, 7), col)

# One colour a row, for the sunset logo.
func put_striped(on: CanvasItem, at: Vector2, text: String, px: float, cols: Array[Color]) -> void:
	for i in text.length():
		var slot: int = _at.get(text[i], -1)
		if slot >= 0:
			for row in 7:
				on.draw_texture_rect_region(sheet, Rect2(at.x + float(i) * 8.0 * px, at.y + float(row) * px, 8.0 * px, px), Rect2(slot * 8, row, 8, 1), cols[row % cols.size()])
