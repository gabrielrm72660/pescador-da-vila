extends SceneTree
const S = preload("res://scripts/salvamento.gd")
var jogo: Node
var q := 0
func _initialize() -> void:
	S.apagar()
	jogo = (load("res://cenas/Jogo.tscn") as PackedScene).instantiate()
	root.add_child(jogo)
func _process(_d: float) -> bool:
	q += 1
	if q == 5:
		jogo.iniciar_ou_retomar()
	if q == 10:
		var bal: Node3D = jogo.barco.balanceio
		var inv: Transform3D = bal.global_transform.affine_inverse()
		for n in jogo.barco.find_children("*", "GeometryInstance3D", true, false):
			var g: GeometryInstance3D = n
			if not g.is_visible_in_tree():
				continue
			var ab: AABB = g.get_aabb()
			var c: Vector3 = inv * (g.global_transform * ab.get_center())
			if c.z > -2.6 and c.z < -1.4 and absf(c.x) < 1.1 and c.y < 1.4:
				print(g.get_path(), "  centro ", c, "  tam ", ab.size)
		quit()
	return false
