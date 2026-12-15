extends SceneTree
## Ferramenta (rodar uma vez, headless): monta as Pedras do Quebra-Quilha com os modelos e grava a altura do topo de
## cada célula de 0,5 m (o ponto mais alto da malha ali) em res://assets/recifes/qq_altura.res. O jogo lê esse mapa
## para a colisão, que assim segue a forma real da laje e dos rochedos, e não mais um oval aproximado.
## uso: godot --headless --path . --script res://ferramentas/assar_qq.gd

const Recifes = preload("res://scripts/recifes.gd")

func _initialize() -> void:
	var r: Node3D = Recifes.new()
	root.add_child(r)
	await process_frame
	var grupo: Node3D = r.get_node("PedrasdoQuebra-Quilha")
	var c: Vector2 = r.get("_qq_centro")
	var lado: float = r.QQ_MAPA_LADO
	var n: int = int(lado / r.QQ_MAPA_PASSO)
	var passo: float = lado / float(n)
	var h := PackedFloat32Array()
	h.resize(n * n)
	h.fill(-15.0)
	var origem := Vector2(c.x - lado * 0.5, c.y - lado * 0.5)
	var tris := 0
	for mi in grupo.find_children("*", "MeshInstance3D", true, false):
		var m: MeshInstance3D = mi
		if String(m.get_path()).contains("Canhao"):
			continue
		var t: Transform3D = m.global_transform
		var faces: PackedVector3Array = m.mesh.get_faces()
		for i in range(0, faces.size(), 3):
			var a: Vector3 = t * faces[i]
			var b: Vector3 = t * faces[i + 1]
			var d: Vector3 = t * faces[i + 2]
			tris += 1
			var x0: int = clampi(int(floor((minf(a.x, minf(b.x, d.x)) - origem.x) / passo)), 0, n - 1)
			var x1: int = clampi(int(floor((maxf(a.x, maxf(b.x, d.x)) - origem.x) / passo)), 0, n - 1)
			var z0: int = clampi(int(floor((minf(a.z, minf(b.z, d.z)) - origem.y) / passo)), 0, n - 1)
			var z1: int = clampi(int(floor((maxf(a.z, maxf(b.z, d.z)) - origem.y) / passo)), 0, n - 1)
			var topo: float = maxf(a.y, maxf(b.y, d.y))
			for zz in range(z0, z1 + 1):
				for xx in range(x0, x1 + 1):
					var k: int = zz * n + xx
					if topo <= h[k]:
						continue
					# altura do triângulo no centro da célula (ou o vértice mais alto, se o triângulo é menor que a célula)
					var p := Vector2(origem.x + (xx + 0.5) * passo, origem.y + (zz + 0.5) * passo)
					var y: float = _altura_tri(p, a, b, d)
					if is_nan(y):
						if x0 == x1 and z0 == z1:
							y = topo
						else:
							continue
					if y > h[k]:
						h[k] = y
	var res := Resource.new()
	res.set_meta("alturas", h)
	res.set_meta("n", n)
	res.set_meta("lado", lado)
	res.set_meta("centro", c)
	var erro := ResourceSaver.save(res, "res://assets/recifes/qq_altura.res")
	var acima := 0
	var bate := 0
	for v in h:
		if v > 0.0: acima += 1
		if v > -0.95: bate += 1
	print("ASSADO tris=%d n=%d erro=%d celulas fora d'agua=%d que batem=%d (%.0f m2)" % [tris, n, erro, acima, bate, bate * passo * passo])
	quit()

func _altura_tri(p: Vector2, a: Vector3, b: Vector3, d: Vector3) -> float:
	var v0 := Vector2(b.x - a.x, b.z - a.z)
	var v1 := Vector2(d.x - a.x, d.z - a.z)
	var v2 := Vector2(p.x - a.x, p.y - a.z)
	var den: float = v0.x * v1.y - v1.x * v0.y
	if absf(den) < 1e-9:
		return NAN
	var u: float = (v2.x * v1.y - v1.x * v2.y) / den
	var w: float = (v0.x * v2.y - v2.x * v0.y) / den
	if u < -0.001 or w < -0.001 or u + w > 1.002:
		return NAN
	return a.y + u * (b.y - a.y) + w * (d.y - a.y)
