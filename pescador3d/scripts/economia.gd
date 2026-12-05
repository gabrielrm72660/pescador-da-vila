extends Node

const T = preload("res://scripts/idioma.gd")
## Cotações variáveis e encomendas do mercado local.
## Não altera a definição dos peixes nem as formas do porão.

const CONTRATOS := [
    {"especie": "Tainha", "quantidade": 3, "premio": 70},
    {"especie": "Xaréu", "quantidade": 2, "premio": 90},
    {"especie": "Garoupa", "quantidade": 1, "premio": 130},
    {"especie": "Cavala", "quantidade": 2, "premio": 120},
    {"especie": "Atum", "quantidade": 1, "premio": 200},
    {"especie": "Robalo", "quantidade": 2, "premio": 90},
    {"especie": "Budião", "quantidade": 2, "premio": 70},
    {"especie": "Arabaiana", "quantidade": 1, "premio": 140},
    {"especie": "Peixe-anjo", "quantidade": 2, "premio": 90},
    {"especie": "Namorado", "quantidade": 1, "premio": 140},
]
## v0.6.0: o pedido fixo de certos cais (Maíra, em São Pedro): sempre peixe de lá, e o pedido se renova ao cumprir.
const CONTRATOS_LOCAIS := {
    "Ilha de São Pedro": [
        {"especie": "Cioba", "quantidade": 5, "premio": 380},
        {"especie": "Olho-de-boi", "quantidade": 2, "premio": 300},
        {"especie": "Cioba", "quantidade": 3, "premio": 260},
    ],
}
var indice: int = 0
var indice_local: int = 0
var ilha_atual: String = ""
var contratos_concluidos: int = 0
## v0.9.8: na viagem livre (depois da missão 24), de cada 3 encomendas do mercado uma é rara (pos_historia.gd liga).
var raras_ativas: bool = false
const CONTRATOS_RAROS := [
    {"especie": "Agulhão-vela", "quantidade": 1, "premio": 450, "rara": true},
    {"especie": "Atum", "quantidade": 2, "premio": 480, "rara": true},
    {"especie": "Olho-de-cão", "quantidade": 3, "premio": 380, "rara": true},
    {"especie": "Garoupa", "quantidade": 3, "premio": 420, "rara": true},
    {"especie": "Peixe-lua", "quantidade": 1, "premio": 520, "rara": true},
    {"especie": "Dourado", "quantidade": 3, "premio": 400, "rara": true},
]

## v0.9.12: a encomenda que vale num cais, sem mexer em ilha_atual (o HUD mostra onde entregar).
func contrato_em(nome_ilha: String) -> Dictionary:
    var antes: String = ilha_atual
    ilha_atual = nome_ilha
    var c: Dictionary = atual()
    ilha_atual = antes
    return c

func atual() -> Dictionary:
    var local: Array = CONTRATOS_LOCAIS.get(ilha_atual, [])
    if not local.is_empty():
        return local[posmod(indice_local, local.size())]
    if raras_ativas and posmod(indice, 3) == 2:
        return CONTRATOS_RAROS[posmod(indice / 3, CONTRATOS_RAROS.size())]
    return CONTRATOS[posmod(indice, CONTRATOS.size())]

## Oscilação leve e determinística; sem saltos de cotação a cada atualização do HUD.
func fator_preco(especie: String, hora: float) -> float:
    var indice_especie: int = absi(str(especie).hash()) % 17
    var fase: float = float(indice_especie) * 0.61 + hora * 0.16
    return clampf(1.0 + 0.17 * sin(fase), 0.82, 1.18)

## aberrantes: false = só o peixe comum (a venda de sempre); true = só os aberrantes, pelo preço do homem da capa.
const FATOR_ABERRANTE := 2.6

func valor_porao(porao: Node, cardumes: Node, bonus_ilha: float, hora: float, bonus_especie: Dictionary = {}, aberrantes: bool = false) -> int:
    var total: int = 0
    for item in porao.itens:
        if porao.eh_carga(String(item.especie)):
            continue
        var grau: String = String(item.get("qualidade", "Regular"))
        if (grau == "Aberrante") != aberrantes:
            continue
        var v: int = cardumes.valor(String(item.especie), float(item.peso))
        var fator_grau: float = FATOR_ABERRANTE if grau == "Aberrante" else (1.28 if grau == "Excepcional" else (1.12 if grau == "Boa" else 1.0))
        total += maxi(1, roundi(float(v) * bonus_ilha * float(bonus_especie.get(String(item.especie), 1.0)) * fator_preco(String(item.especie), hora) * fator_grau))
    return total

func quantidade_contrato(porao: Node) -> int:
    var qtd: int = 0
    var especie: String = String(atual().especie)
    for item in porao.itens:
        if String(item.especie) == especie:
            qtd += 1
    return qtd

func premio_venda(porao: Node) -> int:
    var contrato: Dictionary = atual()
    if quantidade_contrato(porao) < int(contrato.quantidade):
        return 0
    var valor: int = int(contrato.premio)
    if CONTRATOS_LOCAIS.has(ilha_atual):
        indice_local += 1
    else:
        indice += 1
    contratos_concluidos += 1
    return valor

func texto_contrato(porao: Node) -> String:
    var contrato: Dictionary = atual()
    var modelo: String = "Encomenda rara: %d %s (%d/%d) · bônus R$ %d" if bool(contrato.get("rara", false)) else "Encomenda: %d %s (%d/%d) · bônus R$ %d"
    return T.t(modelo) % [int(contrato.quantidade), T.t(String(contrato.especie)),
        mini(quantidade_contrato(porao), int(contrato.quantidade)), int(contrato.quantidade), int(contrato.premio)]

func zerar() -> void:
    indice = 0
    indice_local = 0
    contratos_concluidos = 0
