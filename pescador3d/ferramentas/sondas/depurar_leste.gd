extends SceneTree
const S = preload("res://scripts/salvamento.gd")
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
	if q == 14:
		for c in root.find_children("*", "CanvasLayer", true, false):
			(c as CanvasLayer).visible = false
		var g: Node = jogo.recifes.find_child("RecifedoLeste", true, false)
		var nc := 0
		var npl := 0
		for f in g.get_children():
			if String(f.name).begins_with("Coral"): nc += 1
			if String(f.name).begins_with("Placa"): npl += 1
		print("filhos do leste: ", g.get_child_count(), " corais=", nc, " placas=", npl)
		var mat = jogo.oceano.get("_material")
		if mat != null:
			print("transparencia=", mat.get_shader_parameter("transparencia"))
		print("qualidade=", jogo.graficos.qualidade if jogo.graficos != null else -1)
		jogo.oceano.visible = false
		cam = Camera3D.new()
		cam.fov = 55.0
		root.add_child(cam)
		cam.current = true
		var C := Vector3(425.0, 0.0, -530.0)
		cam.global_position = C + Vector3(17.0, 5.5, 13.0)
		cam.look_at(C + Vector3(0, -2.5, 0), Vector3.UP)
		jogo.barco.global_position = Vector3(300.0, 0.0, -420.0)
	if q == 24:
		root.get_viewport().get_texture().get_image().save_png("/tmp/leste_sem_agua.png")
		print("FIM")
		quit()
	return false
