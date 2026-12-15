extends SceneTree
## Sonda: 6 fotos do barco novo por fora (câmera livre) e 6 da cabine em primeira pessoa (câmera do jogo).
## Saída em /tmp/previas/fora_N.png e /tmp/previas/cabine_N.png. Env SO=fora|cabine para fazer só uma parte.
const S = preload("res://scripts/salvamento.gd")
var jogo: Node
var q := 0
var cam: Camera3D
var passo := 0
var espera := 0
# (azimute em graus a partir da proa, para boreste +; altura; distância)
const FORA := [Vector3(0, 0, 1)]
const FORA_NAO := [Vector3(35, 2.2, 10.0), Vector3(90, 1.4, 10.5), Vector3(145, 2.8, 10.0), Vector3(180, 2.0, 9.5),
	Vector3(-25, 1.3, 9.0), Vector3(-130, 7.0, 13.0)]
# (giro, inclinação) da câmera da cabine
const DENTRO := [Vector2(0.0, -0.17), Vector2(0.0, -0.55), Vector2(0.95, -0.2), Vector2(-0.95, -0.2),
	Vector2(2.45, -0.25), Vector2(-2.45, -0.25)]

func _initialize() -> void:
	S.apagar()
	DirAccess.make_dir_recursive_absolute("/tmp/previas")
	jogo = (load("res://cenas/Jogo.tscn") as PackedScene).instantiate()
	root.add_child(jogo)

func _fechar_dialogos() -> void:
	for n in root.find_children("*", "", true, false):
		if n.has_method("_encerrar") and n.get_script() != null and String(n.get_script().resource_path).ends_with("dialogo.gd"):
			n.call("_encerrar")

func _process(_d: float) -> bool:
	q += 1
	if q == 5:
		jogo.iniciar_ou_retomar()
	if q >= 8 and q % 4 == 0:
		_fechar_dialogos()
	if q == 12:
		var b: Node3D = jogo.barco
		print("casco tripo: ", b.get("casco_tripo") != null)
		# mar aberto a oeste da vila, com a ilha e as pedras ao fundo
		b.global_position = Vector3(-150.0, 0.0, -80.0)
		b.rotation.y = deg_to_rad(200.0)
		for c in root.find_children("*", "CanvasLayer", true, false):
			(c as CanvasLayer).visible = false
	if q < 40:
		return false
	var so: String = OS.get_environment("SO")
	if passo < FORA.size() and so != "cabine":
		if cam == null:
			cam = Camera3D.new()
			cam.fov = 50.0
			root.add_child(cam)
		cam.current = true
		var b: Node3D = jogo.barco
		var v: Vector3 = FORA[passo]
		var frente: Vector3 = -b.global_transform.basis.z
		var dir: Vector3 = frente.rotated(Vector3.UP, -deg_to_rad(v.x))
		var centro: Vector3 = b.global_position + Vector3(0, 1.3, 0)
		cam.global_position = centro + dir * v.z + Vector3(0, v.y, 0)
		if OS.get_environment("PROA") == "1":
			centro = b.global_transform * Vector3(0, 0.5, -2.8)
			cam.global_position = b.global_transform * Vector3(0.9, 5.5, -4.6)
		cam.look_at(centro, Vector3.UP)
		espera += 1
		if espera >= 4:
			root.get_viewport().get_texture().get_image().save_png("/tmp/previas/fora_%d.png" % passo)
			print("fora ", passo)
			passo += 1
			espera = 0
		return false
	if so == "fora":
		quit()
		return false
	var k: int = passo - (0 if so == "cabine" else FORA.size())
	if k >= DENTRO.size():
		print("FIM")
		quit()
		return false
	var cb: Node = jogo.camera_barco
	cb.current = true
	if not cb.cabine:
		for t in 3:
			if cb.cabine:
				break
			cb.alternar()
	cb.cab_giro = DENTRO[k].x
	cb.cab_incl = DENTRO[k].y
	espera += 1
	if espera >= 6:
		root.get_viewport().get_texture().get_image().save_png("/tmp/previas/cabine_%d.png" % k)
		print("cabine ", k)
		passo += 1
		espera = 0
	return false
