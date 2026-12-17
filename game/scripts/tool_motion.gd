extends RefCounted
## build-7n: the farmer's own motion for each tool (hand-held tools B). One table drives both
## farmers: the chibi turns its pivots (chibi.gd), the classic farmer turns his bones
## (tool_pose_mod.gd). Each motion is a few keyframes; `impact` is the moment (0..1 of `dur`)
## the tool lands, when the tile changes, the sound plays and the dust/splash flies.
##
## Channels (radians unless noted; 0 = the plain pose):
##   ar, al   right / left arm swung forward (negative = raised forward and up)
##   ars, als right / left arm swung sideways
##   lean     body leans forward (+) or back (-)
##   twist    body turns about its own up axis
##   crouch   body sinks (chibi only; model units)
##   head     head nods down (+)
##   wrist    the tool tips top-forward in the hand (+): the can pours, the axe head comes down;
##            the hoe and shovel hang head-down, so for them (-) swings the blade forward

const CHANNELS := ["ar", "al", "ars", "als", "lean", "twist", "crouch", "head", "wrist"]

const MOTIONS := {
	# Raise the hoe over the head, then chop it into the soil.
	"hoe": {"dur": 0.55, "impact": 0.55, "keys": [
		[0.0, {}],
		[0.4, {"ar": -2.7, "al": -2.4, "lean": -0.12, "head": -0.1, "wrist": 0.5}],
		[0.55, {"ar": -1.05, "al": -0.95, "lean": 0.3, "crouch": 0.06, "head": 0.18, "wrist": -0.35}],
		[0.75, {"ar": -1.0, "al": -0.9, "lean": 0.26, "crouch": 0.05, "head": 0.15, "wrist": -0.3}],
		[1.0, {}]]},
	# Hold the can out and tip it: the water runs while it's tipped.
	"can": {"dur": 0.7, "impact": 0.5, "keys": [
		[0.0, {}],
		[0.28, {"ar": -1.05, "lean": 0.1, "head": 0.15}],
		[0.45, {"ar": -0.95, "lean": 0.12, "head": 0.2, "wrist": 1.0}],
		[0.75, {"ar": -0.95, "lean": 0.12, "head": 0.2, "wrist": 1.05}],
		[1.0, {}]]},
	# Wind the hand across, then fling the seed out.
	"seeds": {"dur": 0.5, "impact": 0.55, "keys": [
		[0.0, {}],
		[0.3, {"ar": -0.8, "ars": 0.7, "twist": 0.2, "lean": 0.05}],
		[0.55, {"ar": -1.4, "ars": -0.55, "twist": -0.2, "lean": 0.12, "head": 0.1, "wrist": 0.6}],
		[1.0, {}]]},
	# Bend down, take hold, pull it up.
	"harvest": {"dur": 0.5, "impact": 0.5, "keys": [
		[0.0, {}],
		[0.35, {"ar": -0.7, "al": -0.7, "lean": 0.42, "crouch": 0.12, "head": 0.25}],
		[0.5, {"ar": -0.75, "al": -0.75, "lean": 0.4, "crouch": 0.12, "head": 0.25}],
		[0.75, {"ar": -1.6, "al": -1.4, "lean": 0.05, "head": -0.05}],
		[1.0, {}]]},
	# A low sweep across the plants.
	"sickle": {"dur": 0.45, "impact": 0.55, "keys": [
		[0.0, {}],
		[0.3, {"ar": -1.0, "ars": 0.9, "twist": 0.3, "lean": 0.3, "crouch": 0.08, "head": 0.15}],
		[0.55, {"ar": -0.9, "ars": -0.8, "twist": -0.3, "lean": 0.32, "crouch": 0.08, "head": 0.18}],
		[1.0, {}]]},
	# A wide two-handed sweep, the whole body turning with it.
	"scythe": {"dur": 0.65, "impact": 0.55, "keys": [
		[0.0, {}],
		[0.35, {"ar": -0.8, "al": -0.6, "ars": 0.6, "als": 0.6, "twist": 0.7, "lean": 0.15}],
		[0.6, {"ar": -0.8, "al": -0.6, "ars": -0.6, "als": -0.6, "twist": -0.7, "lean": 0.2}],
		[1.0, {}]]},
	# Drive the blade in, then lever the earth up.
	"shovel": {"dur": 0.6, "impact": 0.45, "keys": [
		[0.0, {}],
		[0.25, {"ar": -1.2, "al": -1.0, "lean": -0.05}],
		[0.45, {"ar": -0.75, "al": -0.65, "lean": 0.35, "crouch": 0.08, "head": 0.15, "wrist": -0.2}],
		[0.72, {"ar": -1.3, "al": -1.1, "lean": 0.0, "wrist": -0.6}],
		[1.0, {}]]},
	# Up over the shoulder, down on the trunk.
	"axe": {"dur": 0.6, "impact": 0.6, "keys": [
		[0.0, {}],
		[0.4, {"ar": -2.9, "al": -2.8, "lean": -0.15, "twist": 0.2, "head": -0.1, "wrist": -0.4}],
		[0.6, {"ar": -1.25, "al": -1.2, "lean": 0.3, "twist": -0.1, "head": 0.15, "wrist": 1.3}],
		[0.75, {"ar": -1.2, "al": -1.15, "lean": 0.28, "head": 0.15, "wrist": 1.25}],
		[1.0, {}]]},
	# Like the axe, but it lands low, on the rock.
	"pickaxe": {"dur": 0.6, "impact": 0.6, "keys": [
		[0.0, {}],
		[0.4, {"ar": -3.0, "al": -2.8, "lean": -0.18, "head": -0.1, "wrist": -0.4}],
		[0.6, {"ar": -1.0, "al": -1.0, "lean": 0.36, "crouch": 0.05, "head": 0.2, "wrist": 1.5}],
		[0.75, {"ar": -0.95, "al": -0.95, "lean": 0.32, "crouch": 0.04, "head": 0.2, "wrist": 1.45}],
		[1.0, {}]]},
	# Building: quick hammer blows (the old swing).
	"hammer": {"dur": 0.4, "impact": 0.6, "keys": [
		[0.0, {}],
		[0.35, {"ar": -2.3, "al": -1.4, "head": -0.05}],
		[0.6, {"ar": 0.35, "al": 0.2, "lean": 0.18, "head": 0.12}],
		[1.0, {}]]},
	# Chores: reach out to the animal, feeder, trough, eggs; eat a meal.
	"reach": {"dur": 0.45, "impact": 0.45, "keys": [
		[0.0, {}],
		[0.4, {"ar": -1.2, "al": -1.0, "lean": 0.15, "head": 0.15}],
		[0.6, {"ar": -1.2, "al": -1.0, "lean": 0.15, "head": 0.15}],
		[1.0, {}]]},
}

## The motion a held tool uses when it isn't said (meals, chores: "reach").
const FOR_HELD := {"hoe": "hoe", "can": "can", "seeds": "seeds", "sickle": "sickle", "scythe": "scythe",
	"shovel": "shovel", "axe": "axe", "pickaxe": "pickaxe"}


static func has(id: String) -> bool:
	return MOTIONS.has(id)


static func duration(id: String) -> float:
	return float(MOTIONS.get(id, MOTIONS.reach).dur)


## Seconds from the start of the motion until the tool lands.
static func impact_time(id: String) -> float:
	var m: Dictionary = MOTIONS.get(id, MOTIONS.reach)
	return float(m.dur) * float(m.impact)


## The pose at k (0 -> 1 through the motion): every channel, smoothly between keyframes.
static func sample(id: String, k: float) -> Dictionary:
	var out := {}
	for c in CHANNELS:
		out[c] = 0.0
	var keys: Array = MOTIONS.get(id, MOTIONS.reach).keys
	k = clampf(k, 0.0, 1.0)
	for i in range(keys.size() - 1):
		var a: Array = keys[i]
		var b: Array = keys[i + 1]
		if k > float(b[0]) and i < keys.size() - 2:
			continue
		var span := maxf(0.0001, float(b[0]) - float(a[0]))
		var f := smoothstep(0.0, 1.0, clampf((k - float(a[0])) / span, 0.0, 1.0))
		var pa: Dictionary = a[1]
		var pb: Dictionary = b[1]
		for c in CHANNELS:
			out[c] = lerpf(float(pa.get(c, 0.0)), float(pb.get(c, 0.0)), f)
		break
	return out
