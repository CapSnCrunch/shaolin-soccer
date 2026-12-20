extends SceneTree
func _initialize():
	run.call_deferred()
func run():
	var world=load("res://game/match/match.tscn").instantiate()
	root.add_child(world)
	var rec=world.recorder
	rec.folder="/private/tmp/cup-record-test"
	var key=InputEventKey.new()
	key.pressed=true
	key.keycode=KEY_V
	world._input(key)
	assert(rec.running)
	for i in 30:
		var frame=Image.create(128,72,false,Image.FORMAT_RGB8)
		frame.fill(Color.from_hsv(i/30.,1,.9))
		rec.submit(frame,i)
		await create_timer(.033).timeout
	world._input(key)
	while rec.saving: await process_frame
	print(rec.badge.text," ",rec.base)
	assert(FileAccess.file_exists(rec.base+".mp4"))
	quit()
