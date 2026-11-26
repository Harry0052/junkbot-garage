class_name Pal
extends RefCounted
## Junkbot Garage palette. The four blueprint tokens are METAL, YELLOW, CORAL
## and PAPER; everything else is derived to sit with them. Stats and medals
## also carry their own symbols and words, never colour alone.

const METAL := Color("4E565D")
const YELLOW := Color("F4B94F")
const CORAL := Color("ED7158")
const PAPER := Color("E9E7DC")

const INK := Color("2E3338")
const INK_SOFT := Color("6A7178")
const METAL_DEEP := Color("353B40")
const METAL_PALE := Color("B9BFC4")
const STEEL := Color("8C959C")
const YELLOW_DEEP := Color("D99A2B")
const YELLOW_PALE := Color("FBE6BC")
const CORAL_DEEP := Color("C9533C")
const CORAL_PALE := Color("F7C9BE")
const PAPER_DEEP := Color("D6D3C4")
const CARD := Color("C9A77C")      # cardboard
const CARD_DEEP := Color("A8875E")
const BLUEPRINT := Color("3F6FA3")
const BLUEPRINT_PALE := Color("D7E4F2")
const TEAL := Color("4FA89A")
const WHITE := Color("FFFFFF")
const SHADOW := Color("23282C")
const GOLD := Color("F2B33D")
const SILVER := Color("BFC6CC")
const BRONZE := Color("C98A55")

const MEDAL := {"gold": GOLD, "silver": SILVER, "bronze": BRONZE}


static func ui() -> Dictionary:
	return {
		"bg": PAPER,
		"surface": WHITE.lerp(PAPER, 0.4),
		"surface_alt": YELLOW_PALE,
		"primary": YELLOW,
		"on_primary": INK,
		"accent": CORAL,
		"on_accent": WHITE,
		"text": INK,
		"text_dim": INK_SOFT,
		"danger": CORAL_DEEP,
		"success": TEAL,
		"outline": Color(INK.r, INK.g, INK.b, 0.18),
	}
