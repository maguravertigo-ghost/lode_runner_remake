## Weapons of the metroidvania mode.
##
## The disintegrator is the kit the hero starts with: it digs the brick under
## the cell in front of him. Every other gun has to be found in a room as a
## pickup and kept by saving at a save point. A gun changes what a shot does
## and the hero's frames: with anything but the disintegrator in his hands his
## poses come from the *_gun set (idle_gun, walk_floor_gun, shoot_gun...).
##
##   freeze_gun    bullet, freezes a guard in place for a few seconds
##   magnetic_gun  beam, pulls a concrete block one cell towards the hero
##   pushing_gun   beam, pushes a concrete block one cell away
##   door_gun      bullet, breaks a brick in a wall open - a way through
##
## A bullet is an 8x8 square flying one pixel per frame. A beam is held: it
## stops on the first block of its line and works that block while the button
## stays down.
class_name Weapons_class
extends RefCounted

const DISINTEGRATOR:String = "disintegrator"
const FREEZE:String = "freeze_gun"
const MAGNETIC:String = "magnetic_gun"
const PUSHING:String = "pushing_gun"
const DOOR:String = "door_gun"

const ALL:Array[String] = [DISINTEGRATOR, FREEZE, MAGNETIC, PUSHING, DOOR]
# What can lie in a room as a pickup; the disintegrator is the start kit.
const PICKABLE:Array[String] = [FREEZE, MAGNETIC, PUSHING, DOOR]

const NAMES:Dictionary = {
	DISINTEGRATOR: "DISINTEGRATOR",
	FREEZE: "FREEZE GUN",
	MAGNETIC: "MAGNETIC GUN",
	PUSHING: "PUSHING GUN",
	DOOR: "DOOR GUN",
}

const COLOURS:Dictionary = {
	DISINTEGRATOR: Color(0.95, 0.85, 0.35),
	FREEZE: Color(0.55, 0.85, 1.0),
	MAGNETIC: Color(0.45, 1.0, 0.55),
	PUSHING: Color(1.0, 0.60, 0.25),
	DOOR: Color(0.85, 0.55, 1.0),
}

# What the pickup window tells about each gun, in plain lowercase words.
const DESCRIPTIONS:Dictionary = {
	DISINTEGRATOR: "the gun you start with. digs the brick under the cell in front of you.",
	FREEZE: "a bullet turns a guard into a ghost for a few seconds. walk through him while he blinks - the way through a corridor that has none. one charge, then a long recharge.",
	MAGNETIC: "hold the shot button: the beam drags a special block towards you, one cell at a time. the block drops into the gap and becomes a bridge.",
	PUSHING: "hold the shot button: the beam pushes a special block away from you, one cell at a time.",
	DOOR: "a bullet dissolves a special block and breaks a brick wall open - a way through.",
}

## How long a guard stays frozen in place, in seconds.
const FREEZE_SECONDS:float = 3.0

static func describe(weapon:String) -> String:
	return str(DESCRIPTIONS.get(weapon, DESCRIPTIONS[DISINTEGRATOR]))

static func name_of(weapon:String) -> String:
	return str(NAMES.get(weapon, NAMES[DISINTEGRATOR]))

static func colour_of(weapon:String) -> Color:
	return COLOURS.get(weapon, COLOURS[DISINTEGRATOR])

static func is_known(weapon:String) -> bool:
	return ALL.has(weapon)

# A beam gun works while its button is held; the rest fire a bullet.
static func is_ray(weapon:String) -> bool:
	return weapon == MAGNETIC or weapon == PUSHING

# The frames of the hero: a gun in the hands means the *_gun set.
static func changes_frames(weapon:String) -> bool:
	return weapon != "" and weapon != DISINTEGRATOR
