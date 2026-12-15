extends SceneTree
## Sonda (15/12): Ilha de São Pedro — despeja o relevo (grade de 1 m), ruas, casas, trilha do farol, platô e estruturas
## em /tmp/sp/dados.json e tira fotos: de cima, do mar (como o print do Gabriel) e da subida.
const S = preload("res://scripts/salvamento.gd")
var jogo: Node
var q := 0
var ilha
func _initialize() -> void:
	S.apagar()
	jogo = (load("res://cenas/Jogo.tscn") as PackedScene).instantiate()
	root.add_child(jogo)
func _fechar_dialogos() -> void:
	for n in root.find_children("*", "", true, false):
		if n.has_method("_encerrar") and n.get_script() != null and String(n.get_script().resource_path).ends_with("dialogo.gd"):
			n.call("_encerrar")
func cam(pos: Vector3, alvo: Vector3, fov: float = 60.0) -> void:
	var c: Camera3D = jogo.camera_barco
	c.process_mode = Node.PROCESS_MODE_DISABLED
	c.fov = fov
	c.far = 4000.0
	c.global_position = pos
	if absf((alvo - pos).normalized().y) > 0.99:
		c.look_at(alvo, Vector3.FORWARD)
	else:
		c.look_at(alvo, Vector3.UP)
func foto(n: String) -> void:
	root.get_viewport().get_texture().get_image().save_png("/tmp/sp/%s.png" % n)
func _process(_d: float) -> bool:
	q += 1
	if q == 5:
		jogo.iniciar_ou_retomar()
	if q >= 8 and q % 4 == 0 and q < 40:
		_fechar_dialogos()
	if q == 10:
		for i in jogo.ilhas:
			if i.nome == "Ilha de São Pedro":
				ilha = i
		var c: Vector3 = ilha.centro
		jogo.barco.global_position = Vector3(ilha.cais_ponta.x, 0.0, ilha.cais_ponta.z) + (ilha.cais_ponta - ilha.cais_inicio).normalized() * 25.0
		jogo.clima.definir_clima(0)
		jogo.clima.hora = 11.0
		jogo.clima.atualizar()
		jogo.interface.esconder_hud = true
	if q == 40:
		jogo.barco.process_mode = Node.PROCESS_MODE_DISABLED
		var c: Vector3 = ilha.centro
		var d := {"centro": [c.x, c.z], "cais_inicio": [ilha.cais_inicio.x - c.x, ilha.cais_inicio.z - c.z],
			"cais_ponta": [ilha.cais_ponta.x - c.x, ilha.cais_ponta.z - c.z],
			"plato": [ilha._plato.x, ilha._plato.y, ilha._plato.z, ilha._plato.w], "pos_farol": [ilha.pos_farol.x - c.x, ilha.pos_farol.y - c.z],
			"trilha": ilha._trilha_farol.map(func(p): return [p.x, p.y]),
			"ruas": ilha.mundo.get("ruas", []), "casas": ilha.mundo.get("casas", []), "props": ilha.mundo.get("props", []),
			"ocupado": ilha._ocupado.map(func(o): return [o.x, o.y, o.z])}
		var est := []
		for n in ilha.find_children("*", "Node3D", true, false):
			if String(n.name).begins_with("Estrutura") or String(n.name).to_lower().contains("oratorio") or String(n.name).to_lower().contains("balanca") or String(n.name).to_lower().contains("redeiro"):
				est.append([String(n.name), n.global_position.x - c.x, n.global_position.z - c.z])
		d["estruturas"] = est
		var grade := []
		for iz in range(-115, 116):
			var linha := []
			for ix in range(-115, 116):
				linha.append(snappedf(ilha._altura_local(float(ix), float(iz)), 0.01))
			grade.append(linha)
		d["grade"] = grade
		var f := FileAccess.open("/tmp/sp/dados.json", FileAccess.WRITE)
		f.store_string(JSON.stringify(d))
		f.close()
		print("cais ", d["cais_inicio"], " farol ", d["pos_farol"], " plato ", d["plato"], " trilha ", d["trilha"].size(), " ruas ", d["ruas"].size(), " casas ", d["casas"].size(), " est ", est)
		cam(c + Vector3(0, 330, 0.01), c, 40.0)
	if q == 46:
		foto("cima")
		var pf := Vector3(ilha.pos_farol.x, 0.0, ilha.pos_farol.y)
		var cp: Vector3 = ilha.cais_ponta
		var fora: Vector3 = (ilha.cais_ponta - ilha.cais_inicio).normalized()
		cam(cp + fora * 40.0 + Vector3(0, 6, 0), pf + Vector3(0, 25, 0), 45.0)
	if q == 52:
		foto("do_mar")
		var fora2: Vector3 = (ilha.cais_ponta - ilha.cais_inicio).normalized()
		var lado2 := Vector3(-fora2.z, 0, fora2.x)
		cam(ilha.cais_ponta + fora2 * 70.0 + lado2 * 60.0 + Vector3(0, 25, 0), ilha.cais_inicio - fora2 * 40.0, 55.0)
	if q == 58:
		foto("vila_obliqua")
		var pf2 := Vector3(ilha.pos_farol.x, ilha._plato.z + ilha.centro.y, ilha.pos_farol.y)
		var fora3: Vector3 = (ilha.cais_ponta - ilha.cais_inicio).normalized()
		cam(pf2 + fora3 * 45.0 + Vector3(0, 30, 0), ilha.cais_inicio - fora3 * 10.0, 60.0)
	if q == 64:
		foto("do_farol")
		return true
	return false
