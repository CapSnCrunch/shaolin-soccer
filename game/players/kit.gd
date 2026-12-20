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
// Knit micro-normal XY, occlusion and roughness. The yarn is nonmetallic.
uniform sampler2D knit : filter_linear_mipmap, repeat_enable;
uniform sampler2D complexion : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D dermis : filter_linear_mipmap, repeat_enable;
uniform sampler2D brocade : filter_linear_mipmap, repeat_enable;
uniform bool coach;
uniform bool away;
uniform bool emerald;
uniform bool home;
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
	// Draw continuous yoke edges across the shirt and both sleeve pieces.
	if (round(UV2.y)==1. && (away || emerald)) {
		float d = y - (1.467-.34*abs(x));
		float width = max(.001,fwidth(d));
		vec3 binding = vec3(.70,.76,.75);
		float edge = smoothstep(-width,width,d);
		float braid = 1.-smoothstep(.002,.002+width,abs(d+.012));
		float zip = emerald && z>.045 ? 1.-smoothstep(.004,.006+width,abs(x)) : 0.;
		fabric = mix(fabric,binding,max(zip,max(away ? edge : .14*edge,braid*.88)));
	}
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
	if (!coach && UV2.y < 1.5 && abs(z) > 0.045 && panel.x >= 0.0 && panel.x <= 1.0 &&
			panel.y >= (z > 0.0 ? 0.35 : 0.0) && panel.y <= (z > 0.0 ? 1.0 : 0.34)) {
		mask = textureGrad(prints,uv,dx,dy).r;
		// Maintain contrast on the alternate keeper's dark chest band.
		if (gold && fabric.r < 0.22) {
			thread = vec3(1.0,0.86,0.52);
		}
	}
	ALBEDO = mix(fabric,thread,mask);
	if(UV2.y < 1.5 && tear>0.0 && y>.91 && y<1.509){
		float fray = .022*sin(73.*x+13.*z)+.013*sin(191.*x+22.*y);
		float edge=abs(x)+.12*abs(y-1.29)+fray;
		float reveal=step(edge,tear*.44)*smoothstep(.98,1.03,y+fray);
		// Preserve the waist, gloves and a torn strip across the red kit.
		if(red_kit && abs(y-1.335+.09*x+fray*.32)<.088) reveal=0.;
		float shade=.86+.08*cos(x*28.)+.06*smoothstep(1.15,1.42,y);
		ALBEDO=mix(ALBEDO,skin_tone*shade,reveal);
	}
	// Material IDs come from the generator. Bind coordinates keep the
	// embroidery stationary as the sleeves and waist move independently.
	float part = round(UV2.y);
	vec2 weave_uv = (UV + vec2(.47,.22)*z)*12.;
	vec2 relief = vec2(0.);
	ROUGHNESS = .71;
	if (part==1.) {
		vec4 yarn = texture(knit,weave_uv);
		vec3 silk = texture(brocade,weave_uv*.32).rgb;
		float pattern = home ? silk.r : silk.g;
		float dye = .68+.37*pattern+.15*(yarn.b-.89);
		ALBEDO *= mix(dye,1.,mask);
		AO = mix(yarn.b,1.,mask);
		ROUGHNESS = mix(.56*yarn.a+.33*silk.b,.54,mask);
		relief = (yarn.rg-.5)*.5*(1.-mask);
	} else if (part==2.) {
		weave_uv = UV;
		vec4 skin = texture(dermis,UV);
		vec3 tone = texture(complexion,UV).rgb/vec3(.44,.196,.119);
		ALBEDO *= mix(vec3(1.),clamp(tone,vec3(.15),vec3(1.48)),.68);
		if (away || emerald) {
			vec2 jaw = abs(UV-vec2(.5,.56));
			float beard = (1.-smoothstep(.083,.155,jaw.x))*smoothstep(.565,.62,UV.y+.48*jaw.x);
			beard *= 1.-smoothstep(.684,.73,UV.y);
			ALBEDO *= 1.-vec3(.47,.39,.27)*beard;
		}
		ROUGHNESS = clamp(skin.b,.47,.77);
		relief = (skin.rg-.5)*vec2(.24,-.24);
	} else if (part==3.) {
		// Hair strips carry root-to-tip coordinates. Fade fine fibres at distance.
		float phase = 6.283185*(UV.x*8.+.13*sin(UV.y*13.+UV.x*4.));
		float detail = 1.-smoothstep(.9,3.,fwidth(phase));
		float fibre = sin(phase)*detail;
		ALBEDO *= 1.+.24*fibre;
		ROUGHNESS = .59+.05*fibre-.075*sin(3.14159*UV.y);
		weave_uv = UV;
		relief.x = fibre*.075;
	} else if (part==4.) {
		ROUGHNESS = .27;
	} else if (part==5.) {
		ROUGHNESS = .42;
		relief = (texture(knit,weave_uv*2.).rg-.5)*.12;
	}
	vec3 tangent = dFdx(VERTEX);
	vec3 bitangent = dFdy(VERTEX);
	vec2 du = dFdx(weave_uv);
	vec2 dv = dFdy(weave_uv);
	vec3 t = cross(bitangent,NORMAL)*du.x + cross(NORMAL,tangent)*dv.x;
	vec3 b = cross(bitangent,NORMAL)*du.y + cross(NORMAL,tangent)*dv.y;
	float scale = inversesqrt(max(1e-12,max(dot(t,t),dot(b,b))));
	NORMAL = normalize(NORMAL + scale*(t*relief.x+b*relief.y));
}
"""

static func _map_mesh(original: Mesh) -> ArrayMesh:
	var geometry := original.surface_get_arrays(0)
	var positions: PackedVector3Array = geometry[Mesh.ARRAY_VERTEX]
	var surface: PackedVector2Array = geometry[Mesh.ARRAY_TEX_UV]
	var xy := PackedVector2Array()
	var depth := PackedVector2Array()
	xy.resize(positions.size())
	depth.resize(positions.size())
	for j in positions.size():
		var v := positions[j]
		var part := floorf(surface[j].x*.5)
		xy[j] = surface[j] - Vector2(2.0 * part + 0.25,0.) if part == 2.0 or part == 3.0 else Vector2(v.x,v.y)
		depth[j] = Vector2(v.z,part)
	geometry[Mesh.ARRAY_TEX_UV] = xy
	geometry[Mesh.ARRAY_TEX_UV2] = depth
	var result := ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, geometry)
	return result

static func apply(actor: Node, slot: int, kit: String) -> void:
	if slot < 0 or slot >= 22: return
	var body := actor.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	if body.mesh == mapped.get(kit): return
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
	cloth.set_shader_parameter("home",kit in ["striker","heavy","yellow","yellowhair","red","coachgold"])
	cloth.set_shader_parameter("away",kit=="black")
	cloth.set_shader_parameter("emerald",kit=="green")
	cloth.set_shader_parameter("coach",kit.begins_with("coach"))
	cloth.set_shader_parameter("complexion",preload("res://assets/textures/complexion.png"))
	cloth.set_shader_parameter("dermis",preload("res://assets/textures/dermis.png"))
	cloth.set_shader_parameter("brocade",preload("res://assets/textures/brocade.png"))
	cloth.set_shader_parameter("knit", preload("res://assets/textures/knit.png"))
	cloth.set_shader_parameter("tile", Vector2(index % 6, floori(index / 6.0)))
	cloth.set_shader_parameter("width_scale", {"heavy":1.28, "red":0.83}.get(kit, 1.0))
	cloth.set_shader_parameter("gold", kit == "gold")
	cloth.set_shader_parameter("ink", Color("fff6df") if kit in ["red","green","black"] else Color("211724"))
	cloth.set_shader_parameter("red_kit",kit=="red")
	cloth.set_shader_parameter("skin_tone",Color({"red":"e2a078","green":"ae785e","gold":"c38e67"}.get(kit,"c68d6b")))
	body.material_override = cloth
	if slot%11==0: actor.set_meta("kit_material",cloth)
