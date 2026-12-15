extends SceneTree
## Sonda: fotos de modelos GLB lado a lado (env ARQS="res://a.glb,res://b.glb", ALT=altura em m de cada um,
## SAIDA=/tmp/glbprev/nome). Foscos como no jogo (ModelosTripo.fosco). Duas vistas: 3/4 de frente e de trás.
const ModelosTripo = preload("res://scripts/modelos_tripo.gd")
var q := 0
var cam: Camera3D
var largura := 0.0
func _initialize() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.62, 0.72, 0.78)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.85, 0.88, 0.92)
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = env
	root.add_child(we)
	var sol := DirectionalLight3D.new()
	sol.rotation_degrees = Vector3(-42, -35, 0)
	sol.light_energy = 1.25
	sol.shadow_enabled = true
	root.add_child(sol)
	var chao := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(400, 400)
	chao.mesh = pm
	var mc := StandardMaterial3D.new()
	mc.albedo_color = Color(0.80, 0.74, 0.60)
	chao.material_override = mc
	root.add_child(chao)
	var alt: float = float(OS.get_environment("ALT")) if OS.get_environment("ALT") != "" else 2.5
	var x := 0.0
	for arq in OS.get_environment("ARQS").split(","):
		var m: Node3D = ModelosTripo.carregar(arq)
		var ab := AABB()
		var primeiro := true
		root.add_child(m)
		for n in m.find_children("*", "MeshInstance3D", true, false):
			var a: AABB = (n as MeshInstance3D).global_transform * (n as MeshInstance3D).get_aabb()
			ab = a if primeiro else ab.merge(a)
			primeiro = false
		var esc: float = alt / maxf(ab.size.y, 0.001)
		m.scale = Vector3.ONE * esc
		var larg: float = maxf(ab.size.x, ab.size.z) * esc
		m.position = Vector3(x + larg * 0.5 - (ab.position.x + ab.size.x * 0.5) * esc, -ab.position.y * esc, -(ab.position.z + ab.size.z * 0.5) * esc)
		print(arq.get_file(), " original ", ab.size, " -> escala ", esc)
		x += larg + alt * 0.4
	largura = x
	cam = Camera3D.new()
	cam.fov = 40
	root.add_child(cam)
func _process(_d: float) -> bool:
	q += 1
	var alt: float = float(OS.get_environment("ALT")) if OS.get_environment("ALT") != "" else 2.5
	var c := Vector3(largura * 0.5, alt * 0.45, 0)
	var dist: float = maxf(largura, alt * 1.6) * 1.25 + alt
	if q == 3:
		cam.global_position = c + Vector3(-0.35, 0.35, 1.0).normalized() * dist
		cam.look_at(c)
	if q == 8:
		root.get_viewport().get_texture().get_image().save_png(OS.get_environment("SAIDA") + "_frente.png")
		cam.global_position = c + Vector3(0.45, 0.4, -1.0).normalized() * dist
		cam.look_at(c)
	if q == 13:
		root.get_viewport().get_texture().get_image().save_png(OS.get_environment("SAIDA") + "_tras.png")
		return true
	return false
