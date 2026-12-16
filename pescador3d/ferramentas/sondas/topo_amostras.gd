extends SceneTree
## Sonda (15/12): amostra o relevo do mundo inteiro na área da carta náutica para o mapa topográfico
## (ferramentas/mapa_topografico.py). Grade geral de 4 m + recortes de 1 m em volta de cada ilha e de cada recife/banco.
## Elevação: altura_terra; onde o jogo dá mar aberto (≤ −29,5 m) vale a profundidade da sonda (30 a 52 m).
## Saída em /tmp/topo/: geral.f32, recorte_*.f32 e meta.json (ilhas, cais, faróis, boias, recifes, ruas, casas, trilha).
const ORIGEM := Vector2(-2224.6, -1000.0)
const FIM := Vector2(1324.6, 600.0)
var jogo
var q := 0
func _initialize() -> void:
	jogo = load("res://cenas/Jogo.tscn").instantiate()
	root.add_child(jogo)
func _elev(p: Vector2, ilhas: Array) -> float:
	var pos := Vector3(p.x, 0.0, p.y)
	var h: float = jogo.recifes.altura_em(pos)
	for i in ilhas:
		h = maxf(h, i.altura_em(pos))
	if h <= -29.5:
		h = -jogo.profundidade_em(pos)
	return h
## Até onde o fundo de uma ilha conta (m do centro): v0.9.21, a borda do quadrado mais o talude até o mar aberto.
func _alcance(i: Node) -> float:
	if i.has_method("largura_talude"):
		return float(i.lado) * 0.5 + float(i.largura_talude()) + 10.0
	return float(i.raio) * 2.2 + 40.0
func _grava(nome: String, a: PackedFloat32Array) -> void:
	var f := FileAccess.open("/tmp/topo_hd/%s.f32" % nome, FileAccess.WRITE)
	f.store_buffer(a.to_byte_array())
	f.close()
func _process(_d: float) -> bool:
	q += 1
	if q != 3:
		return false
	var t0 := Time.get_ticks_msec()
	var meta := {"origem": [ORIGEM.x, ORIGEM.y], "fim": [FIM.x, FIM.y], "grade_m": 200.0, "colunas": 18, "linhas": 8,
		"ilhas": [], "locais": [], "boias": [], "recortes": []}
	# geral (4 m)
	var passo: float = float(OS.get_environment("TOPO_PASSO_GERAL")) if OS.get_environment("TOPO_PASSO_GERAL") != "" else 4.0
	var nx: int = int((FIM.x - ORIGEM.x) / passo) + 1
	var nz: int = int((FIM.y - ORIGEM.y) / passo) + 1
	var geral := PackedFloat32Array()
	geral.resize(nx * nz)
	for iz in nz:
		for ix in nx:
			var p := ORIGEM + Vector2(ix, iz) * passo
			var perto: Array = []
			for i in jogo.ilhas:
				if p.distance_to(Vector2(i.centro.x, i.centro.z)) < _alcance(i):
					perto.append(i)
			if perto.is_empty():
				perto = [jogo.ilhas[0]]
			geral[iz * nx + ix] = _elev(p, perto)
	_grava("geral", geral)
	meta["geral"] = {"passo": passo, "nx": nx, "nz": nz}
	print("geral pronto em ", (Time.get_ticks_msec() - t0) / 1000.0, " s")
	# recortes de 1 m
	var caixas: Array = []
	for i in jogo.ilhas:
		# até depois da borda do terreno da ilha (onde a plataforma rasa acaba no degrau para o mar aberto)
		caixas.append([String(i.nome), Vector2(i.centro.x, i.centro.z), maxf(float(i.raio) * 1.9 + 10.0, float(i.lado) * 0.5 + 14.0)])
	for l in jogo.recifes.LOCAIS:
		caixas.append([String(l.nome), l.centro, maxf(float(l.raio) * 2.0 + 10.0, 56.0)])
	var k := 0
	for cx in caixas:
		var c: Vector2 = cx[1]
		var r: float = cx[2]
		var pr: float = float(OS.get_environment("TOPO_PASSO_RECORTE")) if OS.get_environment("TOPO_PASSO_RECORTE") != "" else 1.0
		var n: int = int(r * 2.0 / pr) + 1
		var perto2: Array = []
		for i in jogo.ilhas:
			if c.distance_to(Vector2(i.centro.x, i.centro.z)) < r + _alcance(i):
				perto2.append(i)
		if perto2.is_empty():
			perto2 = [jogo.ilhas[0]]
		var a := PackedFloat32Array()
		a.resize(n * n)
		for iz in n:
			for ix in n:
				a[iz * n + ix] = _elev(c - Vector2(r, r) + Vector2(ix, iz) * pr, perto2)
		_grava("recorte_%d" % k, a)
		meta["recortes"].append({"nome": cx[0], "x0": c.x - r, "z0": c.y - r, "n": n, "passo": pr, "arq": "recorte_%d" % k})
		k += 1
	print("recortes prontos em ", (Time.get_ticks_msec() - t0) / 1000.0, " s")
	for i in jogo.ilhas:
		var d := {"nome": String(i.nome), "x": i.centro.x, "z": i.centro.z, "raio": i.raio, "lado": i.lado, "arquipelago": String(i.get("arquipelago")),
			"cais": [i.cais_inicio.x, i.cais_inicio.z, i.cais_ponta.x, i.cais_ponta.z] if i.tem_cais else [],
			"farol": [i.pos_farol.x, i.pos_farol.y] if i.tem_farol else []}
		var c3: Vector3 = i.centro
		var ruas := []
		for rua in i.mundo.get("ruas", []):
			ruas.append({"tipo": rua.get("tipo", ""), "pts": rua["pts"].map(func(p): return [float(p[0]) + c3.x, float(p[1]) + c3.z])})
		d["ruas"] = ruas
		d["casas"] = i.mundo.get("casas", []).map(func(h): return [float(h["x"]) + c3.x, float(h["z"]) + c3.z, String(h.get("tipo", "casa"))])
		d["trilha"] = i._trilha_farol.map(func(p): return [p.x + c3.x, p.y + c3.z]) if i.get("_trilha_farol") != null else []
		meta["ilhas"].append(d)
	for l in jogo.recifes.LOCAIS:
		meta["locais"].append({"nome": l.nome, "x": l.centro.x, "z": l.centro.y, "raio": l.raio, "zona": l.zona})
	for n2 in jogo.find_children("Boia_*", "Node3D", true, false):
		meta["boias"].append({"nome": String(n2.name), "x": n2.global_position.x, "z": n2.global_position.z})
	var f := FileAccess.open("/tmp/topo_hd/meta.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(meta))
	f.close()
	print("FIM em ", (Time.get_ticks_msec() - t0) / 1000.0, " s")
	return true
