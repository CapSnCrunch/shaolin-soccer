extends SceneTree
func _initialize(): run.call_deferred()
func run():
	var scene=load("res://game/match/match.tscn").instantiate()
	root.add_child(scene)
	var sim=scene.sim
	var i=10
	sim.possess(i)
	var actor=sim.p[i]
	actor.speed=8.0
	actor.dir=Vector2.UP
	var low=10.
	var high=0.
	var width=0.
	for step in 90:
		actor.pos.y-=8./60
		sim.held_ball(i)
		scene.pose(i,1./60)
		scene.anims[i].advance(1./60)
		var contact=scene.ball_target()-scene.actors[i].position
		low=minf(low,-contact.z)
		high=maxf(high,-contact.z)
		width=maxf(width,absf(contact.x))
	assert(high-low>.4 and width>.12)
	print("Touch range ",low," to ",high,", side ",width)
	quit()
