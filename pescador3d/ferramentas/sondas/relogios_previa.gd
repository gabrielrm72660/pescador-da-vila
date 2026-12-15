extends SceneTree
## Sonda: os três relógios do painel da cabine de perto. Saída /tmp/relogios/<prefixo>_*.png (env PREFIXO).
## Vistas: o olho do piloto, e para cada relógio uma de frente (25 cm) e uma rasante de lado (mostra se afunda ou salta).
const S = preload("res://scripts/salvamento.gd")
const Cabine = preload("res://scripts/cabine.gd")
var jogo: Node
var q := 0
var cam: Camera3D
var vistas: Array = []     # [nome, pos local (cabine), alvo local, fov]
var i := 0
var espera := 0
func _initialize() -> void:
	S.apagar()
	jogo = (load("res://cenas/Jogo.tscn") as PackedScene).instantiate()
	root.add_child(jogo)
func _centro(k: int) -> Vector3:
	var s: float = Cabine.PAINEL_ESCALA
	var n: Vector3 = (Cabine.AROS_NORMAL[k] as Vector3).normalized()
	return Cabine.PAINEL_POS + ((Cabine.AROS_CENTRO[k] as Vector3) + n * Cabine.MOSTRADOR_FUNDO) * s
func _process(_d: float) -> bool:
	q += 1
	if q == 5:
		jogo.iniciar_ou_retomar()
	if q >= 8 and q % 4 == 0 and q < 40:
		for n in root.find_children("*", "", true, false):
			if n.has_method("_encerrar") and n.get_script() != null and String(n.get_script().resource_path).ends_with("dialogo.gd"):
				n.call("_encerrar")
	if q == 12:
		jogo.barco.global_position = Vector3(-150.0, 0.0, -80.0)
		jogo.clima.hora = 10.5
		jogo.clima.definir_clima(1)
		jogo.clima.atualizar()
		for c in root.find_children("*", "CanvasLayer", true, false):
			(c as CanvasLayer).visible = false
	if q == 30:
		jogo.barco.process_mode = Node.PROCESS_MODE_DISABLED
		jogo.barco.balanceio.rotation = Vector3.ZERO
		jogo.barco.rotation = Vector3.ZERO
		cam = Camera3D.new()
		cam.near = 0.01
		root.add_child(cam)
		var meio: Vector3 = (_centro(0) + _centro(2)) * 0.5
		vistas.append(["piloto", Cabine.OLHO, meio, 50.0])
		vistas.append(["painel_perto", meio + Vector3(0.0, 0.28, 0.32), meio, 50.0])
		var nomes := ["nos", "rosa", "diesel"]
		for k in 3:
			var c: Vector3 = _centro(k)
			var n: Vector3 = (Cabine.AROS_NORMAL[k] as Vector3).normalized()
			vistas.append([nomes[k] + "_frente", c + n * 0.22, c, 40.0])
			vistas.append([nomes[k] + "_rasante", c + n * 0.045 + Vector3(0.20, 0.0, 0.0), c, 40.0])
	if q < 32 or cam == null:
		return false
	if i >= vistas.size():
		return _depois()
	cam.current = true
	var v: Array = vistas[i]
	var bal: Transform3D = jogo.barco.balanceio.global_transform
	cam.fov = float(v[3])
	cam.global_position = bal * (Cabine.DESLOCAMENTO + (v[1] as Vector3))
	cam.look_at(bal * (Cabine.DESLOCAMENTO + (v[2] as Vector3)), bal.basis.y)
	espera += 1
	if espera >= 5:
		root.get_viewport().get_texture().get_image().save_png("/tmp/relogios/%s_%s.png" % [OS.get_environment("PREFIXO"), v[0]])
		espera = 0
		i += 1
	return false

## Depois das fotos: a bússola girando 90° (o barco vira de uma vez; a rosa atrasa, passa e assenta), quadro a quadro,
## e a vista do piloto à noite (o brilho dos mostradores).
var fase := 0
func _depois() -> bool:
	fase += 1
	var bal: Transform3D = jogo.barco.balanceio.global_transform
	var c: Vector3 = _centro(1)
	var n: Vector3 = (Cabine.AROS_NORMAL[1] as Vector3).normalized()
	if fase <= 34:
		cam.fov = 40.0
		cam.global_position = bal * (Cabine.DESLOCAMENTO + c + n * 0.20)
		cam.look_at(bal * (Cabine.DESLOCAMENTO + c), bal.basis.y)
		if fase == 3:
			jogo.barco.rotation.y += PI * 0.5
		if fase >= 2:
			root.get_viewport().get_texture().get_image().save_png("/tmp/relogios/%s_gira_%02d.png" % [OS.get_environment("PREFIXO"), fase])
		return false
	if fase == 35:
		jogo.clima.hora = 21.0
		jogo.clima.atualizar()
	if fase < 48:
		return false
	cam.fov = 50.0
	var meio: Vector3 = (_centro(0) + _centro(2)) * 0.5
	cam.global_position = bal * (Cabine.DESLOCAMENTO + Cabine.OLHO)
	cam.look_at(bal * (Cabine.DESLOCAMENTO + meio), bal.basis.y)
	if fase == 52:
		root.get_viewport().get_texture().get_image().save_png("/tmp/relogios/%s_piloto_noite.png" % OS.get_environment("PREFIXO"))
		return true
	return false
