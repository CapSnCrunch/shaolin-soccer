extends Node3D
## Match-only atmosphere. The arena owns the environment and directional light.
var sky: ProceduralSkyMaterial
var env: Environment
var sun: DirectionalLight3D
var clouds: ShaderMaterial
var daylight: Dictionary
var storm := 0.0
var drift := 0.0
var rng := RandomNumberGenerator.new()

func setup(arena: Node3D) -> void:
	var world := arena.find_children("*", "WorldEnvironment", false, false)[0] as WorldEnvironment
	sun = arena.find_children("*", "DirectionalLight3D", false, false)[0]
	env = world.environment
	sky = env.sky.sky_material
	daylight = {"top":sky.sky_top_color, "horizon":sky.sky_horizon_color,
		"ground":sky.ground_horizon_color, "ambient":env.ambient_light_energy,
		"fog":env.fog_light_color, "sun":sun.light_energy, "tint":sun.light_color}
	_build_skyline()
	_build_clouds()


func _build_clouds() -> void:
	# Sky stays procedural. A single unlit sheet adds perspective and parallax
	# without requiring a new sky cubemap every frame.
	var field := FastNoiseLite.new()
	field.seed = 6428
	field.frequency = 0.016
	field.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	field.fractal_octaves = 5
	var image := field.get_seamless_image(512, 512)
	image.generate_mipmaps()
	clouds = ShaderMaterial.new()
	clouds.shader = Shader.new()
	clouds.shader.code = """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled;
uniform sampler2D cloud_map : repeat_enable, filter_linear_mipmap;
uniform float drift;
uniform float storm;
varying vec2 place;
void vertex(){place = (MODEL_MATRIX * vec4(VERTEX,1.)).xz;}
void fragment(){
	vec2 uv = place/645.0 + vec2(drift,drift*0.31);
	float body = texture(cloud_map,uv).r;
	float detail = texture(cloud_map,uv*2.8-vec2(drift*0.24,0.21)).r;
	float mass = mix(body,detail,0.24);
	float shape = smoothstep(0.48-storm*0.08,0.68,mass);
	float rim = smoothstep(0.44,0.58,texture(cloud_map,uv-vec2(0.009,0.012)).r);
	ALBEDO = mix(vec3(1.0,0.993,0.964),vec3(0.66,0.78,0.91),rim*shape);
	ALBEDO = mix(ALBEDO,vec3(.078,.121,.202),storm*(.68+.29*shape));
	float haze = 1.0-smoothstep(410.0,900.0,length(place-CAMERA_POSITION_WORLD.xz));
	ALPHA = shape * haze * mix(0.88,0.98,storm);
}"""
	clouds.set_shader_parameter("cloud_map", ImageTexture.create_from_image(image))
	var layer := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(2000,2000)
	layer.mesh = plane
	layer.position.y = 106.0
	layer.material_override = clouds
	layer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(layer)


func _build_skyline() -> void:
	# A seeded ring of glass office blocks with occasional penthouses and masts.
	rng.seed = 4587
	var parts := []
	var palette := [Color("8197a7"),Color("697f96"),Color("7591a5"),Color("9eafbf")]
	for j in 55:
		var angle := TAU * (j+rng.randf_range(-.23,.23))/55.0
		var radius := rng.randf_range(132,174)
		var block := Vector3(cos(angle),0,sin(angle))*radius
		var h := rng.randf_range(21,47) + (20 if j%7==0 else 0)
		var w := rng.randf_range(9,17)
		var d := rng.randf_range(10,16)
		var color: Color = palette[rng.randi_range(0,3)]
		parts.append([block+Vector3.UP*h*.5,Vector3(w,h,d),color])
		parts.append([block+Vector3.UP*h,Vector3(w+.4,.8,d+.4),color.lightened(.12)])
		if j%3!=1:
			parts.append([block+Vector3.UP*(h+2),Vector3(w*.68,4,d*.67),color])
		if j%7==0:
			parts.append([block+Vector3.UP*(h+8),Vector3(.47,12,.47),color])
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = BoxMesh.new()
	mm.instance_count = parts.size()
	for j in parts.size():
		mm.set_instance_transform(j,Transform3D(Basis.IDENTITY.scaled(parts[j][1]),parts[j][0]))
		mm.set_instance_color(j,parts[j][2])
	var city := MultiMeshInstance3D.new()
	city.multimesh = mm
	var mat := ShaderMaterial.new()
	mat.shader = Shader.new()
	mat.shader.code = """
shader_type spatial;
varying vec3 p;
void vertex(){p=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;}
void fragment(){
	vec2 window = fract(vec2((p.x+p.z)/2.3,p.y/3.4));
	float pane = step(.14,window.x)*step(.34,window.y);
	ALBEDO = COLOR.rgb * mix(1.0,.67,pane);
	ROUGHNESS = .69;
}"""
	city.material_override = mat
	city.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(city)


func update_weather(dt: float, sim) -> void:
	var camera := get_viewport().get_camera_3d()
	var cutaway := camera != null and camera.global_position.z < -200
	visible = not cutaway
	var active: bool = sim.p[21].action=="sky" or (sim.owner<0 and sim.last==21 and sim.charge>0)
	drift = fposmod(drift+dt*.0036,100.0)
	clouds.set_shader_parameter("drift",drift)
	var previous := storm
	storm = 0.0 if cutaway else move_toward(storm,1.0 if active else 0.0,dt*(1.5 if active else .88))
	if previous==storm: return
	var dusk := smoothstep(0.0,1.0,storm)
	sky.sky_top_color = daylight.top.lerp(Color("193558"),dusk)
	sky.sky_horizon_color = daylight.horizon.lerp(Color("889cb4"),dusk)
	sky.ground_horizon_color = daylight.ground.lerp(Color("889cb4"),dusk)
	env.fog_light_color = daylight.fog.lerp(Color("8396ac"),dusk)
	env.ambient_light_energy = daylight.ambient*(1.0-.19*dusk)
	sun.light_energy = daylight.sun*(1.0-.38*dusk)
	sun.light_color = daylight.tint.lerp(Color("d7e8ff"),dusk)
	clouds.set_shader_parameter("storm",dusk)
