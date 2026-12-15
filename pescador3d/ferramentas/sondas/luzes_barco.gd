extends SceneTree
## Sonda: onde ficam as peças de luz (luz_verde, luz_vermelha, luz_quente) e os holofotes no barco montado.
var jogo: Node
var q := 0
func _initialize() -> void:
	jogo = (load("res://cenas/Jogo.tscn") as PackedScene).instantiate()
	root.add_child(jogo)
func _process(_d: float) -> bool:
	q += 1
	if q < 4:
		return false
	var bal: Node3D = jogo.barco.balanceio
	var inv: Transform3D = bal.global_transform.affine_inverse()
	for mi in bal.find_children("*", "MeshInstance3D", true, false):
		var m: MeshInstance3D = mi
		if m.mesh == null:
			continue
		for i in m.mesh.get_surface_count():
			var mat = m.get_active_material(i)
			var nome: String = String(mat.resource_name) if mat != null else ""
			if nome.begins_with("luz") or nome.contains("lente"):
				var arr = m.mesh.surface_get_arrays(i)
				var a := Vector3(1e9, 1e9, 1e9); var b := -a
				var tf: Transform3D = inv * m.global_transform
				for v in arr[Mesh.ARRAY_VERTEX]:
					var p: Vector3 = tf * v
					a = a.min(p); b = b.max(p)
				print(m.name, " | ", nome, " | min ", a, " max ", b, " emis ", mat.get("emission_enabled"))
	for h in bal.find_children("*", "SpotLight3D", true, false):
		print("spot ", h.name, " ", (inv * h.global_transform).origin)
	print("luz_barco ", jogo.luz_barco.position)
	return true
