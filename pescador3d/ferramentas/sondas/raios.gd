extends SceneTree
## Sonda: raios à noite no temporal. Dispara a 1800, 450 e 100 m na frente da câmera e fotografa no pico do clarão
## (/tmp/previas_raio/). Mostra quando cada camada do trovão toca (atraso = d/343).
const S = preload("res://scripts/salvamento.gd")
var jogo: Node
var q := 0
var cam
var t0 := 0
var sons_vistos := {}
func _initialize() -> void:
	S.apagar()
	jogo = (load("res://cenas/Jogo.tscn") as PackedScene).instantiate()
	root.add_child(jogo)
func _fechar_dialogos() -> void:
	for n in root.find_children("*", "", true, false):
		if n.has_method("_encerrar") and n.get_script() != null and String(n.get_script().resource_path).ends_with("dialogo.gd"):
			n.call("_encerrar")
func _foto(n: String) -> void:
	root.get_viewport().get_texture().get_image().save_png("/tmp/previas_raio/%s.png" % n)
func _raio_na_frente(d: float) -> void:
	var tp = jogo.tempestade
	tp.disparar(d)
	# põe o raio na frente da câmera (o sorteio é em volta do barco)
	var c: Camera3D = root.get_viewport().get_camera_3d()
	var frente: Vector3 = -c.global_transform.basis.z
	frente.y = 0.0
	frente = frente.normalized().rotated(Vector3.UP, 0.25)
	var antigo: Vector3 = tp._pos
	var novo: Vector3 = jogo.barco.global_position + frente * d
	novo.y = 0.0
	var delta_p: Vector3 = novo - antigo
	for i in tp._caminhos.size():
		var pts: PackedVector3Array = tp._caminhos[i]
		for k in pts.size():
			pts[k] += delta_p
		tp._caminhos[i] = pts
	tp._pos = novo
	tp._dir = frente
	tp._luz.look_at_from_position(novo + Vector3.UP * 500.0, jogo.barco.global_position, Vector3.UP)
	if d < 300.0:
		tp._ponto.global_position = novo + Vector3.UP * 25.0
	t0 = q
func _process(_d: float) -> bool:
	q += 1
	if q == 5:
		jogo.iniciar_ou_retomar()
	if q >= 8 and q % 4 == 0 and q < 60:
		_fechar_dialogos()
	if q == 12:
		cam = jogo.camera_barco
		jogo.barco.global_position = Vector3(-150.0, 0.0, -80.0)
		jogo.barco.rotation.y = deg_to_rad(200.0)
		for c in root.find_children("*", "CanvasLayer", true, false):
			(c as CanvasLayer).visible = false
		if jogo.assombro != null:
			jogo.assombro.set_process(false)
		jogo.clima.hora = 22.0
		jogo.clima.definir_clima(4)
		jogo.clima.atualizar()
		jogo.tempestade._proximo = 9999.0
	if q == 30:
		cam.cabine = false
		cam.giro = 0.0
		cam.elevacao = 0.55
	if q == 40:
		_foto("antes")
	var seq := {45: 1800.0, 75: 450.0, 105: 100.0}
	if seq.has(q):
		_raio_na_frente(seq[q])
		print("raio a %d m: trovão deve chegar em %.2f s" % [seq[q], seq[q] / 343.0])
	for k in seq:
		if q == k + 1:
			_foto("raio_%d" % int(seq[k]))
	if q == 135:
		cam.cabine = true
	if q == 150:
		_raio_na_frente(300.0)
	if q == 151:
		_foto("raio_cabine")
	# camadas de som tocando
	for p in jogo.tempestade.get_children():
		if (p is AudioStreamPlayer or p is AudioStreamPlayer3D) and p.playing and not sons_vistos.has(p):
			sons_vistos[p] = true
			print("  som %s (%s) %.1f dB após %.1f s de jogo" % [p.stream.resource_path.get_file(), p.bus, p.volume_db, (q - t0) * 0.1])
	if q >= 175:
		print("filtro estalo %.0f Hz, reverb wet %.2f" % [jogo.tempestade._filtro.cutoff_hz, jogo.tempestade._reverb.wet])
		return true
	return false
