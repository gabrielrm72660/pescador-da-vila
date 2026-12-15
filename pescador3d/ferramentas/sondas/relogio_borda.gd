extends SceneTree
## Sonda: a borda de cima do relógio de nós bem de perto, com e sem a placa de papel (o que aparece por cima do latão?)
const S = preload("res://scripts/salvamento.gd")
const Cabine = preload("res://scripts/cabine.gd")
var jogo: Node
var q := 0
var cam: Camera3D
func _initialize() -> void:
	S.apagar()
	jogo = (load("res://cenas/Jogo.tscn") as PackedScene).instantiate()
	root.add_child(jogo)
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
		jogo.clima.atualizar()
		for c in root.find_children("*", "CanvasLayer", true, false):
			(c as CanvasLayer).visible = false
	if q == 30:
		jogo.barco.process_mode = Node.PROCESS_MODE_DISABLED
		cam = Camera3D.new()
		cam.near = 0.005
		cam.fov = 35
		root.add_child(cam)
	if q < 31:
		return false
	var k: int = int(OS.get_environment("ARO")) if OS.get_environment("ARO") != "" else 0
	var s: float = Cabine.PAINEL_ESCALA
	var n: Vector3 = (Cabine.AROS_NORMAL[k] as Vector3).normalized()
	var c: Vector3 = Cabine.PAINEL_POS + (Cabine.AROS_CENTRO[k] as Vector3) * s
	var bal: Transform3D = jogo.barco.balanceio.global_transform
	cam.current = true
	cam.global_position = bal * (Cabine.DESLOCAMENTO + c + n * 0.13)
	cam.look_at(bal * (Cabine.DESLOCAMENTO + c), bal.basis.y)
	var cab: Node = jogo.barco.balanceio.get_node_or_null("Cabine")
	var placa: Node3D = cab.get_node_or_null("Placa%d" % k) if cab != null else null
	if q == 36:
		root.get_viewport().get_texture().get_image().save_png("/tmp/relogios/borda_com.png")
		if placa != null:
			placa.visible = false
		var r: Node3D = cab.get_node_or_null("Relogio%d" % k)
		if r != null:
			r.visible = false
	if q == 41:
		root.get_viewport().get_texture().get_image().save_png("/tmp/relogios/borda_sem.png")
		return true
	return false
