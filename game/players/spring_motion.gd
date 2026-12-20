extends SkeletonModifier3D
## Add inertial lag after AnimationPlayer evaluation. Store spring state in world
## space so a reversing actor does not instantaneously flip the trailing fabric.
const PARTS=["hair_flow","hem","cuff1","cuff-1"]
# Frequency, drag seconds, lever length and maximum angular deflection.
const TUNING=[Vector4(17.,.006,.16,.29),Vector4(21.,.0035,.18,.17),
	Vector4(25.,.0027,.17,.14),Vector4(24.,.0027,.17,.14)]
var joints=PackedInt32Array()
var offsets=PackedVector3Array()
var velocities=PackedVector3Array()
var anchors=PackedVector3Array()
var last_root=Vector3.INF
var last_orientation=Quaternion.IDENTITY
var spin=0.
var spin_velocity=0.

func reset_motion():
	last_root=Vector3.INF
	spin=0.
	spin_velocity=0.
	offsets.fill(Vector3.ZERO)
	velocities.fill(Vector3.ZERO)

func _ready():
	var rig=get_skeleton()
	if not rig: return
	for part in PARTS: joints.append(rig.find_bone(part))
	offsets.resize(joints.size())
	velocities.resize(joints.size())
	anchors.resize(joints.size())

func _process_modification_with_delta(delta:float):
	var rig=get_skeleton()
	if not rig or joints.is_empty(): return
	var world=rig.global_transform
	var orientation=world.basis.orthonormalized().get_rotation_quaternion()
	var snap=last_root==Vector3.INF or world.origin.distance_squared_to(last_root)>6.25 or delta>.15 or delta<0.
	if snap: reset_motion()
	var dt=clampf(delta,0.,.08)
	var steps=maxi(1,ceili(dt*120.))
	var h=dt/steps
	if not snap and dt>.00001:
		var turn=last_orientation.inverse()*orientation
		if turn.w<0.: turn=-turn
		var target=clampf(-turn.y*.054/dt,-.24,.24)
		for step in steps:
			spin_velocity+=((target-spin)*320.-spin_velocity*26.)*h
			spin+=spin_velocity*h
	if snap or dt>.00001:
		last_root=world.origin
		last_orientation=orientation
	for i in joints.size():
		var idx=joints[i]
		if idx<0: continue
		var tune=TUNING[i]
		var frame=world*rig.get_bone_global_pose(idx)
		var basis=frame.basis.orthonormalized()
		var arm=-basis.y*tune.z
		var point=frame.origin+arm
		if snap:
			anchors[i]=point
			continue
		if dt>.00001:
			var speed=(point-anchors[i])/dt
			anchors[i]=point
			# Damped mass follows drag at the moving hem, cuff or hair tip.
			var target=(-speed*tune.y).limit_length(tune.z*tune.w)
			var displacement=offsets[i]
			var v=velocities[i]
			for step in steps:
				v+=((target-displacement)*tune.x*tune.x-v*(1.37*tune.x))*h
				displacement+=v*h
			offsets[i]=displacement.limit_length(tune.z*tune.w)
			velocities[i]=v
		var local_offset=basis.transposed()*offsets[i]
		var swing=Quaternion(Vector3.DOWN,(Vector3.DOWN*tune.z+local_offset).normalized())
		var twist=Quaternion(Vector3.UP,spin*(1. if i==0 else .48 if i==1 else .24))
		rig.set_bone_pose_rotation(idx,(rig.get_bone_pose_rotation(idx)*swing*twist).normalized())
		# A small vertical displacement keeps jump compression visible even
		# when the movement happens directly along the hanging bone axis.
		var parent=rig.get_bone_parent(idx)
		var local_up=(world.basis*rig.get_bone_global_pose(parent).basis).inverse()*Vector3.UP
		var lift=clampf(offsets[i].y*.23,-.008,.008)
		rig.set_bone_pose_position(idx,rig.get_bone_pose_position(idx)+local_up*lift)
