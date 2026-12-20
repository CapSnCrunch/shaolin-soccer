extends SceneTree
const Broadcast=preload("res://game/replays/broadcast.gd")
const Sim=preload("res://game/match/simulation.gd")
func _initialize():
	var watch=Broadcast.new()
	var sim=Sim.new()
	watch.marks_path="user://test_"+str(Time.get_ticks_usec())+".json"
	watch.start(sim,["--highlights"])
	print("Selected ",watch.moments)
	assert(watch.moments.size()>=3 and sim.selected.is_empty())
	var start=sim.ball
	watch.bookmark()
	watch.bookmark()
	assert(watch.read_marks().size()==1)
	var seen={}
	var frames=0
	while not watch.finished and frames<13000:
		watch.advance()
		for a in sim.p: seen[a.action]=true
		frames+=1
	print("Highlighted ",frames," ticks ",seen.keys())
	assert(seen.has("grip") and seen.has("spin") and seen.has("sky") and seen.has("spiral"))
	assert(watch.finished)
	watch.start(sim,["--saved"])
	assert(sim.ball.is_equal_approx(start))
	assert(watch.moments.size()==1)
	watch.start(sim,["--watch"])
	assert(not watch.reel and sim.selected.is_empty())
	for i in 700: watch.advance()
	watch.bookmark()
	var marks=watch.read_marks()
	assert(marks.size()==2 and marks[1][0]==280 and marks[1][1]==820)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(watch.marks_path))
	print("Bookmark and replay checks OK")
	quit()
