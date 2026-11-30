extends Node
## v0.9.8: o que fazer depois da missão 24 (a "viagem livre").
##  - Recordes: peixe maior que o recorde da espécie no caderno ganha aviso e um bônus pequeno (em qualquer fase).
##  - Encomendas raras: na viagem livre, de cada 3 encomendas do mercado uma é rara (peixe difícil, bônus alto).
##  - Torneio da Vila: na viagem livre, a cada 3 dias tem torneio do maior peixe. Vale o peixe mais pesado pescado
##    no dia; quem atracar na Vila do Porto com ele no porão, antes da meia-noite, e bater a marca do dia, leva o prêmio.
## Fica salvo em salvamento.gd ("pos").

const T = preload("res://scripts/idioma.gd")
const A_CADA := 3                     # dias entre torneios
const BONUS_RECORDE := 25             # R$ por recorde novo (a partir do 2º peixe da espécie)

var jogo: Node
var torneio_pago: int = -1            # dia do último torneio já premiado
var melhor_dia: int = -1              # dia do melhor peixe guardado abaixo
var melhor_especie: String = ""
var melhor_peso: float = 0.0
var _avisou_dia: int = -1

func construir(jogo_: Node) -> void:
	jogo = jogo_
	name = "PosHistoria"

func livre() -> bool:
	return jogo.missoes.terminou()

func dia_de_torneio() -> bool:
	return livre() and int(jogo.clima.dias) % A_CADA == A_CADA - 1

## A marca do dia: o peixe que o povo da Vila já trouxe (sorteado pelo dia, cresce com o tempo de jogo).
func marca_do_dia() -> float:
	var r := RandomNumberGenerator.new()
	r.seed = int(jogo.clima.dias) * 7919 + 17
	var base: float = r.randf_range(9.0, 26.0)
	return snappedf(base + minf(float(jogo.clima.dias) * 0.15, 14.0), 0.1)

func premio() -> int:
	return 150 + roundi(marca_do_dia() * 8.0)

func _process(_d: float) -> void:
	if jogo == null or not bool(jogo.iniciado):
		return
	jogo.economia.raras_ativas = livre()
	if dia_de_torneio() and _avisou_dia != int(jogo.clima.dias) and jogo.clima.hora >= 6.0 and jogo.clima.hora < 17.0:
		_avisou_dia = int(jogo.clima.dias)
		if torneio_pago != int(jogo.clima.dias):
			jogo.interface.aviso(T.t("Hoje tem torneio na Vila do Porto: o maior peixe do dia leva R$ %d. Marca a bater: %.1f kg.") % [premio(), marca_do_dia()])

## Chamado por jogo.gd a cada peixe guardado no porão. antes = o recorde da espécie antes deste peixe.
func pescou(especie: String, peso: float, antes: Dictionary) -> void:
	if int(antes.get("n", 0)) > 0 and peso > float(antes.get("maior", 0.0)) + 0.05:
		jogo.dinheiro += BONUS_RECORDE
		jogo.interface.aviso(T.t("Recorde de %s: %.1f kg (antes %.1f kg). +R$ %d") % [T.t(especie), peso, float(antes.maior), BONUS_RECORDE])
	if dia_de_torneio():
		if melhor_dia != int(jogo.clima.dias):
			melhor_dia = int(jogo.clima.dias)
			melhor_peso = 0.0
			melhor_especie = ""
		if peso > melhor_peso:
			melhor_peso = peso
			melhor_especie = especie

## Chamado ao atracar. Na Vila, em dia de torneio, com o peixe do dia ainda no porão.
func atracou(ilha_nome: String) -> void:
	if not dia_de_torneio() or ilha_nome != "Vila do Porto" or torneio_pago == int(jogo.clima.dias):
		return
	if melhor_dia != int(jogo.clima.dias) or melhor_especie == "":
		jogo.interface.aviso(T.t("Torneio de hoje: ainda não chegou peixe seu. Marca a bater: %.1f kg.") % marca_do_dia())
		return
	if not _no_porao(melhor_especie, melhor_peso):
		jogo.interface.aviso(T.t("O juiz do torneio só pesa peixe que está no porão."))
		return
	if melhor_peso >= marca_do_dia():
		torneio_pago = int(jogo.clima.dias)
		jogo.dinheiro += premio()
		jogo.som.tocar("peixe", -4.0, 1.5)
		jogo.interface.aviso(T.t("Você venceu o torneio da Vila com %s de %.1f kg! Prêmio: R$ %d.") % [T.t(melhor_especie), melhor_peso, premio()])
	else:
		jogo.interface.aviso(T.t("Torneio: seu %s de %.1f kg não bateu a marca de %.1f kg. Ainda dá tempo hoje.") % [T.t(melhor_especie), melhor_peso, marca_do_dia()])

func _no_porao(especie: String, peso: float) -> bool:
	for item in jogo.porao.itens:
		if String(item.especie) == especie and absf(float(item.peso) - peso) < 0.01:
			return true
	return false

## O texto do objetivo no HUD durante a viagem livre.
func texto_objetivo() -> String:
	if dia_de_torneio() and torneio_pago != int(jogo.clima.dias):
		var meu: String = (" · " + T.t("seu: %.1f kg") % melhor_peso) if melhor_dia == int(jogo.clima.dias) and melhor_peso > 0.0 else ""
		return T.t("Torneio na Vila: maior peixe do dia · marca %.1f kg") % marca_do_dia() + meu
	var faltam: int = posmod(A_CADA - 1 - int(jogo.clima.dias), A_CADA)
	if faltam == 0:
		faltam = A_CADA
	return T.t("Pescar, vender e melhorar o barco") + " · " + (T.t("torneio amanhã") if faltam == 1 else T.t("torneio em %d dias") % faltam)

func para_salvar() -> Dictionary:
	return {"torneio_pago": torneio_pago, "melhor_dia": melhor_dia, "melhor_especie": melhor_especie, "melhor_peso": melhor_peso}

func carregar(d: Dictionary) -> void:
	torneio_pago = int(d.get("torneio_pago", -1))
	melhor_dia = int(d.get("melhor_dia", -1))
	melhor_especie = String(d.get("melhor_especie", ""))
	melhor_peso = float(d.get("melhor_peso", 0.0))

func zerar() -> void:
	carregar({})
	_avisou_dia = -1
