extends SceneTree
## Run once with Godot --headless --script tools/cues.gd before mix_reel.py.
const Sound = preload("res://game/presentation/sound.gd")
const OUT = "/tmp/cup-audio"

func _initialize():
	if DisplayServer.get_name() != "headless":
		printerr("This exporter runs in headless mode only.")
		quit(1)
		return
	if DirAccess.make_dir_recursive_absolute(OUT) != OK:
		printerr("Failed to create ", OUT)
		quit(1)
		return
	var sound = Sound.new()
	var cues = Sound.LENGTHS.keys()
	cues.append("cheer")
	var failed = false
	for cue in cues:
		var clip: AudioStreamWAV = sound._crowd() if cue == "cheer" else sound._sample(cue)
		var path = OUT.path_join(cue + ".wav")
		if clip.save_to_wav(path) != OK:
			printerr("Could not save ", path)
			failed = true
		else:
			print("%s  %.2fs" % [path, clip.get_length()])
	sound.free()
	quit(1 if failed else 0)
