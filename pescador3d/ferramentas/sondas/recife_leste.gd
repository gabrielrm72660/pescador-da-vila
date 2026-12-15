extends SceneTree
const S = preload("res://scripts/salvamento.gd")
var jogo: Node
var q := 0
var cam: Camera3D
const C := Vector3(425.0, 0.0, -530.0)
const VISTAS := [Vector3(32.0, 9.0, 26.0), Vector3(0.0, 38.0, 6.0)]
var k := 0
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
		jogo.barco.global_position = C + Vector3(30.0, 0.0, 34.0)
		for c in root.find_children("*", "CanvasLayer", true, false):
			(c as CanvasLayer).visible = false
		cam = Camera3D.new()
		cam.fov = 55.0
		root.add_child(cam)
	if cam == null or q < 40:
		return false
	cam.current = true
	cam.global_position = C + VISTAS[k]
	cam.look_at(C + Vector3(0, -1.0, 0), Vector3.UP if k == 0 else Vector3.FORWARD)
	if (q - 40) % 5 == 4:
		root.get_viewport().get_texture().get_image().save_png("/tmp/recife_leste_%d.png" % k)
		k += 1
		if k >= VISTAS.size():
			print("FIM")
			quit()
	return false
