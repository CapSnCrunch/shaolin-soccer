extends SceneTree
func _initialize():
	var s=preload("res://game/match/simulation.gd").new()
	var bot=preload("res://game/replays/ai_pov.gd").new()
	bot.impacts=true
	bot.reset(s)
	while not bot.finished:
		bot.advance(s,1./60.)
		if bot.tick%30==0:print(bot.tick," ",s.owner," ",s.p[13].pos," ",s.p[10].action," ",s.p[11].action)
		if bot.focus%11==0: quit(1);return
	quit(0 if bot.events.size()==5 else 1)
