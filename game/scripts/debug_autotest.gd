extends Node
## Dev-only smoke test. Run the game with:  -- --autotest=<folder>
## Walks the farmer through a few moves, saves screenshots and logs positions, then quits.

var out_dir := ""
var steps := [
	["shot", "01_start"],
	["hold", "move_up", 70], ["shot", "02_walk_up"],
	["hold", "move_right", 60], ["shot", "03_walk_right"],
	["hold", "move_down", 50], ["hold", "move_left", 120], ["shot", "04_walk_left"],
	["zoom", 14.0], ["wait", 40], ["shot", "05_zoomed_out"],
]


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--autotest="):
			out_dir = a.trim_prefix("--autotest=")
	if out_dir == "":
		queue_free()
		return
	DirAccess.make_dir_recursive_absolute(out_dir)
	_run.call_deferred()


func _run() -> void:
	var main := get_tree().current_scene
	await _frames(45)
	var log := []
	for s in steps:
		match s[0]:
			"shot":
				await RenderingServer.frame_post_draw
				get_viewport().get_texture().get_image().save_png(out_dir.path_join(s[1] + ".png"))
				log.append("%s player=%s" % [s[1], main.player.global_position])
			"hold":
				Input.action_press(s[1])
				await _frames(s[2])
				Input.action_release(s[1])
				await _frames(8)
			"zoom":
				main.camera.zoom = s[1]
			"wait":
				await _frames(s[1])
	var f := FileAccess.open(out_dir.path_join("log.txt"), FileAccess.WRITE)
	f.store_string("\n".join(log))
	f.close()
	get_tree().quit()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame
