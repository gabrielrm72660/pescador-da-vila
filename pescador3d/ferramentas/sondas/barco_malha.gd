extends SceneTree
## Sonda (16/12, andar no barco): grava todos os triângulos do barco do jogador (casco, convés, casa do leme, carga e
## a cabine) em coordenadas do barco, para medir o piso e os obstáculos em Python.
## Saída: /tmp/planta/tris.f32 (9 floats por triângulo) e /tmp/planta/tris_nomes.txt (nó de cada faixa).
var jogo: Node
var q := 0

func _initialize() -> void:
	jogo = (load("res://cenas/Jogo.tscn") as PackedScene).instantiate()
	root.add_child(jogo)

func _process(_d: float) -> bool:
	q += 1
	if q == 5:
		var cb: Node = jogo.camera_barco
		for t in 3:
			if cb.cabine:
				break
			cb.alternar()
	if q != 12:
		return false
	var b: Node3D = jogo.barco
	b.rotation = Vector3.ZERO
	var bal: Node3D = b.get_node("Balanceio")
	bal.transform = Transform3D.IDENTITY
	var inv: Transform3D = b.global_transform.affine_inverse()
	DirAccess.make_dir_recursive_absolute("/tmp/planta")
	var f := FileAccess.open("/tmp/planta/tris.f32", FileAccess.WRITE)
	var nomes := FileAccess.open("/tmp/planta/tris_nomes.txt", FileAccess.WRITE)
	var total := 0
	for mi in b.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null or not m.is_visible_in_tree():
			continue
		var caminho := String(m.get_path()).replace(String(b.get_path()), "")
		if caminho.contains("Espuma") or caminho.contains("Esteira") or caminho.contains("Respingo"):
			continue
		var t: Transform3D = inv * m.global_transform
		var conta := 0
		for s in m.mesh.get_surface_count():
			if m.mesh is ArrayMesh and (m.mesh as ArrayMesh).surface_get_primitive_type(s) != Mesh.PRIMITIVE_TRIANGLES:
				continue
			var arr: Array = m.mesh.surface_get_arrays(s)
			var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var idx = arr[Mesh.ARRAY_INDEX]
			var n: int = (idx.size() if idx != null and idx.size() > 0 else v.size())
			for k in n:
				var p: Vector3 = t * v[idx[k] if idx != null and idx.size() > 0 else k]
				f.store_float(p.x)
				f.store_float(p.y)
				f.store_float(p.z)
			conta += n / 3
		if conta > 0:
			nomes.store_line("%d %s" % [conta, caminho])
			total += conta
	f.close()
	nomes.close()
	print("triangulos ", total)
	return true
