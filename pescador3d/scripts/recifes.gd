extends Node3D
## Dois bancos rochosos pouco profundos, em alto-mar, com aproximação navegável.
## Sem novas ilhas: não consome os dois canais de costa do shader atual.
const Ilha = preload("res://scripts/ilha.gd")

const LOCAIS := [
    {"nome": "Recife do Leste", "centro": Vector2(425.0, -530.0), "raio": 22.0, "zona": "recife"},
    {"nome": "Pedras do Quebra-Quilha", "centro": Vector2(-185.0, -35.0), "raio": 17.0, "zona": "recife"},
    {"nome": "Banco das Cavalas", "centro": Vector2(110.0, -720.0), "raio": 52.0, "zona": "banco"},
    {"nome": "Baixo das Garoupas", "centro": Vector2(-72.0, -745.0), "raio": 28.0, "zona": "recife"},
    {"nome": "Canal das Sardinhas", "centro": Vector2(360.0, -100.0), "raio": 62.0, "zona": "banco"},
    # v0.6.0: ao lado do Ilhéu da Agulha (São Pedro). As pedras ficam logo abaixo da água: não aparecem, mas batem no casco.
    {"nome": "Recife da Agulha", "centro": Vector2(-925.0, 335.0), "raio": 30.0, "zona": "recife", "topo": -0.35},
]

func _ready() -> void:
    _criar_rochedos()

func _criar_rochedos() -> void:
    var pedra := StandardMaterial3D.new()
    pedra.albedo_color = Color(0.43, 0.47, 0.45)
    pedra.roughness = 0.98
    # v0.9.11: o disco de fundo (sem luz, embaixo da água) saiu: aparecia chapado nos cavados do temporal. A água clara
    # sobre o recife agora vem do shader do mar (oceano.gd configurar_recifes).
    for local in LOCAIS:
        var nome: String = String(local.nome)
        var c: Vector2 = local.centro
        var raio: float = float(local.raio)
        var grupo := Node3D.new()
        grupo.name = nome.replace(" ", "")
        add_child(grupo)
        if String(local.zona) != "recife":
            continue
        if nome == QUEBRA_QUILHA and _montar_quebra_quilha(grupo, c):
            continue
        if nome == LESTE and _montar_leste(grupo, c):
            continue
        var rng := RandomNumberGenerator.new()
        rng.seed = int(raio * 1000.0)
        var pedras := MultiMesh.new()
        pedras.transform_format = MultiMesh.TRANSFORM_3D
        var esfera := SphereMesh.new()
        esfera.radius = 1.0
        esfera.height = 2.0
        esfera.radial_segments = 8
        esfera.rings = 4
        pedras.mesh = esfera
        pedras.instance_count = 25
        for i in pedras.instance_count:
            var ang: float = rng.randf_range(0.0, TAU)
            var r: float = sqrt(rng.randf()) * raio * 0.83
            var p: Vector2 = c + Vector2.from_angle(ang) * r
            var alt: float = altura_em(Vector3(p.x, 0.0, p.y))
            var e: float = rng.randf_range(0.85, 2.4)
            var forma := Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3(e, e * 0.58, e * 1.1))
            pedras.set_instance_transform(i, Transform3D(forma, Vector3(p.x, alt - 0.7, p.y)))
        var inst := MultiMeshInstance3D.new()
        inst.multimesh = pedras
        inst.material_override = pedra
        grupo.add_child(inst)

const TALUDE_RECIFE := 70.0                   # v0.9.21: largura (m) do talude em volta dos recifes e bancos
var _bordas := PackedFloat32Array()            # _borda_recife de cada LOCAL (refeito se o Quebra-Quilha ou o Leste montarem)
var _bordas_chave := -1

## Até onde vai a saia de 15 m de cada recife (m do centro): o oval do Quebra-Quilha, o mapa do Leste ou 1,8 raio.
func _borda_recife(local: Dictionary) -> float:
    var nome := String(local.nome)
    if nome == QUEBRA_QUILHA and _qq_montado:
        return 40.0
    if nome == LESTE and _leste_montado:
        return LESTE_MAPA_LADO * 0.5
    return float(local.raio) * 1.8

func altura_em(pos: Vector3) -> float:
    var h: float = -99.0
    if _qq_montado:
        h = _altura_quebra_quilha(pos)
    if _leste_montado:
        h = maxf(h, _altura_leste(pos))
    for local in LOCAIS:
        if _qq_montado and String(local.nome) == QUEBRA_QUILHA:
            continue
        if _leste_montado and String(local.nome) == LESTE:
            continue
        var c: Vector2 = local.centro
        var d: float = Vector2(pos.x, pos.z).distance_to(c)
        var raio: float = float(local.raio)
        if d > raio * 1.8:
            continue
        var topo: float = float(local.get("topo", 0.9 if String(local.zona) == "recife" else -4.1))
        var t: float = clampf(d / maxf(raio, 1.0), 0.0, 1.8)
        h = maxf(h, lerpf(topo, -15.0, smoothstep(0.12, 1.30, t)))
    # v0.9.21 (rampa do fundo): em volta de cada recife e banco o fundo desce em talude dos 15 m da saia até o mar
    # aberto (Ilha.fundo_aberto), em vez de cair de uma vez na borda.
    var chave: int = int(_qq_montado) + 2 * int(_leste_montado)
    if _bordas_chave != chave:
        _bordas_chave = chave
        _bordas.clear()
        for local in LOCAIS:
            _bordas.append(_borda_recife(local))
    var p2 := Vector2(pos.x, pos.z)
    for li in LOCAIS.size():
        var c2: Vector2 = LOCAIS[li].centro
        var borda: float = _bordas[li]
        var d2: float = p2.distance_to(c2)
        if d2 > borda + TALUDE_RECIFE or d2 < borda * 0.7:
            continue
        var aberto: float = -Ilha.fundo_aberto(pos.x, pos.z)
        h = maxf(h, lerpf(-15.0, aberto, smoothstep(borda * 0.7, borda + TALUDE_RECIFE, d2)))
    for o in obstaculos:                         # TESTE (15/12): rochedo, naufrágio e farolete da Agulha
        var dx: float = pos.x - float(o[0].x)
        var dz: float = pos.z - float(o[0].y)
        var alcance: float = maxf(o[1].x, o[1].y) + 1.0
        if absf(dx) > alcance or absf(dz) > alcance:
            continue
        var g: float = float(o[2])
        var lx: float = dx * cos(g) - dz * sin(g)          # para o eixo do modelo (rotation.y = g)
        var lz: float = dx * sin(g) + dz * cos(g)
        if absf(lx) < float(o[1].x) and absf(lz) < float(o[1].y):
            h = maxf(h, float(o[3]))
    return h

func bloqueado(pos: Vector3) -> bool:
    return altura_em(pos) > -0.95

func zona_em(pos: Vector3) -> String:
    for local in LOCAIS:
        var c: Vector2 = local.centro
        if Vector2(pos.x, pos.z).distance_to(c) <= float(local.raio) + 45.0:
            return String(local.zona)
    return ""

func pontos_carta() -> Array:
    var itens: Array = []
    for local in LOCAIS:
        itens.append({"nome": String(local.nome), "pos": local.centro, "tipo": String(local.zona), "raio": float(local.raio)})
    return itens


# ===== TESTE (dez/2026): Pedras do Quebra-Quilha com os modelos do Tripo (assets/recifes/, reduzidos com
# ferramentas/reduzir_glb.py). Antes eram 25 esferas cinzas achatadas. Agora: o rochedo central de basalto (pontas de
# até 6,5 m fora d'água), 4 rochedos menores em volta (o mesmo modelo, girado e menor) e a laje logo abaixo da
# superfície (é ela que "quebra a quilha": dá para vê-la pela água clara antes de bater). Um canhão antigo jaz no
# fundo, na beira da laje — o rochedo já afundou navio.
const QUEBRA_QUILHA := "Pedras do Quebra-Quilha"
const DIR_RECIFES := "res://assets/recifes/"
const QQ_GIRO := 0.6                     # rumo do comprimento da laje (rad)
const QQ_LAJE := Vector2(14.0, 9.6)      # meio-comprimento e meia-largura da laje (m), escala 28
const QQ_LAJE_TOPO := -0.55
const QQ_SATELITES := [                  # (ângulo, distância, escala, altura do topo acima da água)
    Vector3(0.4, 10.5, 6.0), Vector3(2.1, 9.0, 4.5), Vector3(3.5, 11.5, 5.5), Vector3(5.0, 8.5, 4.0)]
const QQ_SAT_TOPO := [1.6, 0.6, 2.2, 0.2]
var _qq_montado: bool = false
var _qq_centro := Vector2.ZERO

func _modelo_recife(arquivo: String) -> Node3D:
    if not ResourceLoader.exists(DIR_RECIFES + arquivo):
        return null
    var no: Node3D = (load(DIR_RECIFES + arquivo) as PackedScene).instantiate()
    _fosco(no, 0.35 if arquivo == "canhao.glb" else 0.0)
    return no

## Os mapas PBR do Tripo vêm lisos demais (o do rochedo tem rugosidade 0,015: um espelho que refletia o céu e deixava a
## pedra clara, quase branca). Pedra molhada e guache são foscos: tira o mapa de rugosidade/metal e fixa valores de pedra.
func _fosco(no: Node, metal: float) -> void:
    for mi in no.find_children("*", "MeshInstance3D", true, false):
        var m: MeshInstance3D = mi
        for s in m.mesh.get_surface_count():
            var base: Material = m.get_active_material(s)
            if not (base is StandardMaterial3D):
                continue
            var mat: StandardMaterial3D = base.duplicate()
            mat.roughness_texture = null
            mat.metallic_texture = null
            mat.roughness = 0.9 if metal <= 0.0 else 0.7
            mat.metallic = metal
            mat.metallic_specular = 0.25
            m.set_surface_override_material(s, mat)

## Mapa de alturas assado dos modelos (ferramentas/assar_qq.gd): a colisão segue a laje e os rochedos como eles são.
const QQ_MAPA_LADO := 80.0
const QQ_MAPA_PASSO := 0.5
var _qq_mapa := PackedFloat32Array()
var _qq_n: int = 0

func _carregar_mapa_qq() -> void:
    var arq := DIR_RECIFES + "qq_altura.res"
    if not ResourceLoader.exists(arq):
        return
    var r: Resource = load(arq)
    if r == null or not r.has_meta("alturas"):
        return
    _qq_mapa = r.get_meta("alturas")
    _qq_n = int(r.get_meta("n"))

func _altura_mapa_qq(pos: Vector3) -> float:
    var passo: float = QQ_MAPA_LADO / float(_qq_n)
    var fx: float = (pos.x - _qq_centro.x + QQ_MAPA_LADO * 0.5) / passo - 0.5
    var fz: float = (pos.z - _qq_centro.y + QQ_MAPA_LADO * 0.5) / passo - 0.5
    if fx < 0.0 or fz < 0.0 or fx >= _qq_n - 1 or fz >= _qq_n - 1:
        return -99.0
    var x: int = int(fx)
    var z: int = int(fz)
    var tx: float = fx - x
    var tz: float = fz - z
    var a: float = lerpf(_qq_mapa[z * _qq_n + x], _qq_mapa[z * _qq_n + x + 1], tx)
    var b: float = lerpf(_qq_mapa[(z + 1) * _qq_n + x], _qq_mapa[(z + 1) * _qq_n + x + 1], tx)
    return lerpf(a, b, tz)

func _montar_quebra_quilha(grupo: Node3D, c: Vector2) -> bool:
    var laje := _modelo_recife("laje.glb")
    var rochedo := _modelo_recife("rochedo.glb")
    if laje == null or rochedo == null:
        return false
    _qq_centro = c
    # laje: modelo 1 x 0,239 x 0,688 -> 28 m de comprido; topo logo abaixo da água
    laje.scale = Vector3.ONE * 28.0
    laje.rotation.y = QQ_GIRO
    laje.position = Vector3(c.x, QQ_LAJE_TOPO - 0.239 * 28.0, c.y)
    grupo.add_child(laje)
    # rochedo central: modelo 1 x 0,955 x 0,714 -> 15 m de largura; pontas a 6,5 m acima da água
    rochedo.scale = Vector3.ONE * 15.0
    rochedo.rotation.y = QQ_GIRO + 0.3
    rochedo.position = Vector3(c.x, 6.5 - 0.955 * 15.0, c.y)
    grupo.add_child(rochedo)
    for i in QQ_SATELITES.size():
        var sat := _modelo_recife("rochedo.glb")
        var d: Vector3 = QQ_SATELITES[i]
        sat.scale = Vector3.ONE * d.z
        sat.rotation.y = d.x * 2.3
        var p: Vector2 = c + Vector2.from_angle(QQ_GIRO + d.x) * d.y
        sat.position = Vector3(p.x, float(QQ_SAT_TOPO[i]) - 0.955 * d.z, p.y)
        grupo.add_child(sat)
    var canhao := _modelo_recife("canhao.glb")
    if canhao != null:
        var pc: Vector2 = c + Vector2.from_angle(QQ_GIRO + 2.9) * 15.5
        canhao.scale = Vector3.ONE * 2.6
        canhao.rotation = Vector3(0.12, 1.1, -0.18)      # tombado de lado no fundo
        canhao.name = "Canhao"                           # fica fora do mapa de alturas (está no fundo)
        grupo.add_child(canhao)
        canhao.position = Vector3(pc.x, _altura_formula_qq(Vector3(pc.x, 0.0, pc.y)) - 0.25, pc.y)
    _qq_montado = true
    _carregar_mapa_qq()
    return true

## Fundo do Quebra-Quilha para o barco e a carta: a laje (oval girado) logo abaixo da água, os rochedos por cima e,
## fora da laje, o fundo caindo até 15 m.
func _altura_quebra_quilha(pos: Vector3) -> float:
    if _qq_n > 0:
        return _altura_mapa_qq(pos)
    return _altura_formula_qq(pos)

## Antes do mapa assado: oval aproximado (a laje inteira contava como se estivesse a 0,55 m da superfície).
func _altura_formula_qq(pos: Vector3) -> float:
    var v := Vector2(pos.x, pos.z) - _qq_centro
    if v.length() > 40.0:
        return -99.0
    var l: Vector2 = v.rotated(QQ_GIRO)
    var e: float = sqrt(pow(l.x / QQ_LAJE.x, 2.0) + pow(l.y / QQ_LAJE.y, 2.0))
    var h: float = lerpf(QQ_LAJE_TOPO, -15.0, smoothstep(0.85, 1.9, e))
    var r: float = sqrt(pow(l.x / 6.5, 2.0) + pow(l.y / 4.6, 2.0))
    h = maxf(h, lerpf(6.0, QQ_LAJE_TOPO, smoothstep(0.35, 1.0, r)))
    for i in QQ_SATELITES.size():
        var d: Vector3 = QQ_SATELITES[i]
        var p: Vector2 = Vector2.from_angle(QQ_GIRO + d.x) * d.y
        var rs: float = v.distance_to(p) / (d.z * 0.42)
        h = maxf(h, lerpf(float(QQ_SAT_TOPO[i]), -2.0, smoothstep(0.3, 1.0, rs)))
    return h

# ===== TESTE: pedras com coral e algas espalhadas no raso em volta das ilhas (aparecem pela água clara)
## Os tipos de coral para espalhar: [cena, altura do modelo (para escala 1), escala mínima, máxima].
func _tipos_coral() -> Array:
    var tipos: Array = []
    if ResourceLoader.exists(DIR_RECIFES + "coral.glb"):
        tipos.append([load(DIR_RECIFES + "coral.glb"), 0.52, 2.5, 4.5])
    for t in CORAIS_NOVOS:
        if ResourceLoader.exists(DIR_CORAIS + String(t[0])):
            tipos.append([load(DIR_CORAIS + String(t[0])), float(t[1]), float(t[2]) * 0.8, float(t[2]) * 1.2])
    return tipos

func espalhar_corais(jogo: Node) -> void:
    var tipos: Array = _tipos_coral()
    if tipos.is_empty():
        return
    var rng := RandomNumberGenerator.new()
    rng.seed = 90210
    var grupo := Node3D.new()
    grupo.name = "Corais"
    add_child(grupo)
    var postos := 0
    for ilha in jogo.ilhas:
        var c := Vector2(ilha.centro.x, ilha.centro.z)
        var quer: int = 16 if (ilha == jogo.ilha or bool(ilha.get("corais_cheios"))) else 8   # TESTE (15/12): São Pedro também
        var tentativas := 0
        var nesta := 0
        while nesta < quer and tentativas < 400:
            tentativas += 1
            var p: Vector2 = c + Vector2.from_angle(rng.randf() * TAU) * (float(ilha.raio) * rng.randf_range(0.55, 1.25))
            var fundo: float = jogo.altura_terra(Vector3(p.x, 0.0, p.y))
            if fundo < -6.5:
                continue
            var tipo: Array = tipos[rng.randi() % tipos.size()]
            var esc: float = rng.randf_range(float(tipo[2]), float(tipo[3]))
            if fundo > -(float(tipo[1]) * esc + 0.8):    # o topo do coral fica pelo menos 0,8 m abaixo da água
                continue
            if ilha.tem_cais and Vector2(ilha.cais_ponta.x, ilha.cais_ponta.z).distance_to(p) < 30.0:
                continue
            var m: Node3D = (tipo[0] as PackedScene).instantiate()
            ModelosTripo.visivel_ate(m, 240.0)
            ModelosTripo.submerso(m)
            _fosco(m, 0.0)
            m.scale = Vector3.ONE * esc
            m.rotation.y = rng.randf() * TAU
            m.position = Vector3(p.x, fundo - 0.05 * esc, p.y)
            grupo.add_child(m)
            nesta += 1
            postos += 1
    # alguns em volta da laje do Quebra-Quilha
    if _qq_montado:
        var feitos := 0
        var tent := 0
        while feitos < 5 and tent < 200:
            tent += 1
            var p2: Vector2 = _qq_centro + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(6.0, 15.0)   # em cima da laje (mapa assado)
            var f2: float = altura_em(Vector3(p2.x, 0.0, p2.y))
            var t2: Array = tipos[rng.randi() % tipos.size()]
            var e2: float = rng.randf_range(float(t2[2]), float(t2[3]))
            if f2 > -(float(t2[1]) * e2 + 0.8) or f2 < -9.0:
                continue
            feitos += 1
            var m2: Node3D = (t2[0] as PackedScene).instantiate()
            ModelosTripo.visivel_ate(m2, 240.0)
            ModelosTripo.submerso(m2)
            _fosco(m2, 0.0)
            m2.scale = Vector3.ONE * e2
            m2.rotation.y = rng.randf() * TAU
            m2.position = Vector3(p2.x, f2 - 0.05 * e2, p2.y)
            grupo.add_child(m2)


# ===== TESTE (dez/2026): Recife do Leste com os modelos do Tripo (assets/recifes/corais/). Antes eram 25 esferas cinzas
# (3 aparecendo) sobre nada. Agora: um chão de PLACAS DE RECIFE (areia, cascalho e coral baixo) em três anéis, cada vez
# mais fundo; 4 rochedos pequenos aparecendo no meio, no lugar das esferas; e ~40 colônias espalhadas por cima das placas
# (coral-cérebro, coral-de-fogo, leques-do-mar e esponjas com ouriços), sempre com o topo 0,9 m abaixo da água.
# A colisão vem de um mapa de alturas assado das placas e dos rochedos (ferramentas/assar_leste.gd ->
# assets/recifes/leste_altura.res); os corais ficam fora dele (nascem por cima do mapa e nunca chegam a bater).
# Embaixo d'água tudo só aparece com a água clara (Forward+, Alta e Ultra); some de longe (visibility range).
const ModelosTripo = preload("res://scripts/modelos_tripo.gd")

# ===== TESTE (15/12): a Agulha vira a zona de perigo do mapa ("peixe grande, mar ruim" no diário do Bento).
# O rochedo agulha (Tripo) fica em pé na água, colado no Ilhéu da Agulha, do lado de quem vem de São Pedro; o naufrágio
# (Tripo) está encalhado na borda do Recife da Agulha, de proa para as pedras; o farolete de perigo isolado fica no meio
# do recife (scripts/boias.gd, tipo "farolete"). Os três entram como obstáculos no fundo: o casco bate neles.
const DIR_ILHAS3D := "res://assets/ilhas3d/"
const AGULHA_ILHEU := "Ilhéu da Agulha"
const AGULHA_RECIFE := "Recife da Agulha"
const ROCHEDO_ACIMA := 16.0                  # m acima da água (o ilhéu tem 13,5): a silhueta passa dele
const ROCHEDO_FINO := 0.62                   # o modelo é largo (0,83 × 0,56 da altura); afinado para virar agulha
const ROCHEDO_FOLGA := 9.0                   # m de água entre a pedra e a beira do ilhéu
const ROCHEDO_MEIA := Vector2(0.416, 0.282)  # meia largura e meio fundo do modelo (escala 1)
const NAUFRAGIO_COMP := 18.0                 # m de comprimento (modelo: 1 de comprimento, proa em +Z)
const NAUFRAGIO_MEIA := Vector2(0.176, 0.5)
const NAUFRAGIO_DIST := 13.0                 # m do centro do recife
const NAUFRAGIO_Y := -2.1                    # m: quilha abaixo da água (metade do casco submersa)
const NAUFRAGIO_PROA := 5.0                  # graus: a proa subiu nas pedras
const NAUFRAGIO_ADERNA := 12.0               # graus: adernado
const FAROLETE_RAIO := 1.9                   # m: o pé de concreto do farolete
var obstaculos: Array = []                   # [centro Vector2, meia Vector2 (eixo do modelo), giro, topo acima da água]
var pos_rochedo := Vector2.ZERO
var pos_naufragio := Vector2.ZERO

func montar_agulha(jogo: Node) -> void:
    if OS.get_environment("SEM_AGULHA") == "1":
        return
    var ilheu: Node = null
    for i in jogo.ilhas:
        if String(i.nome) == AGULHA_ILHEU:
            ilheu = i
    var recife: Dictionary = {}
    for l in LOCAIS:
        if String(l.nome) == AGULHA_RECIFE:
            recife = l
    if ilheu == null or recife.is_empty():
        return
    var grupo := Node3D.new()
    grupo.name = "Agulha"
    add_child(grupo)
    var c_ilheu := Vector2(ilheu.centro.x, ilheu.centro.z)
    var c_rec: Vector2 = recife.centro
    # o rochedo: na água rasa colada no ilhéu, do lado de São Pedro (quem chega vê a silhueta na frente do ilhéu)
    var preferida: Vector2 = (Vector2(-1178.0, 141.0) - c_ilheu).normalized()
    var achou := false
    var meia_r: float = ROCHEDO_MEIA.x * ROCHEDO_FINO * (ROCHEDO_ACIMA + 5.0)    # ~ meia largura da base
    for passo in 13:
        for sinal in [1.0, -1.0]:
            if achou or (passo == 0 and sinal < 0.0):
                continue
            var dir: Vector2 = preferida.rotated(deg_to_rad(10.0 * float(passo)) * sinal)
            # sai do ilhéu até achar a beira; a pedra fica depois de uma faixa de água (ROCHEDO_FOLGA + a meia base)
            var beira: float = -1.0
            for r in range(int(ilheu.raio * 0.5), int(ilheu.raio) + 40):
                var q0: Vector2 = c_ilheu + dir * float(r)
                if jogo.altura_terra(Vector3(q0.x, 0.0, q0.y)) < 0.0:
                    beira = float(r)
                    break
            if beira < 0.0:
                continue
            var q: Vector2 = c_ilheu + dir * (beira + ROCHEDO_FOLGA + meia_r)
            var livre := true
            for k in 8:                                         # a base inteira na água
                var qa: Vector2 = q + Vector2.from_angle(TAU * float(k) / 8.0) * meia_r
                if jogo.altura_terra(Vector3(qa.x, 0.0, qa.y)) > -0.6:
                    livre = false
            if livre:
                pos_rochedo = q
                achou = true
    if achou:
        var m: Node3D = ModelosTripo.carregar(DIR_ILHAS3D + "rochedo_agulha.glb")
        if m != null:
            var fora: Vector2 = (pos_rochedo - c_ilheu).normalized()
            var giro: float = atan2(fora.x, fora.y)             # a face larga (+Z do modelo) virada para o mar
            var fundo2: float = jogo.altura_terra(Vector3(pos_rochedo.x, 0.0, pos_rochedo.y))
            var alt: float = ROCHEDO_ACIMA - fundo2 + 0.4         # do fundo até 16 m acima da água
            m.name = "RochedoAgulha"
            m.rotation.y = giro
            m.scale = Vector3(alt * ROCHEDO_FINO, alt, alt * ROCHEDO_FINO)
            m.position = Vector3(pos_rochedo.x, fundo2 - 0.4, pos_rochedo.y)
            ModelosTripo.visivel_ate(m, 1600.0)
            grupo.add_child(m)
            obstaculos.append([pos_rochedo, ROCHEDO_MEIA * alt * ROCHEDO_FINO, giro, 12.0])
    # o naufrágio: na borda do recife, do lado do mar (longe do ilhéu), de proa para as pedras
    var longe_ilheu: Vector2 = (c_rec - c_ilheu).normalized().rotated(deg_to_rad(-55.0))
    pos_naufragio = c_rec + longe_ilheu * NAUFRAGIO_DIST
    var n: Node3D = ModelosTripo.carregar(DIR_ILHAS3D + "naufragio.glb")
    if n != null:
        var proa: Vector2 = (c_rec - pos_naufragio).normalized()
        var giro_n: float = atan2(proa.x, proa.y)                # +Z do modelo (a proa) para o centro do recife
        n.name = "Naufragio"
        n.scale = Vector3.ONE * NAUFRAGIO_COMP
        n.basis = Basis(Vector3.UP, giro_n) * Basis(Vector3.BACK, deg_to_rad(NAUFRAGIO_ADERNA)) * Basis(Vector3.RIGHT, deg_to_rad(-NAUFRAGIO_PROA))
        n.scale = Vector3.ONE * NAUFRAGIO_COMP
        n.position = Vector3(pos_naufragio.x, NAUFRAGIO_Y, pos_naufragio.y)
        ModelosTripo.visivel_ate(n, 1400.0)
        grupo.add_child(n)
        obstaculos.append([pos_naufragio, NAUFRAGIO_MEIA * NAUFRAGIO_COMP, giro_n, 2.0])
    # o pé do farolete (a torre e a luz são de scripts/boias.gd)
    obstaculos.append([c_rec, Vector2(FAROLETE_RAIO, FAROLETE_RAIO), 0.0, 1.0])
const LESTE := "Recife do Leste"
const DIR_CORAIS := "res://assets/recifes/corais/"
const CORAIS_NOVOS := [                       # arquivo, altura do modelo, escala (tamanho real em m), quantos no Leste
    ["coral_cerebro.glb", 0.844, 1.6, 10], ["coral_fogo.glb", 0.973, 1.4, 10],
    ["leques.glb", 1.0, 1.5, 9], ["esponjas.glb", 0.766, 1.4, 11]]
const LESTE_ANEIS := [Vector3(0.0, 1, -3.2), Vector3(5.0, 6, -3.6), Vector3(10.0, 10, -4.4)]   # raio, placas, fundo
const LESTE_ROCHAS := [Vector4(1.5, -1.2, 4.2, 1.3), Vector4(-3.2, 2.6, 3.2, 0.5), Vector4(3.4, 3.9, 2.8, 0.8),
    Vector4(-1.4, -4.6, 3.6, 0.2)]           # x, z (do centro), escala, topo acima da água
const LESTE_MAPA_LADO := 60.0
const LESTE_MAPA_PASSO := 0.5
var _leste_montado := false
var _leste_centro := Vector2.ZERO
var _leste_mapa := PackedFloat32Array()
var _leste_n := 0

func _montar_leste(grupo: Node3D, c: Vector2) -> bool:
    if not ResourceLoader.exists(DIR_CORAIS + "placa_recife.glb"):
        return false
    _leste_centro = c
    var rng := RandomNumberGenerator.new()
    rng.seed = 4251
    for anel in LESTE_ANEIS:
        for i in int(anel.y):
            var ang: float = TAU * float(i) / maxf(anel.y, 1.0) + anel.x * 0.13
            var p: Vector2 = c + Vector2.from_angle(ang) * anel.x
            var placa: Node3D = ModelosTripo.carregar(DIR_CORAIS + "placa_recife.glb")
            placa.name = "Placa"
            placa.scale = Vector3.ONE * 7.5 * rng.randf_range(0.95, 1.1)   # 7,5 m: as vizinhas se sobrepõem
            placa.rotation.y = rng.randf() * TAU
            placa.position = Vector3(p.x, anel.z + rng.randf_range(-0.2, 0.2), p.y)
            ModelosTripo.visivel_ate(placa, 240.0)
            ModelosTripo.submerso(placa)
            grupo.add_child(placa)
    for r in LESTE_ROCHAS:
        var pedra := _modelo_recife("rochedo.glb")
        if pedra == null:
            break
        pedra.name = "Rocha"
        pedra.scale = Vector3.ONE * r.z
        pedra.rotation.y = rng.randf() * TAU
        pedra.position = Vector3(c.x + r.x, r.w - 0.955 * r.z, c.y + r.y)
        grupo.add_child(pedra)
    _leste_montado = true
    _carregar_mapa_leste()
    if _leste_n > 0:
        _espalhar_corais_leste(grupo, rng)
    return true

func _carregar_mapa_leste() -> void:
    var arq := DIR_RECIFES + "leste_altura.res"
    if not ResourceLoader.exists(arq):
        return
    var r: Resource = load(arq)
    if r == null or not r.has_meta("alturas"):
        return
    _leste_mapa = r.get_meta("alturas")
    _leste_n = int(r.get_meta("n"))

func _altura_leste(pos: Vector3) -> float:
    if _leste_n == 0:
        return -99.0
    var passo: float = LESTE_MAPA_LADO / float(_leste_n)
    var fx: float = (pos.x - _leste_centro.x + LESTE_MAPA_LADO * 0.5) / passo - 0.5
    var fz: float = (pos.z - _leste_centro.y + LESTE_MAPA_LADO * 0.5) / passo - 0.5
    if fx < 0.0 or fz < 0.0 or fx >= _leste_n - 1 or fz >= _leste_n - 1:
        return -99.0
    var x: int = int(fx)
    var z: int = int(fz)
    var a: float = lerpf(_leste_mapa[z * _leste_n + x], _leste_mapa[z * _leste_n + x + 1], fx - x)
    var b: float = lerpf(_leste_mapa[(z + 1) * _leste_n + x], _leste_mapa[(z + 1) * _leste_n + x + 1], fx - x)
    return lerpf(a, b, fz - z)

func _espalhar_corais_leste(grupo: Node3D, rng: RandomNumberGenerator) -> void:
    var postos: Array = []                     # Vector3(x, z, raio) dos já postos
    for t in CORAIS_NOVOS:
        var arq: String = DIR_CORAIS + String(t[0])
        if not ResourceLoader.exists(arq):
            continue
        var cena: PackedScene = load(arq)
        var feitos := 0
        var tent := 0
        while feitos < int(t[3]) and tent < 500:
            tent += 1
            var p: Vector2 = _leste_centro + Vector2.from_angle(rng.randf() * TAU) * sqrt(rng.randf()) * 14.0
            var esc: float = float(t[2]) * rng.randf_range(0.8, 1.2)
            var chao: float = _altura_leste(Vector3(p.x, 0.0, p.y))
            if chao < -6.0 or chao + float(t[1]) * esc > -0.9:
                continue
            var raio: float = 0.45 * esc
            var livre := true
            for o in postos:
                if Vector2(o.x, o.y).distance_to(p) < o.z + raio:
                    livre = false
                    break
            if not livre:
                continue
            var m: Node3D = cena.instantiate()
            ModelosTripo.fosco(m)
            ModelosTripo.visivel_ate(m, 200.0)
            ModelosTripo.submerso(m)
            m.name = "Coral"
            m.scale = Vector3.ONE * esc
            m.rotation.y = rng.randf() * TAU
            m.position = Vector3(p.x, chao - 0.08 * esc, p.y)
            grupo.add_child(m)
            postos.append(Vector3(p.x, p.y, raio))
            feitos += 1
