class_name GerenciadorPassageiros
extends Node

signal passageiros_alterados

const PASSAGEIROS_INICIAIS: int = 5
const MIN_NOVOS_PASSAGEIROS: int = 3
const MAX_NOVOS_PASSAGEIROS: int = 10

@export var trem: Trem
@export var jogador: Node3D

var estacoes: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()
var _estacoes_visitadas: Dictionary = {}


func _ready() -> void:
	_rng.randomize()
	call_deferred("_inicializar")


func _inicializar() -> void:
	if not is_instance_valid(trem):
		return

	if not trem.estacao_alcancada.is_connected(_ao_estacao_alcancada):
		trem.estacao_alcancada.connect(_ao_estacao_alcancada)

	_construir_estacoes()
	_distribuir_iniciais()
	passageiros_alterados.emit()


func _construir_estacoes() -> void:
	estacoes.clear()
	_estacoes_visitadas.clear()

	var meios: Array = trem.obter_estacoes_meio()
	for i in range(meios.size()):
		var celula: Vector3i = meios[i]
		estacoes.append({
			"celula": celula,
			"cor": _cor_aleatoria(),
			"pendentes": 0,
			"indice": i,
		})


func _distribuir_iniciais() -> void:
	if estacoes.is_empty():
		return

	var indice := _indice_estacao_mais_proxima()
	estacoes[indice]["pendentes"] = PASSAGEIROS_INICIAIS


func _indice_estacao_mais_proxima() -> int:
	var origem := trem.global_position if is_instance_valid(trem) else Vector3.ZERO
	var melhor := 0
	var melhor_dist := INF

	for i in range(estacoes.size()):
		var pos := trem.posicao_mundo_da_celula(estacoes[i]["celula"])
		var dist := origem.distance_squared_to(pos)
		if dist < melhor_dist:
			melhor_dist = dist
			melhor = i

	return melhor


func _ao_estacao_alcancada(celula: Vector3i) -> void:
	var indice := _indice_por_celula(celula)
	if indice < 0:
		return

	estacoes[indice]["pendentes"] = 0

	if not _estacoes_visitadas.has(celula):
		_estacoes_visitadas[celula] = true
		_gerar_passageiros_aleatorios(indice)

	passageiros_alterados.emit()


func _gerar_passageiros_aleatorios(exceto: int) -> void:
	var candidatos: Array[int] = []
	for i in range(estacoes.size()):
		if i != exceto:
			candidatos.append(i)

	if candidatos.is_empty():
		return

	var quantidade := _rng.randi_range(MIN_NOVOS_PASSAGEIROS, MAX_NOVOS_PASSAGEIROS)
	for _i in range(quantidade):
		var alvo: int = candidatos[_rng.randi_range(0, candidatos.size() - 1)]
		estacoes[alvo]["pendentes"] = int(estacoes[alvo]["pendentes"]) + 1


func _indice_por_celula(celula: Vector3i) -> int:
	for i in range(estacoes.size()):
		if estacoes[i]["celula"] == celula:
			return i
	return -1


func total_pendentes() -> int:
	var total := 0
	for estacao in estacoes:
		total += int(estacao["pendentes"])
	return total


func todos_entregues() -> bool:
	return not estacoes.is_empty() and total_pendentes() == 0


func obter_alvos_pendentes() -> Array[Dictionary]:
	var alvos: Array[Dictionary] = []
	for estacao in estacoes:
		if int(estacao["pendentes"]) > 0:
			alvos.append(estacao)
	return alvos


func _cor_aleatoria() -> Color:
	var matiz := _rng.randf()
	return Color.from_hsv(matiz, 0.65, 0.95)
