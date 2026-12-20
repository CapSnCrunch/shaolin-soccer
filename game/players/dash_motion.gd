extends RefCounted

# Local joint angles in degrees. The slide reaches full extension before the
# 0.43 s burst ends. The last 0.19 s bring the hips back over the planted foot.
const LENGTH=.62
const SLIDE={
	"time":[0.,.055,.13,.21,.35,.43,.50,.565,.62],
	"height":[.89,.785,.47,.19,.17,.215,.53,.793,.894],
	"twist":[0,5,8,8,7,6,4,2,0],
	"root":[0,-7,-19,-30,-32,-28,-12,-4,0],
	"chest":[13,8,-13,-18,-13,-5,30,28,14],
	"head":[-10,3,21,39,37,32,-9,-16,-10],
	"thigh1":[-28,-46,-51,-58,-56,-57,-57,-42,-20],
	"shin1":[43,53,14,5,4,8,34,61,38],
	"foot1":[-10,-3,9,12,12,12,18,-10,-13],
	"thigh-1":[-14,-29,-95,-106,-107,-109,-105,-58,-11],
	"shin-1":[24,68,116,110,110,112,114,88,26],
	"foot-1":[-10,-21,1,18,18,18,1,-22,-11],
	"upper1":[14,22,42,68,63,53,21,4,19],
	"fore1":[-37,-31,-19,-10,-12,-15,-18,-34,-54],
	"upper-1":[-20,-62,-49,-48,-48,-35,-62,-35,-14],
	"fore-1":[-42,-33,-23,-22,-32,-43,-61,-57,-59],
	"brace":[11,27,24,27,28,22,24,18,11],
	"balance":[11,41,67,69,63,52,34,19,10],
	"tuck":[-3,-6,-15,-26,-27,-25,-18,-9,-4]
}
const WINDUP={
	"time":[0.,.15,.36,.57,.80,1.],
	"height":[.90,.874,.853,.85,.845,.85],
	"twist":[0,4,11,17,22,25],
	"root":[0,0,0,0,0,0],
	"chest":[7,12,16,14,9,6],
	"head":[-5,-9,-14,-12,-8,-5],
	"thigh1":[-7,3,14,25,33,39],
	"shin1":[13,21,44,58,69,79],
	"foot1":[-8,-23,-16,-16,-17,-19],
	"thigh-1":[-11,-17,-22,-23,-24,-23],
	"shin-1":[22,34,44,46,48,46],
	"foot-1":[-11,-17,-22,-23,-24,-23],
	"upper1":[7,12,22,29,34,39],
	"fore1":[-21,-24,-29,-34,-37,-41],
	"upper-1":[7,-7,-21,-29,-38,-45],
	"fore-1":[-21,-28,-36,-42,-45,-49],
	"brace":[10,22,34,43,54,58],
	"balance":[10,17,24,31,38,42],
	"tuck":[-3,-4,-5,-6,-7,-7]
}

# Tumble is a loop around the hips. Travel and angular momentum belong to
# the actor transform; the skeletal clip pulls the limbs in around that pivot.
const TUMBLE={
	"time":[0.,.16,.34,.50,.69,.83,1.],
	"height":[.89,.89,.89,.89,.89,.89,.89],
	"twist":[0,6,10,0,-9,-5,0],
	"root":[-15,-9,-16,-13,-6,-13,-15],
	"chest":[52,48,57,54,46,51,52],
	"head":[29,32,27,31,28,34,29],
	"thigh1":[-123,-101,-116,-128,-121,-124,-123],
	"shin1":[122,100,115,132,121,117,122],
	"foot1":[-5,-6,-9,-4,-4,-11,-5],
	"thigh-1":[-115,-123,-130,-118,-103,-110,-115],
	"shin-1":[110,128,131,112,101,108,110],
	"foot-1":[-6,-8,-4,-7,-12,-9,-6],
	"upper1":[-55,-73,-64,-46,-53,-59,-55],
	"fore1":[-74,-69,-75,-91,-85,-79,-74],
	"upper-1":[-60,-51,-49,-57,-71,-67,-60],
	"fore-1":[-81,-92,-88,-72,-67,-77,-81],
	"brace":[17,26,23,15,18,21,17],
	"balance":[17,18,17,22,28,24,17],
	"tuck":[-9,-7,-4,-8,-12,-11,-9]
}
# The supine pose is the first frame of rise. Keep the hips low through
# the initial sit-up, bring the heels in and push off the trailing palm.
const RISE={
	"time":[0.,.12,.26,.41,.55,.68,.8,.92,1.],
	"height":[.14,.14,.15,.20,.297,.42,.665,.87,.902],
	"twist":[0,0,0,-4,-5,-3,0,0,0],
	"root":[-90,-89,-78,-48,-12,10,6,0,0],
	"chest":[0,3,12,29,33,28,19,8,4],
	"head":[1,14,30,20,-8,-17,-13,-6,-3],
	"thigh1":[-4,-15,-42,-71,-104,-109,-68,-26,-7],
	"shin1":[7,30,63,89,107,113,92,42,13],
	"foot1":[15,16,13,11,3,-11,-23,-15,-4],
	"thigh-1":[-2,-3,-19,-56,-104,-110,-78,-32,-7],
	"shin-1":[4,6,24,49,94,125,98,49,13],
	"foot-1":[14,16,20,19,5,-18,-21,-16,-4],
	"upper1":[10,11,10,30,61,38,16,9,7],
	"fore1":[-12,-15,-19,-27,-19,-25,-34,-28,-21],
	"upper-1":[11,6,-18,-49,-72,-80,-54,-16,7],
	"fore-1":[-9,-13,-25,-30,-24,-24,-34,-28,-21],
	"brace":[44,41,36,29,16,26,27,16,10],
	"balance":[32,31,28,21,12,10,16,15,10],
	"tuck":[-14,-14,-13,-12,-12,-13,-10,-5,-3]
}

# A tucked support leg during the windup, then a quick volley with hip
# rotation and opposite arm counterbalance. Vertical travel stays in Sim.
const AIR_CHARGE={
	"time":[0.,.25,.58,1.],
	"height":[.9,.9,.9,.9],
	"twist":[2,9,18,24],
	"root":[0,0,0,0],
	"chest":[5,10,6,-4],
	"head":[-4,-6,-2,9],
	"thigh1":[-10,12,28,42],
	"shin1":[28,51,74,86],
	"foot1":[-7,-13,-16,-21],
	"thigh-1":[-23,-43,-51,-54],
	"shin-1":[41,68,91,95],
	"foot-1":[-15,-23,-27,-30],
	"upper1":[9,17,24,38],
	"fore1":[-30,-26,-32,-37],
	"upper-1":[-13,-24,-33,-40],
	"fore-1":[-32,-42,-45,-49],
	"brace":[20,38,46,51],
	"balance":[22,41,59,70],
	"tuck":[-4,-7,-8,-10]
}
const AIR_KICK={
	"time":[0.,.09,.21,.42,.74,1.],
	"height":[.9,.9,.9,.9,.9,.9],
	"twist":[8,-3,-17,-23,-12,0],
	"root":[0,0,0,0,0,0],
	"chest":[-4,-9,-16,-14,2,6],
	"head":[9,13,18,17,-1,-5],
	"thigh1":[-16,-54,-84,-94,-43,-11],
	"shin1":[34,24,11,14,36,18],
	"foot1":[-8,11,24,26,7,-9],
	"thigh-1":[-50,-32,-13,5,-3,-9],
	"shin-1":[89,85,73,59,33,14],
	"foot-1":[-28,-26,-24,-18,-12,-7],
	"upper1":[26,-14,-41,-53,-27,6],
	"fore1":[-34,-36,-44,-49,-31,-21],
	"upper-1":[-34,-4,22,39,25,7],
	"fore-1":[-37,-37,-39,-33,-24,-22],
	"brace":[48,56,63,59,41,11],
	"balance":[66,58,51,48,37,11],
	"tuck":[-10,-13,-13,-11,-5,-3]
}

# Give the shoulders a deeper wind-up and release the elbows later. Weight
# by the original pose so down/rise share an identical grounded endpoint.
static func _make(source,data):
	var clip=Animation.new()
	clip.length=data.time.back()
	for j in source.get_track_count():
		var path=source.track_get_path(j)
		var bone=String(path.get_subname(0))
		var kind=source.track_get_type(j)
		if kind not in [Animation.TYPE_POSITION_3D,Animation.TYPE_ROTATION_3D]: continue
		var track=clip.add_track(kind)
		clip.track_set_path(track,path)
		for k in data.time.size():
			var t=data.time[k]
			if kind==Animation.TYPE_POSITION_3D:
				var pos=source.position_track_interpolate(j,t)
				if bone=="root": pos=Vector3(0,data.height[k],0)
				clip.position_track_insert_key(track,t,pos)
			else:
				var q=source.rotation_track_interpolate(j,t)
				if data.has(bone):
					var bank=0.
					match bone:
						"upper1": bank=data.brace[k]
						"upper-1": bank=-data.balance[k]
						"thigh1": bank=5.
						"thigh-1": bank=data.tuck[k]
					var pitch=float(data[bone][k])
					var load=sin(PI*t/clip.length)
					if bone.begins_with("upper"):
						bank*=1.+.22*load
						pitch+=load*clampf(pitch*.27,-15.,15.)
					elif bone.begins_with("fore"):
						pitch-=load*clampf(-pitch*.31,0.,23.)
					elif bone=="head":
						pitch-=load*clampf(float(data.chest[k])*.18,-8.,8.)
					var yaw=data.twist[k]*{"root":1.,"chest":-1.6,"head":.6}.get(bone,0.)
					q=Quaternion.from_euler(Vector3(deg_to_rad(pitch),deg_to_rad(yaw),deg_to_rad(bank)))
				clip.rotation_track_insert_key(track,t,q)
	return clip

static func install(anim):
	var lib=AnimationLibrary.new()
	lib.add_animation("dash",_make(anim.get_animation("run"),SLIDE))
	lib.add_animation("windup",_make(anim.get_animation("idle"),WINDUP))
	var idle=anim.get_animation("idle")
	lib.add_animation("air_charge",_make(idle,AIR_CHARGE))
	lib.add_animation("air_kick",_make(idle,AIR_KICK))
	lib.add_animation("tumble",_make(idle,TUMBLE))
	lib.add_animation("rise",_make(idle,RISE))
	var down={"time":[0.,1.]}
	for key in RISE:
		if key!="time": down[key]=[RISE[key][0],RISE[key][0]]
	lib.add_animation("down",_make(idle,down))
	anim.add_animation_library("movement",lib)
