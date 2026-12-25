class_name Ludo
## The rules of ludo for two. A token's step is -1 in the yard, 0 to 50 on the track, 51 to 55 in its own
## home column and 56 home. The second player starts half a lap further on.

const HOME := 56
const TRACK := 52
const SAFE := [0, 8, 13, 21, 26, 34, 39, 47]
## The track on the 15 by 15 board, from the first player's start square.
const CELLS: Array[Vector2i] = [
	Vector2i(1, 6), Vector2i(2, 6), Vector2i(3, 6), Vector2i(4, 6), Vector2i(5, 6), Vector2i(6, 5), Vector2i(6, 4), Vector2i(6, 3), Vector2i(6, 2), Vector2i(6, 1),
	Vector2i(6, 0), Vector2i(7, 0), Vector2i(8, 0), Vector2i(8, 1), Vector2i(8, 2), Vector2i(8, 3), Vector2i(8, 4), Vector2i(8, 5), Vector2i(9, 6), Vector2i(10, 6),
	Vector2i(11, 6), Vector2i(12, 6), Vector2i(13, 6), Vector2i(14, 6), Vector2i(14, 7), Vector2i(14, 8), Vector2i(13, 8), Vector2i(12, 8), Vector2i(11, 8), Vector2i(10, 8),
	Vector2i(9, 8), Vector2i(8, 9), Vector2i(8, 10), Vector2i(8, 11), Vector2i(8, 12), Vector2i(8, 13), Vector2i(8, 14), Vector2i(7, 14), Vector2i(6, 14), Vector2i(6, 13),
	Vector2i(6, 12), Vector2i(6, 11), Vector2i(6, 10), Vector2i(6, 9), Vector2i(5, 8), Vector2i(4, 8), Vector2i(3, 8), Vector2i(2, 8), Vector2i(1, 8), Vector2i(0, 8),
	Vector2i(0, 7), Vector2i(0, 6)]


static func square(side: int, step: int) -> int:
	return (side * 26 + step) % TRACK


## The board cell of a token outside the yard.
static func cell(side: int, step: int) -> Vector2i:
	if step <= 50:
		return CELLS[square(side, step)]
	if step == HOME:
		return Vector2i(6 if side == 0 else 8, 7)
	var in_ := step - 50
	return Vector2i(in_, 7) if side == 0 else Vector2i(14 - in_, 7)


## Which of the four tokens may move with this die.
static func movable(tokens: Array, side: int, die: int) -> Array[int]:
	var out: Array[int] = []
	for i in 4:
		var step: int = tokens[side][i]
		if step == -1 and die == 6 or step >= 0 and step + die <= HOME:
			out.append(i)
	return out


## Moves a token. Returns true when it sent one of the other player's tokens back.
static func move(tokens: Array, side: int, token: int, die: int) -> bool:
	var step: int = tokens[side][token]
	step = 0 if step == -1 else step + die
	tokens[side][token] = step
	if step > 50 or square(side, step) in SAFE:
		return false
	var caught := false
	var other := 1 - side
	for i in 4:
		var theirs: int = tokens[other][i]
		if theirs >= 0 and theirs <= 50 and square(other, theirs) == square(side, step):
			tokens[other][i] = -1
			caught = true
	return caught


static func won(tokens: Array, side: int) -> bool:
	return tokens[side].all(func(step: int) -> bool: return step == HOME)
