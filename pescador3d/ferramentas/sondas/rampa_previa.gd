extends SceneTree
## Sonda (16/12, estudo da rampa do fundo): fotos fixas da água em volta das ilhas, vista do alto e da altura do barco,
## para comparar o mar antes e depois de trocar o degrau da plataforma por uma rampa.
## Saída: /tmp/rampa/<PREFIXO>/<nome>.png (PREFIXO padrão "antes").
const S = preload("res://scripts/salvamento.gd")
var jogo: Node
var q := 0
var cam: Camera3D
var fotos: Array = []
var i := 0
var espera := 0
var pasta := "/tmp/rampa/antes"

func _initialize() -> void:
	S.apagar()
	if OS.get_environment("PREFIXO") != "":
		pasta = "/tmp/rampa/" + OS.get_environment("PREFIXO")
	DirAccess.make_dir_recursive_absolute(pasta)
	jogo = (load("res://cenas/Jogo.tscn") as PackedScene).instantiate()
	root.add_child(jogo)

func _fechar_dialogos() -> void:
	for n in root.find_children("*", "", true, false):
		if n.has_method("_encerrar") and n.get_script() != null and String(n.get_script().resource_path).ends_with("dialogo.gd"):
			n.call("_encerrar")

func _ilha(nome: String) -> Node3D:
	for il in jogo.ilhas:
		if String(il.nome) == nome:
			return il
	return jogo.ilhas[0]

## Do alto: a câmera fica "acima" (m) e "recuo" (m) para fora da ilha, no rumo "ang" (graus), olhando um ponto
## a "alvo_d" m do centro no mesmo rumo (a beira da plataforma).
func _alto(il: Node3D, ang: float, acima: float, recuo: float, alvo_d: float) -> void:
	var dir := Vector3(cos(deg_to_rad(ang)), 0.0, sin(deg_to_rad(ang)))
	var alvo: Vector3 = il.global_position + dir * alvo_d
	cam.global_position = il.global_position + dir * recuo + Vector3.UP * acima
	cam.look_at(alvo, Vector3.UP)
	jogo.barco.global_position = alvo + dir * 40.0            # o mar acompanha o barco

## Da altura do barco, saindo da ilha: a câmera a "d" m do centro, 3,5 m acima da água, olhando para fora.
func _barco(il: Node3D, ang: float, d: float, olha_ilha: bool) -> void:
	var dir := Vector3(cos(deg_to_rad(ang)), 0.0, sin(deg_to_rad(ang)))
	cam.global_position = il.global_position + dir * d + Vector3.UP * 3.5
	var alvo: Vector3 = il.global_position + dir * (d + (-60.0 if olha_ilha else 120.0))
	alvo.y = -6.0 if not olha_ilha else 4.0
	cam.look_at(alvo, Vector3.UP)
	jogo.barco.global_position = il.global_position + dir * d

func _montar() -> void:
	var vila := _ilha("Vila do Porto")
	var rocas := _ilha("Ilha das Rocas")
	var sp := _ilha("Ilha de São Pedro")
	var atob := _ilha("Ilhota dos Atobás")
	fotos.append(["vila_alto_sul", _alto.bind(vila, 100.0, 210.0, 380.0, 150.0)])
	fotos.append(["vila_alto_leste", _alto.bind(vila, 10.0, 210.0, 380.0, 150.0)])
	fotos.append(["rocas_alto", _alto.bind(rocas, 200.0, 180.0, 320.0, 120.0)])
	fotos.append(["sao_pedro_alto", _alto.bind(sp, 330.0, 200.0, 360.0, 140.0)])
	fotos.append(["atobas_alto", _alto.bind(atob, 45.0, 110.0, 170.0, 50.0)])
	fotos.append(["vila_saindo", _barco.bind(vila, 100.0, 125.0, false)])
	fotos.append(["rocas_saindo", _barco.bind(rocas, 200.0, 95.0, false)])
	fotos.append(["rocas_voltando", _barco.bind(rocas, 200.0, 230.0, true)])

func _process(_d: float) -> bool:
	q += 1
	if q == 5:
		jogo.iniciar_ou_retomar()
	if q >= 8 and q % 4 == 0 and q < 40:
		_fechar_dialogos()
	if q == 12:
		for c in root.find_children("*", "CanvasLayer", true, false):
			(c as CanvasLayer).visible = false
		jogo.clima.hora = 11.0
		jogo.clima.definir_clima(1)
		jogo.clima.atualizar()
		if jogo.get("assombro") != null:
			jogo.assombro.set_process(false)
		jogo.barco.process_mode = Node.PROCESS_MODE_DISABLED
	if q == 39:
		cam = Camera3D.new()
		cam.far = 4000.0
		cam.fov = 55.0
		root.add_child(cam)
		cam.current = true
		_montar()
	if q < 40:
		return false
	if i >= fotos.size():
		print("FIM")
		return true
	var f: Array = fotos[i]
	(f[1] as Callable).call()
	espera += 1
	if espera >= 8:
		root.get_viewport().get_texture().get_image().save_png("%s/%s.png" % [pasta, f[0]])
		print("foto ", f[0])
		espera = 0
		i += 1
	return false
