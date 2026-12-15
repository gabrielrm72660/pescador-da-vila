extends RefCounted
## TESTE (dez/2026): modelos do Tripo no mundo (reduzidos com ferramentas/reduzir_glb.py, que já grava as normais).
## O PBR do Tripo vem liso demais (rugosidade 0,015 a 0,45: brilho de plástico, a pedra do Quebra-Quilha saía branca);
## o Bruma é guache fosco, então todo modelo carregado por aqui perde os mapas de rugosidade e metal.

## Embaixo d'água: sem sombra (não faz diferença lá embaixo e pesa na passada de sombras) e no grupo que o mar
## esconde quando a água não é clara (Baixa e Média: o mar é opaco e tudo isso seria desenhado à toa).
const GRUPO_SUBMERSO := "so_agua_clara"
static var agua_clara := true

static func submerso(no: Node3D) -> void:
	for g in no.find_children("*", "GeometryInstance3D", true, false):
		(g as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	no.add_to_group(GRUPO_SUBMERSO)
	no.visible = agua_clara

static func carregar(arq: String, metal: float = 0.0) -> Node3D:
	if not ResourceLoader.exists(arq):
		return null
	var no: Node3D = (load(arq) as PackedScene).instantiate()
	fosco(no, metal)
	return no

static func fosco(no: Node, metal: float = 0.0) -> void:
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

## Some de longe (o Godot ainda usa as versões leves da malha antes disso).
static func visivel_ate(no: Node, dist: float) -> void:
	for g in no.find_children("*", "GeometryInstance3D", true, false):
		(g as GeometryInstance3D).visibility_range_end = dist
		(g as GeometryInstance3D).visibility_range_end_margin = dist * 0.1
		(g as GeometryInstance3D).visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
