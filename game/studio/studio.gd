extends Node3D
const KITS=["striker","heavy","red","green","black","coachgold","coachblack","yellow","yellowhair","gold"]
const NAMES=["10  Spin shot","06  Sky leap","Spiral keeper","21  Crush grip","09  Inferno","Home coach","Away coach","Header","Wing","Quick hands"]
const CLIPS=["idle","signature","run","kick","jump","save","meteor","header","spiral","crush","guard","sky","hook","volley","reflex","burst","leap","dive"]
const SPECIAL=["meteor","leap","spiral","crush","sky","idle","idle","header","hook","reflex"]
var models=[]
var captions=[]
const SLOTS=[10,5,0,11,21,-1,-1,9,1,0]
const BOOTS=["TOP","SIDE","SOLE"]
var platforms=[]
var selected=-1
var boot=-1
var help=Label.new()
var heading=Label.new()
var page=0
var clip=0
var label = Label.new()
var cam = Camera3D.new()

func _ready():
	var env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_mode=Environment.BG_SKY
	var sky=Sky.new()
	var gradient=ProceduralSkyMaterial.new()
	gradient.sky_top_color=Color("07101d")
	gradient.sky_horizon_color=Color("283c55")
	gradient.ground_horizon_color=gradient.sky_horizon_color
	gradient.ground_bottom_color=Color("090f1b")
	gradient.sun_angle_max=0
	sky.sky_material=gradient
	env.sky=sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("ccdfff")
	env.ambient_light_energy = 0.55
	var world = WorldEnvironment.new()
	world.environment = env
	add_child(world)
	for angle in [35,-145,-48]:
		var light = DirectionalLight3D.new()
		add_child(light)
		light.rotation_degrees = Vector3(23 if angle==-48 else -38,angle,0)
		light.light_energy = 1.22 if angle==35 else (1.55 if angle==-145 else 0.31)
		light.light_color = Color("fff2dd") if angle==35 else Color("b7ebff")
		light.shadow_enabled = angle==35
	add_child(cam)
	cam.position = Vector3(0,1.22,5.3)
	cam.look_at(Vector3(0,1,0))
	cam.fov = 36
	for kit in KITS:
		var path = "res://assets/models/"+kit+".glb"
		if not ResourceLoader.exists(path): continue
		var m = load(path).instantiate()
		add_child(m)
		models.append(m)
		m.rotation.y = -0.28
		preload("res://game/players/kit.gd").apply(m,SLOTS[models.size()-1],kit)
		var rig=m.find_children("*","Skeleton3D",true,false)[0]
		rig.add_child(preload("res://game/players/spring_motion.gd").new())
	for i in models.size():
		var x = (i%5-2)*1.14
		models[i].position.x = x
		if i>=5: continue
		var base = MeshInstance3D.new()
		var disk = CylinderMesh.new()
		disk.top_radius = 0.51
		disk.bottom_radius = 0.53
		disk.height = 0.09
		base.mesh = disk
		base.position = Vector3(x,-0.045,0)
		var mat = StandardMaterial3D.new()
		mat.albedo_color = Color("344565")
		base.material_override = mat
		add_child(base)
		platforms.append(base)
		var caption=Label3D.new()
		caption.text="%02d    %s"%[i+1,NAMES[i].to_upper()]
		caption.position=Vector3(x,-0.31,0)
		caption.pixel_size=0.00255
		caption.font_size=31
		caption.outline_size=0
		caption.modulate=Color("ccdaf0")
		add_child(caption)
		captions.append(caption)
	for item in [heading,label,help]:
		add_child(item)
		item.add_theme_font_size_override("font_size",15 if item==help else 18)
		item.add_theme_color_override("font_color",Color("ffce48") if item==heading else Color("e5eef9"))
		item.add_theme_constant_override("outline_size",4)
		item.add_theme_color_override("font_outline_color",Color("0b1016"))
	heading.position=Vector2(30,20)
	heading.text="STUDY   08     /     HUMAN BASE MESHES"
	label.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	label.grow_horizontal=Control.GROW_DIRECTION_BEGIN
	label.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	label.offset_right=-30
	label.offset_top=20
	help.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	help.offset_left=0
	help.offset_right=0
	help.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	help.grow_horizontal=Control.GROW_DIRECTION_BOTH
	help.offset_top=-44
	help.text="← →  Rotate       R  Run       Space  Motion       Tab  Group       1–5  Portrait       0  Lineup       B  Boots       Enter  Play"
	play()
	if "--study" in OS.get_cmdline_user_args():
		await _study()
		get_tree().quit()
		return
	if "--photo" in OS.get_cmdline_user_args():
		await _capture("lineup")
		page=1
		play()
		await _capture("coaches")
		page=0
		play()
		portrait(2)
		await _capture("portrait")
		_boot_view(1)
		await _capture("boots")
		get_tree().quit()

func _capture(stem):
	for i in 6: await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path("res://"+stem+".png"))

func _arrange():
	var title="GROUP   %02d"%(page+1) if selected<0 else NAMES[selected].to_upper()
	label.text=title+"     /     "+("BOOTS   "+BOOTS[boot] if boot>=0 else CLIPS[clip].to_upper())
	for i in models.size():
		models[i].visible=(i/5==page if selected<0 else i==selected)
	for i in platforms.size():
		platforms[i].visible=selected<0
		captions[i].visible=selected<0
		captions[i].text="%d    %s"%[i+1,NAMES[5*page+i].to_upper()]

func play():
	_arrange()
	for i in models.size():
		var a=models[i].find_child("AnimationPlayer",true,false)
		var n=SPECIAL[i] if clip==1 else CLIPS[clip]
		if not a.has_animation(n): n="idle"
		a.get_animation(n).loop_mode=Animation.LOOP_LINEAR
		a.play(n,0.12)
		a.speed_scale=1.0 if n in ["idle","run"] else 0.62

func _process(dt):
	for m in models: m.rotation.y += dt*2*Input.get_axis("ui_left","ui_right")

func portrait(index):
	if boot>=0: models[0].rotation.y=-.28
	boot=-1
	selected=index+5*page if index>=0 else -1
	_arrange()
	if index<0:
		cam.position=Vector3(0,1.22,5.3)
		cam.look_at(Vector3(0,1,0))
		cam.fov=36
	else:
		cam.position=Vector3(models[selected].position.x,1.64,1.32)
		cam.look_at(Vector3(cam.position.x,1.605,0))
		cam.fov=25

func _boot_view(index):
	boot=index
	page=0
	clip=0
	selected=0
	models[0].rotation.y=0
	play()
	var center=models[0].position+Vector3(0,.069,.06)
	var offset=[Vector3(0,.66,.36),Vector3(.79,.08,.13),Vector3(0,-.75,.025)][boot]
	cam.position=center+offset
	cam.look_at(center)
	cam.fov=[31,22,32][boot]

func _input(e):
	if e is InputEventKey and e.pressed and not e.echo:
		if e.keycode>=KEY_0 and e.keycode<=KEY_5: portrait(e.keycode-KEY_1)
		if e.keycode==KEY_TAB:
			page=1-page
			portrait(-1)
			play()
		if e.keycode==KEY_B: _boot_view((boot+1)%3)
		if e.keycode == KEY_ENTER: get_tree().change_scene_to_file("res://game/match/match.tscn")
		if e.keycode==KEY_R:
			if boot>=0: portrait(-1)
			clip=CLIPS.find("run")
			play()
		if e.keycode == KEY_SPACE:
			if boot>=0: portrait(-1)
			clip = (clip+1)%CLIPS.size()
			play()
	if e is InputEventMouseButton and e.pressed:
		if e.button_index==4: cam.fov=max(12,cam.fov-2)
		if e.button_index==5: cam.fov=min(50,cam.fov+2)
	if e is InputEventMouseMotion and e.button_mask:
		for m in models: m.rotation.y+=e.relative.x*0.012

# Reproducible geometry and motion review using the live game materials.
func _study():
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://previews"))
	help.visible=false
	for group in 2:
		page=group
		portrait(-1)
		play()
		await _capture("previews/group-%d"%group)
		for i in 5:
			portrait(i)
			await _capture("previews/"+KITS[selected])
	page=0
	portrait(-1)
	for m in models: m.rotation.y=-.93
	for motion in ["run","kick","jump"]:
		clip=CLIPS.find(motion)
		play()
		for m in models:
			var a=m.find_child("AnimationPlayer",true,false)
			if not a.has_animation(motion): continue
			a.stop()
			a.play(motion,0.)
			a.speed_scale=0.
			a.seek(a.current_animation_length*(.16 if motion=="run" else .37 if motion=="kick" else .5),true)
			a.advance(0.)
		await _capture("previews/"+motion)
