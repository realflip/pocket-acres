extends Node3D
## Hana, the neighbour. Visits the farm by the pen gate from 9 AM to 5 PM.

const MODEL := "res://assets/characters/Casual_w.gltf"
const SPOT := Vector3(0.45, 0.0, 3.75)
const STAND := Vector3(0.75, 0.0, 3.05) # where the farmer stands to talk
const VISIT_FROM := 9 * 60
const VISIT_TO := 17 * 60
const TALK_RANGE := 1.7 # she waits outside the gate: talk to her over the fence

var model: Node3D
var anim: AnimationPlayer
var _body: StaticBody3D
var _waving := 0.0


## Where she stands; blank-canvas farms move it next to the truck stop.
var spot := SPOT
## Where you stand to talk to her (inside the fence, when she waits outside it); INF: by her.
var talk_spot := Vector3.INF


func _ready() -> void:
	position = spot
	_build_model()
	Game.look_changed.connect(_build_model)
	_body = StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.2
	cap.height = 1.0
	shape.shape = cap
	shape.position.y = 0.5
	_body.add_child(shape)
	add_child(_body)
	look_toward(Vector3(-2.0, 0, 3.0))
	_update_presence()


## Hana matches your farmer: a chibi (in her own outfit) when you play a chibi, the classic
## look otherwise.
const ChibiScript := preload("res://scripts/chibi.gd")
var chibi: Node3D = null


## Her dialogue portrait, matching the model she's wearing.
func portrait_name() -> String:
	var o := str(Game.look.get("outfit", "a"))
	if o == "classic":
		return "portrait_hana"
	return "portrait_hana_chibi_d" if o == "c" else "portrait_hana_chibi"


func _build_model() -> void:
	var rot := 0.0
	if model:
		rot = model.rotation.y
		model.queue_free()
	anim = null
	chibi = null
	var look: Dictionary = Game.look
	if str(look.get("outfit", "a")) == "classic":
		model = ModelUtil.load_model(MODEL)
		model.scale = Vector3.ONE * 0.58
		add_child(model)
		anim = model.find_child("AnimationPlayer", true, false)
		if anim:
			for n in ["Idle", "Idle_Neutral"]:
				if anim.has_animation(n):
					anim.get_animation(n).loop_mode = Animation.LOOP_LINEAR
			if anim.has_animation("Wave"):
				anim.get_animation("Wave").loop_mode = Animation.LOOP_NONE
			anim.play("Idle_Neutral" if anim.has_animation("Idle_Neutral") else "Idle")
	else:
		# Her own outfit: Mochi (knit beanie and apron), or Pip if you're wearing Mochi.
		var o := "d" if str(look.get("outfit", "a")) == "c" else "c"
		chibi = ChibiScript.new()
		chibi.setup(o, "f")
		chibi.scale = Vector3.ONE * 0.6
		model = chibi
		add_child(model)
	model.rotation.y = rot


func _process(delta: float) -> void:
	_update_presence()
	# Turn to the farmer when they come over.
	var m := get_parent()
	var p: Node3D = m.get("player") if m else null
	if visible and p and Vector2(p.global_position.x - position.x, p.global_position.z - position.z).length() < 2.5:
		var d := p.global_position - position
		model.rotation.y = lerp_angle(model.rotation.y, atan2(d.x, d.z), minf(1.0, delta * 6.0))
	if _waving > 0.0:
		_waving -= delta
		if _waving <= 0.0 and anim:
			anim.play("Idle_Neutral" if anim.has_animation("Idle_Neutral") else "Idle", 0.3)


func is_here() -> bool:
	return Game.minutes >= VISIT_FROM and Game.minutes < VISIT_TO


func _update_presence() -> void:
	var here := is_here()
	if visible != here:
		visible = here
		_body.process_mode = Node.PROCESS_MODE_INHERIT if here else Node.PROCESS_MODE_DISABLED
		_body.get_child(0).disabled = not here


func hit(p: Vector3) -> bool:
	return is_here() and Vector2(p.x - position.x, p.z - position.z).length() < 0.45


func near(p: Vector3) -> bool:
	return is_here() and Vector2(p.x - position.x, p.z - position.z).length() < TALK_RANGE


func look_toward(p: Vector3) -> void:
	var d := p - position
	model.rotation.y = atan2(d.x, d.z)


func wave() -> void:
	if chibi:
		chibi.emote("wave")
		return
	if anim and anim.has_animation("Wave"):
		anim.play("Wave", 0.2)
		_waving = 1.6


## What Hana says right now. Returns {"lines": [..], "gift": {item: n}}.
func conversation() -> Dictionary:
	var h: Dictionary = Game.hana
	var lines: Array[String] = []
	var gift := {}
	if not h.met and Game.is_blank():
		lines.append("Oh, hello! You must be the new farmer. I'm Hana, from the house down the road.")
		lines.append("What a lovely start! Everything here is yours to lay out: open Build mode with the hammer whenever you want to change things.")
		lines.append("Clearing trees and rocks gives you lumber and stone. You'll want those once you start building a coop or a barn.")
		lines.append("I brought you some carrot seeds. They're in your truck!")
		gift = {"seed_carrot": 6}
	elif not h.met:
		lines.append("Oh, hello! You must be the new farmer. I'm Hana, from the house down the road.")
		lines.append("Your animals need hay and water: hens and ducks every 3 days, cows, sheep and horses every 2. One of each per animal in the feeder and trough lasts them that long.")
		lines.append("I put 12 hay in your truck! Hay is heavy, so grab the wheelbarrow by the wheat field, unload it from the truck, and fill the hay feeder by the west fence of the pen.")
		lines.append("And keep the water trough just inside the gate topped up. Click it to refill it. More hay is at the village market!")
		gift = {"hay": 12}
	elif not h.get("request", {}).is_empty():
		var r: Dictionary = h.request
		var what := Game.count_text(r.item, int(r.n))
		if Game.day > int(r.due):
			lines.append("Oh, never mind about the %s. I found some at the market in the end!" % what)
			return {"lines": lines, "gift": gift, "expire": true}
		if Game.count(r.item) >= int(r.n):
			lines.append("You brought the %s! Thank you so much, that's exactly what I needed." % what)
			lines.append("Here, %d coins for your trouble. You're a good neighbour." % r.reward)
			return {"lines": lines, "gift": gift, "deliver": true}
		lines.append("Any luck with the %s? I'd need them by %s." % [what, _day_text(int(r.due))])
	elif Game.is_blank() and int(h.hearts) >= Game.REQUEST_HEARTS and not h.talked and Game.day % 2 == 0:
		var pick: Array = Game.pick_request()
		if not pick.is_empty():
			var item: String = pick[0]
			var n: int = pick[1]
			var reward := Game.request_reward(item, n)
			lines.append("Could I ask you a favour? I'd love %s from your farm." % Game.count_text(item, n))
			lines.append("Bring them by %s and I'll pay you %d coins. Just come and talk to me with them!" % [_day_text(Game.day + Game.REQUEST_DAYS), reward])
			return {"lines": lines, "gift": gift, "request": {"item": item, "n": n, "due": Game.day + Game.REQUEST_DAYS, "reward": reward}}
		lines.append(_daily_line())
	elif h.talked:
		lines.append(_pick([
			"Back again? Ha! Don't let me keep you from your chores.",
			"I'll be here until five if you need me.",
			"Daisy really likes you, you know.",
		]))
	else:
		lines.append(_daily_line())
	return {"lines": lines, "gift": gift}


func _daily_line() -> String:
	if not Game.animals.is_empty() and Game.any_pen_empty("hay") and Game.minutes < 15 * 60:
		return "Morning! The hay feeder by the west fence looks empty. Bring hay in the wheelbarrow and click the feeder, or they'll go hungry tonight."
	if not Game.animals.is_empty() and Game.any_pen_empty("water") and Game.minutes < 15 * 60:
		return "The water trough just inside the gate is running low. Click it to refill it before tonight!"
	if Game.eggs_waiting > 0:
		return "I heard your hens clucking. There are fresh eggs waiting by the coop!"
	for id in Game.animals:
		if Game.animals[id].kind == "cow" and Game.animals[id].product_ready:
			return "%s looks ready to be milked. Just click on her!" % Game.animals[id].name
	if Game.cargo_used() > 0 and Game.market_open_reason() == "":
		return "Taking the truck to market today? Go before four so you make it back before they close."
	var tip := _farm_tip()
	if tip != "" and Game.day % 2 == 1:
		return tip
	return _pick([
		"Pumpkins take a while, but the market pays very well for them.",
		"Wheat grows back after you cut it. And your cows can eat it too!",
		"A watered field is a happy field. Rainy days are coming soon, I think.",
		"The market folks say turnip prices are steady this week.",
		"Nothing beats a quiet evening on the porch after a long day, doesn't it?",
	])


## Something new she's heard of that you haven't tried yet (blank farms), or "".
func _farm_tip() -> String:
	if not Game.is_blank():
		return ""
	var tips: Array[String] = []
	if Game.greenhouse_unlocked() and Game.done_piece("greenhouse").is_empty():
		tips.append("With winter coming, have you thought about a greenhouse? Anything grows in one, all year. It's in Build mode now, and the hardware store sells glass.")
	if Game.tractor_unlocked() and not Game.has_tractor():
		tips.append("The machine depot has a little red tractor in! With all your fields, it'd save you so much work.")
	if Game.house_level() >= 3 and not Game.kitchen:
		tips.append("A farmhouse like yours needs a proper kitchen. The hardware store can fit one, and a hot meal gives you energy for the whole afternoon.")
	if Game.house_level() == 2 and not Game.big_bed:
		tips.append("They're selling bigger beds at the hardware store. You'd wake up with so much more energy!")
	if not Game.done_piece("barn").is_empty() and Game.done_piece("press").is_empty() and Game.done_piece("preserves").is_empty():
		tips.append("Did you know you can turn milk into cheese, and crops into jam? Look under Machines in Build mode. It sells for far more.")
	if Game.done_piece("stable").is_empty() and Game.coins > 4000 and not Game.pens().is_empty():
		tips.append("I rode a horse all the way here once. You could build a stable and get one from the animal ranch!")
	if Game.layout.get("decor", {}).is_empty() and Game.day > 7:
		tips.append("Your farm would look lovely with a few flower beds. Look under Decor in Build mode.")
	if tips.is_empty():
		return ""
	return tips[(Game.day / 2) % tips.size()]


func _day_text(d: int) -> String:
	if d == Game.day:
		return "today"
	if d == Game.day + 1:
		return "tomorrow"
	return "day %d" % Game.day_of_season(d)


func _pick(options: Array) -> String:
	return options[(Game.day * 31 + Game.minutes / 60) % options.size()]
