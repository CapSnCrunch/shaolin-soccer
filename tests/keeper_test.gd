extends SceneTree

const Sim=preload("res://game/match/simulation.gd")
const DT=1./60.
var errors=0

func check(ok,msg):
	if not ok:
		errors+=1
		printerr(msg)

func _initialize():
	var catches=0
	var attempts=0
	for x in [-3.8,0.,3.8]:
		for power in [false,true]:
			for distance in [7.,15.,25.]:
				var sim=Sim.new()
				sim.selected={1:7}
				for other in range(1,21):
					sim.p[other].pos=Vector2(27.,other-10.)
				sim.p[21].pos=Vector2(0,48-distance)
				sim.possess(21)
				sim.shoot(21,Vector2(x/5.,1.),power)
				attempts+=1
				for tick in 90:
					sim.step(DT,{})
					if sim.owner==0 and sim.p[0].action=="spiral":
						catches+=1
						break
					if sim.owner>=0 or sim.pause_time>0: break
				check(sim.selected[1]==7,"lost player selection")
	print("Whirlwind counters ",catches," / ",attempts)
	check(catches>=15,"keeper failed to use power on clear shots")
	var sim=Sim.new()
	sim.selected={1:8}
	sim.catch_special(0)
	var peak=0.
	var landing=INF
	for tick in 310:
		sim.step(DT,{})
		if sim.owner>=0: continue
		peak=maxf(peak,sim.height)
		if peak>18 and sim.height<.4:
			landing=sim.ball.y
			break
	print("Clearance apex ",peak," m, landing z ",landing)
	check(peak>19 and peak<21 and landing<0 and landing> -30,"whirlwind clearance trajectory")
	sim=Sim.new()
	sim.selected={1:5}
	sim.owner=-1
	sim.ball=Vector2(8,38)
	sim.velocity=Vector2(0,50)
	for tick in 13: sim.step(DT,{})
	check(sim.p[0].guard<=0,"wide shots must not trigger whirlwind")
	quit(errors)
