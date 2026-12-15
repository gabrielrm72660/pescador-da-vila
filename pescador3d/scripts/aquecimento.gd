extends Node3D
## v0.9.9: "aquecer" os shaders na tela inicial. A placa de vídeo compila cada material (pipeline) na primeira vez
## que ele aparece; no jogo isso dava trancos de ~140 ms ao sair do cais (respingo da proa, chuva, vultos...).
## Aqui, enquanto a tela inicial passeia pela vila, cópias pequenas desses efeitos ficam alguns quadros bem na frente
## da câmera (atrás do menu, quase invisíveis) e depois somem. O desenho real usa os mesmos materiais, já compilados.
## Recomendação da documentação do Godot ("Reducing stutter from shader compilations": warm up effects).

const QUADROS := 12
var _jogo: Node
var _q: int = 0

func preparar(jogo: Node) -> void:
	_jogo = jogo
	name = "Aquecimento"
	# partículas que só emitem durante o jogo: respingos do barco, chuva, baleias, golfinhos
	for no in jogo.find_children("*", "CPUParticles3D", true, false):
		var p: CPUParticles3D = no as CPUParticles3D
		if p == null or p.mesh == null:
			continue
		var c := p.duplicate() as CPUParticles3D
		c.local_coords = true
		c.emitting = true
		c.one_shot = false
		c.preprocess = 0.5
		c.amount = mini(c.amount, 8)
		c.scale_amount_min *= 0.05
		c.scale_amount_max *= 0.05
		c.emission_box_extents *= 0.01
		c.initial_velocity_min = 0.0
		c.initial_velocity_max = 0.01
		c.gravity = Vector3.ZERO
		add_child(c)
	if jogo.get("tempestade") != null:              # TESTE (14/12): o material do raio
		jogo.tempestade.aquecer(self)
	# vultos da bruma (os três barcos destruídos e o do Bento)
	if jogo.get("fantasmas") != null:
		var f: Node = jogo.fantasmas
		var barcos: Array = [f._construir_barco_fantasma(true), f._construir_barco_fantasma(false)]
		barcos[1].free()                               # só para carregar as texturas; agora um de cada
		barcos.remove_at(1)
		for d in f._tex_vultos:
			barcos.append(f._construir_destrocado(d))
		for k in barcos.size():
			var v: Node3D = barcos[k]
			for m in v.find_children("*", "MeshInstance3D", true, false):
				var mat = (m as MeshInstance3D).material_override
				if mat is StandardMaterial3D:
					(mat as StandardMaterial3D).albedo_color.a = 0.5
			v.position = Vector3(k * 0.02, 0.0, 0.0)
			v.scale = Vector3.ONE * 0.004
			add_child(v)

func _process(_d: float) -> void:
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam != null:
		# atrás dos botões da tela inicial (lado esquerdo, embaixo), pequeno: ninguém vê
		global_transform = cam.global_transform.translated_local(Vector3(-1.1, -0.35, -2.5))
	_q += 1
	if _q >= QUADROS:
		queue_free()
