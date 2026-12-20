extends SceneTree
## Run from the project root with Godot --headless --script tests/tests.gd.
const Sim = preload("res://game/match/simulation.gd")
const DT = 1.0/60.0
var failures = 0
var checks = 0

func check(condition, description):
	checks += 1
	if not condition:
		failures += 1
		printerr("FAIL ", description)

func _initialize():
	goals()
	controls()
	powers()
	facing_and_shots()
	mobility()
	tempo()
	full_match()
	print(checks, " checks, ", failures, " failures")
	quit(1 if failures else 0)

func goals():
	for team in [0,1]:
		for outside in ["","wide","high"]:
			var sim = Sim.new()
			var sign_y = 2*team-1
			sim.owner = -1
			sim.ball = Vector2(6 if outside=="wide" else 3.7,47.9*sign_y)
			sim.height = 3 if outside=="high" else 1
			sim.velocity = Vector2(0,20*sign_y)
			sim.step(DT,{})
			if outside=="":
				check(sim.score[team]==1 and sim.score[1-team]==0,"goal credited to attacking team")
				check(sim.owner==10+(1-team)*11 and sim.ball==Vector2.ZERO,"opponent kickoff")
				var before = sim.clock
				sim.step(DT,{})
				check(sim.clock==before and sim.pause_time>0,"goal pause freezes match clock")
			else:
				check(sim.score==[0,0] and sim.velocity.y*sign_y<0,"rebound for "+outside)

func controls():
	var sim = Sim.new()
	sim.selected = {1:10, 3:21}
	var start = sim.p[1].pos
	var black_start = sim.p[21].pos
	sim.step(DT,{1:{"move":Vector2.RIGHT},3:{"move":Vector2.LEFT}})
	check(sim.p[10].pos.x>0 and sim.p[21].pos.x<black_start.x,"two simultaneous human commands")
	check(sim.p[1].pos!=start,"unclaimed teammate is AI driven")
	sim.step(DT,{1:{"switch":true,"move":Vector2.LEFT}})
	check(sim.selected[1]==9 and sim.selected[3]==21,"directional switch")
	sim = Sim.new()
	sim.selected[3] = 21
	sim.p[21].pos = Vector2(0,-1.5)
	sim.step(DT,{3:{"shoot":true}})
	check(sim.owner==21, "human defender can tackle")
	sim.selected.erase(3)
	var former_position = sim.p[21].pos
	sim.step(DT,{})
	check(sim.p[21].pos!=former_position or sim.owner!=21,"AI resumes control after release")
	sim = Sim.new()
	sim.step(DT,{1:{"pass":true,"move":Vector2(-6,4).normalized()}})
	check(sim.selected[1]==9 and sim.owner==-1 and sim.velocity.x<0,"aimed pass transfers control")
	for tick in 24:
		sim.step(DT,{})
	check(sim.owner==9,"receiver takes possession")
	sim = Sim.new()
	sim.step(DT,{1:{"shoot":true}})
	check(sim.owner==-1 and sim.velocity.y< -25 and sim.charge<=0,"normal shot")

func tempo():
	var sim=Sim.new()
	sim.step(DT,{1:{"sprint":true,"move":Vector2.RIGHT}})
	check(sim.p[10].speed>13,"immediate sprint")
	sim.step(DT,{1:{"move":Vector2.LEFT}})
	check(sim.p[10].speed>9 and sim.p[10].dir==Vector2.LEFT,"immediate change of direction")
	sim=Sim.new()
	sim.step(DT,{1:{"move":Vector2(-6,4).normalized(),"pass":true}})
	check(sim.velocity.length()>27 and sim.goal_threat()==-1,"zipped pass does not trigger keeper")
	for t in 18:
		sim.step(DT,{1:{"move":Vector2(-6,4).normalized(),"sprint":true}})
	check(sim.owner==9,"running recipient gets assisted touch")
	for keeper in [0,11]:
		sim=Sim.new()
		sim.selected={1:keeper+3}
		var attacker=21 if keeper==0 else 10
		sim.p[attacker].pos=sim.forward(attacker)*28
		sim.height=4
		sim.shoot(attacker,Vector2.LEFT,true)
		for tick in 12: sim.step(DT,{})
		check(sim.selected[1]==keeper+3,"incoming shot retains outfield control")
		check(sim.p[keeper].action in ["dive","save"] or sim.p[keeper].speed>0,"AI reacts to accelerating shot")

func facing_and_shots():
	var sim=Sim.new()
	sim.step(DT,{1:{"move":Vector2.RIGHT,"facing":Vector2.LEFT}})
	check(sim.p[10].pos.x>0 and sim.p[10].dir==Vector2.RIGHT and sim.ball.x>0,"dribble follows travel independent of mouse aim")
	sim.step(DT,{1:{"move":Vector2.RIGHT,"facing":Vector2(-6,4).normalized(),"pass":true}})
	check(sim.selected[1]==9 and sim.velocity.x<0,"pass follows facing")
	sim=Sim.new()
	sim.step(DT,{1:{"move":Vector2.RIGHT,"facing":Vector2.LEFT,"shoot":true}})
	check(sim.velocity.x<0,"shot follows facing")
	sim=Sim.new()
	sim.step(DT,{1:{"power":true}})
	var apex=0.0
	for t in 90:
		sim.step(DT,{1:{"facing":Vector2.LEFT}})
		apex=maxf(apex,sim.p[10].air)
		if sim.owner==-1: break
	check(apex>4.7 and sim.height>4 and sim.lift<0 and sim.velocity.x<0,"aerial spin releases downwards at aimed side")
	var initial=sim.velocity.length()
	for t in 10: sim.step(DT,{})
	check(sim.velocity.length()>initial+4,"power kick gains speed in flight")
	var quick=0.0
	for duration in [24,95]:
		sim=Sim.new()
		sim.possess(2)
		sim.step(DT,{1:{"power":true}})
		for t in duration: sim.step(DT,{})
		check(sim.owner==2 and absf(sim.height-1.04)<0.07,"ball remains at stomach while charging")
		sim.step(DT,{1:{"shoot":true}})
		if duration==24:
			quick=sim.velocity.length()
			continue
		check(sim.velocity.length()>quick+5 and sim.cannon>0.99,"hold increases torso power")
		sim.p[12].pos=sim.ball+sim.velocity.normalized()*26
		sim.p[13].pos=sim.p[12].pos+Vector2.RIGHT*8
		for t in 32: sim.update_ball(DT,{})
		check(sim.p[12].action=="knocked" and sim.p[13].action!="knocked","torso projectile hits distant defender in its path")

func powers():
	var defense=Sim.new()
	defense.owner=-1
	defense.velocity=Vector2.DOWN*10
	defense.ball=Vector2(0,10)
	check(defense.goal_threat()==-1,"pass stops short")
	defense.ball=Vector2(8,42)
	defense.power_move(0,Vector2.UP)
	check(defense.p[0].cd==0,"wide ball cannot trigger spiral")
	defense.selected[1]=0
	defense.step(DT,{1:{"move":Vector2.LEFT,"shoot":true}})
	check(defense.p[0].action=="dive","lateral keeper dive")
	var dive=Sim.new()
	dive.selected={1:11}
	dive.owner=-1
	dive.ball=Vector2(3,-39)
	dive.velocity=Vector2.UP*40
	dive.charge=1.5
	dive.step(DT,{1:{"move":Vector2.RIGHT,"shoot":true}})
	for t in 17: dive.step(DT,{})
	check(dive.owner==11 and dive.p[11].hang and dive.p[11].action=="grip","dive blocks ultimate with crossbar grab")
	for t in 20: dive.step(DT,{})
	dive.step(DT,{1:{"power":true}})
	check(not dive.p[11].hang and dive.owner==-1,"grip release clears hang")
	var skills={}
	for i in 22:
		var sim=Sim.new()
		var label=sim.SKILLS[i]
		skills[label]=true
		sim.selected={1:i}
		sim.possess(i)
		sim.step(DT,{1:{"power":true}})
		if i==0:
			check(sim.p[i].cd==0,"spiral requires incoming shot")
			continue
		check(sim.p[i].cd>0,label+" enters cooldown")
		if i in sim.WINDUP:
			check(sim.owner==i and sim.p[i].action==sim.WINDUP[i][0],label+" windup")
			for tick in 120:
				sim.step(DT,{})
				if sim.owner<0: break
			check(sim.charge>0 and sim.velocity.dot(sim.forward(i))>30,label+" release")
		elif i==2:
			check(sim.p[i].action=="trap","torso capture")
			for tick in 26: sim.step(DT,{})
			sim.p[12].pos=sim.p[2].pos+Vector2.RIGHT*3
			sim.step(DT,{1:{"shoot":true}})
			check(sim.charge>0 and sim.p[12].action=="knocked","torso blast")
		elif i==5:
			for tick in 36: sim.step(DT,{})
			check(sim.p[i].air>3 and sim.height>3,"feet carry during leap")
		elif i in sim.DASH:
			check(sim.p[i].guard>0 and sim.p[i].speed>0,label+" movement")
		else: check(sim.owner<0,label+" outgoing ball")
	check(skills.size()==22,"unique abilities")
	for style in ["spiral","grip","trap","save"]:
		var sim=Sim.new()
		var keeper=11 if style=="grip" else 0
		sim.torso_keeper=style=="trap"
		sim.fast_hands=style=="save"
		sim.selected={1:keeper+6}
		sim.owner=-1
		sim.ball=-sim.forward(keeper)*39
		sim.velocity=-sim.forward(keeper)*42
		sim.charge=1.0
		sim.step(DT,{})
		check(sim.selected[1]==keeper+6,"no keeper handoff")
		sim.step(DT,{1:{"power":true}})
		for t in 24: sim.step(DT,{})
		check(sim.owner==keeper and sim.p[keeper].action==style,style+" catch")
		if style!="save":
			for tick in 44: sim.step(DT,{})
			check(sim.owner<0 and sim.charge>0,style+" AI counter")

func full_match():
	var sim = Sim.new()
	sim.selected.clear()
	var touches = {}
	for tick in 18000:
		sim.step(DT,{})
		if sim.owner>=0: touches[sim.owner]=true
		if sim.clock<=0: break
	print("AI match ",sim.score," distinct players in possession ",touches.size())
	check(sim.p.size()==22 and sim.clock==0,"11 v 11 finishes")
	check(touches.size()>=4,"AI exchanges possession")
	check(sim.score[0]+sim.score[1]>0,"AI creates and finishes scoring chances")
	check(sim.ball.is_finite() and sim.velocity.is_finite(),"finite ball state")
	for player in sim.p:
		check(player.pos.is_finite() and absf(player.pos.x)<32.1 and absf(player.pos.y)<48.1,"player remains on field")
	var end = sim.ball
	sim.step(DT,{})
	check(sim.ball==end,"full time freezes play")

func mobility():
	var sim=Sim.new()
	var runner=sim.p[10]
	for i in range(11,22): sim.selected[i+1]=i
	for tick in 246:
		sim.step(DT,{1:{"move":Vector2.RIGHT if tick%60<30 else Vector2.LEFT,"sprint":true}})
		if tick==1: check(runner.speed>16,"sprint boost")
	check(runner.stamina<2 and runner.speed<10,"sprint exhaustion")
	for tick in 110: sim.step(DT,{})
	check(runner.stamina>25,"stamina recovery")
	sim=Sim.new()
	runner=sim.p[10]
	var start=runner.pos
	for tick in 27: sim.step(DT,{1:{"move":Vector2.RIGHT,"burst":true}})
	check(runner.pos.x-start.x>4.8 and runner.stamina==75,"slide distance and cooldown")
	sim=Sim.new()
	runner=sim.p[10]
	for tick in 20: sim.step(DT,{1:{"jump":tick==0}})
	check(runner.air>1.2 and sim.owner==10,"jump with possession")
	for tick in 21: sim.step(DT,{})
	check(runner.air==0 and runner.action=="","jump landing")
