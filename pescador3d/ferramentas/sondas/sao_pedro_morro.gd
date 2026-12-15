extends SceneTree
## Sonda (15/12): o morro de São Pedro de perto — 4 lados do cume, a vista do cais (como o print do Gabriel) e a subida
## da trilha. Fotos em /tmp/sp/<prefixo>_*.png (env PREFIXO, padrão "m").
const S = preload("res://scripts/salvamento.gd")
var jogo: Node
var q := 0
var ilha
var pre := "m"
func _initialize() -> void:
	S.apagar()
	if OS.get_environment("PREFIXO") != "":
		pre = OS.get_environment("PREFIXO")
	jogo = (load("res://cenas/Jogo.tscn") as PackedScene).instantiate()
	root.add_child(jogo)
func _fechar_dialogos() -> void:
	for n in root.find_children("*", "", true, false):
		if n.has_method("_encerrar") and n.get_script() != null and String(n.get_script().resource_path).ends_with("dialogo.gd"):
			n.call("_encerrar")
func cam(pos: Vector3, alvo: Vector3, fov: float = 60.0) -> void:
	var c: Camera3D = jogo.camera_barco
	c.process_mode = Node.PROCESS_MODE_DISABLED
	c.fov = fov
	c.far = 4000.0
	c.global_position = pos
	c.look_at(alvo, Vector3.UP)
func foto(n: String) -> void:
	root.get_viewport().get_texture().get_image().save_png("/tmp/sp/%s_%s.png" % [pre, n])
func h(x: float, z: float) -> float:
	return ilha._altura_local(x - ilha.centro.x, z - ilha.centro.z) + ilha.centro.y
var vistas: Array = []
func _process(_d: float) -> bool:
	q += 1
	if q == 5:
		jogo.iniciar_ou_retomar()
	if q >= 8 and q % 4 == 0 and q < 40:
		_fechar_dialogos()
	if q == 10:
		for i in jogo.ilhas:
			if i.nome == "Ilha de São Pedro":
				ilha = i
		jogo.barco.global_position = Vector3(ilha.cais_ponta.x, 0.0, ilha.cais_ponta.z) + (ilha.cais_ponta - ilha.cais_inicio).normalized() * 25.0
		jogo.clima.definir_clima(0)
		jogo.clima.hora = 15.5
		jogo.clima.atualizar()
		jogo.interface.esconder_hud = true
	if q == 30:
		var e := InputEventKey.new()
		e.pressed = true
		e.physical_keycode = KEY_F1
		jogo._unhandled_input(e)                         # dispensa o tutorial (a caixa tapava as fotos)
	if q == 38:
		jogo.barco.process_mode = Node.PROCESS_MODE_DISABLED
		var pf := Vector3(ilha.pos_farol.x, h(ilha.pos_farol.x, ilha.pos_farol.y), ilha.pos_farol.y)
		for k in 4:
			var a: float = TAU * k / 4.0 + 0.4
			var p := pf + Vector3(cos(a), 0, sin(a)) * 60.0
			p.y = maxf(h(p.x, p.z), 0.0) + 14.0
			vistas.append([p, pf + Vector3(0, 4, 0), 50.0, "lado%d" % k])
		var fora: Vector3 = (ilha.cais_ponta - ilha.cais_inicio).normalized()
		vistas.append([ilha.cais_ponta + fora * 10.0 + Vector3(0, 5, 0), pf + Vector3(0, 8, 0), 28.0, "do_cais"])
		var t: Array = ilha._trilha_farol
		if t.size() > 1:
			var a0: Vector2 = t[0]
			var p0 := Vector3(a0.x + ilha.centro.x, 0, a0.y + ilha.centro.z)
			p0.y = h(p0.x, p0.z) + 5.0
			vistas.append([p0 - (pf - p0).normalized() * 6.0 + Vector3(0, 4, 0), pf, 60.0, "subida"])
		# corais no raso de São Pedro
		var corais: Array = []
		var grupo = jogo.recifes.get_node_or_null("Corais")
		if grupo != null:
			for m in grupo.get_children():
				if Vector2(m.global_position.x - ilha.centro.x, m.global_position.z - ilha.centro.z).length() < ilha.raio * 1.4:
					corais.append(m)
		print("corais em São Pedro: ", corais.size())
		if not corais.is_empty():
			var m0: Node3D = corais[0]
			vistas.append([m0.global_position + Vector3(4, 9, 4), m0.global_position, 55.0, "coral"])
		vistas.append([ilha.centro + Vector3(0, 330, 0.01), ilha.centro, 40.0, "cima"])
	if q >= 40:
		var i: int = (q - 40) / 6
		if i >= vistas.size():
			return true
		var v: Array = vistas[i]
		if (q - 40) % 6 == 0:
			if v[3] == "cima":
				var c: Camera3D = jogo.camera_barco
				c.fov = v[2]
				c.global_position = v[0]
				c.look_at(v[1], Vector3.FORWARD)
			else:
				cam(v[0], v[1], v[2])
		if (q - 40) % 6 == 5:
			foto(v[3])
	return false
