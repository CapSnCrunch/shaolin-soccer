extends RefCounted
## Rest-pose print coordinates travel with the skinned fabric, including the hem.
## One mapped mesh per body type. Only the selected atlas tile varies per player.
static var mapped := {}
static var print_shader: Shader
static var atlas: Texture2D

const PRINT_SHADER = """
shader_type spatial;
render_mode cull_disabled;
uniform sampler2D prints : filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec2 tile;
uniform float width_scale;
uniform bool gold;
uniform float tear=0.;
uniform vec3 skin_tone : source_color;
uniform bool red_kit;
uniform vec3 ink : source_color;

void fragment() {
	vec3 fabric = COLOR.rgb;
	vec3 thread = ink;
	float x = UV.x / width_scale;
	float y = UV.y;
	float z = UV2.x;
	// Looking at the back along +Z, camera right points along -X.
	vec2 panel = vec2(0.5 - x / 0.305, (1.483 - y) / 0.404);
	if (z < 0.0) panel.y = (1.451-y)/0.76;
	if (z > 0.0) {
		// Opposite the small crest. Show only the number on this side.
		panel = vec2(0.5 + (x + 0.092) / 0.101, 0.35 + (1.393 - y) / 0.119);
	}
	vec2 uv = (tile + panel) / vec2(6.0,4.0);
	vec2 dx = dFdx(uv);
	vec2 dy = dFdy(uv);
	float mask = 0.0;
	if (abs(z) > 0.045 && panel.x >= 0.0 && panel.x <= 1.0 &&
			panel.y >= (z > 0.0 ? 0.35 : 0.0) && panel.y <= (z > 0.0 ? 1.0 : 0.34)) {
		mask = textureGrad(prints,uv,dx,dy).r;
		// Maintain contrast on the alternate keeper's dark chest band.
		if (gold && fabric.r < 0.22) {
			thread = vec3(1.0,0.86,0.52);
		}
	}
	ALBEDO = mix(fabric,thread,mask);
	if(tear>0.0 && y>.91 && y<1.509){
		float fray = .022*sin(73.*x+13.*z)+.013*sin(191.*x+22.*y);
		float edge=abs(x)+.12*abs(y-1.29)+fray;
		float reveal=step(edge,tear*.44)*smoothstep(.98,1.03,y+fray);
		// Preserve the waist, gloves and a torn strip across the red kit.
		if(red_kit && abs(y-1.335+.09*x+fray*.32)<.088) reveal=0.;
		float shade=.86+.08*cos(x*28.)+.06*smoothstep(1.15,1.42,y);
		ALBEDO=mix(ALBEDO,skin_tone*shade,reveal);
	}
	ROUGHNESS = 0.92;
}
"""

static func _map_mesh(original: Mesh) -> ArrayMesh:
	var geometry := original.surface_get_arrays(0)
	var positions: PackedVector3Array = geometry[Mesh.ARRAY_VERTEX]
	var xy := PackedVector2Array()
	var depth := PackedVector2Array()
	xy.resize(positions.size())
	depth.resize(positions.size())
	for j in positions.size():
		var v := positions[j]
		xy[j] = Vector2(v.x, v.y)
		depth[j] = Vector2(v.z, 0.0)
	geometry[Mesh.ARRAY_TEX_UV] = xy
	geometry[Mesh.ARRAY_TEX_UV2] = depth
	var result := ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, geometry)
	return result

static func apply(actor: Node, slot: int, kit: String) -> void:
	if slot < 0 or slot >= 22 or kit.begins_with("coach"): return
	var body := actor.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	if not mapped.has(kit):
		mapped[kit] = _map_mesh(body.mesh)
	body.mesh = mapped[kit]
	if print_shader == null:
		print_shader = Shader.new()
		print_shader.code = PRINT_SHADER
		atlas = load("res://assets/textures/kit_print.png")
		if not atlas.has_mipmaps():
			var bitmap := atlas.get_image()
			if bitmap.is_compressed(): bitmap.decompress()
			bitmap.generate_mipmaps()
			atlas = ImageTexture.create_from_image(bitmap)
	var index := slot
	if slot == 0 and kit == "gold": index = 22
	if slot == 0 and kit in ["yellowhair","yellow"]: index = 23
	var cloth := ShaderMaterial.new()
	cloth.shader = print_shader
	cloth.set_shader_parameter("prints", atlas)
	cloth.set_shader_parameter("tile", Vector2(index % 6, floori(index / 6.0)))
	cloth.set_shader_parameter("width_scale", {"heavy":1.28, "red":0.83}.get(kit, 1.0))
	cloth.set_shader_parameter("gold", kit == "gold")
	cloth.set_shader_parameter("ink", Color("fff6df") if kit in ["red","green","black"] else Color("211724"))
	cloth.set_shader_parameter("red_kit",kit=="red")
	cloth.set_shader_parameter("skin_tone",Color({"red":"e2a078","green":"ae785e","gold":"c38e67"}.get(kit,"c68d6b")))
	body.material_override = cloth
	if slot%11==0: actor.set_meta("kit_material",cloth)
