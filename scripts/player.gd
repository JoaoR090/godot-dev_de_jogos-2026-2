
class_name Player
extends Node3D

signal inventario_alterado

@export var grid_trilhos: Trilhos
@export var grid_arvores: GridMap
# Raiz que contém os GridMaps dos biomas (nó Biomas da cena principal);
# os mapas são coletados apenas dentro dela, sem varrer a cena inteira.
@export var raiz_biomas: Node3D
@export_range(0, 10, 1) var raio_colocacao: int = 1

@onready var movimento = $MovimentoJogador
@onready var inventario = $InventarioJogador
@onready var construcao = $ConstrucaoTrilhos
@onready var preview = $PreviewTrilhos
@onready var coleta = $ColetaMadeira


func _ready() -> void:
	if not is_instance_valid(grid_trilhos):
		push_error("Atribua o GridMap de trilhos no Player.")
		return

	movimento.jogador = self
	movimento.grid_trilhos = grid_trilhos
	movimento.grid_arvores = grid_arvores
	movimento.coleta = coleta
	var mapas_biomas: Array[GridMap] = _coletar_mapas_biomas()
	movimento.mapas.clear()
	movimento.mapas.append_array(mapas_biomas)

	construcao.jogador = self
	construcao.grid_trilhos = grid_trilhos
	construcao.grid_arvores = grid_arvores
	construcao.inventario = inventario
	construcao.movimento = movimento
	construcao.raio_colocacao = raio_colocacao

	preview.jogador = self
	preview.grid_trilhos = grid_trilhos
	preview.grid_arvores = grid_arvores
	preview.construcao = construcao
	preview.inventario = inventario
	preview.movimento = movimento

	coleta.jogador = self
	coleta.grid_arvores = grid_arvores
	coleta.construcao = construcao
	coleta.inventario = inventario
	coleta.mapas.clear()
	coleta.mapas.append_array(mapas_biomas)

	inventario.inventario_alterado.connect(_notificar_mudanca)
	_notificar_mudanca()


func _physics_process(delta: float) -> void:
	var atordoado: bool = coleta.esta_atordoado()

	if not atordoado:
		movimento.mover_em_grade(delta)
		construcao.colocar_trilho()
		construcao.remover_trilho()

	coleta.atualizar(delta)
	coleta.quebrar_arvore()
	preview.atualizar()


func _unhandled_input(evento: InputEvent) -> void:
	if evento.is_action_pressed("changeNext"):
		inventario.definir_indice(
			posmod(inventario.indice_inventario + 1, 3)
		)

	if evento.is_action_pressed("changePrev"):
		inventario.definir_indice(
			posmod(inventario.indice_inventario - 1, 3)
		)

	if evento.is_action_pressed("next"):
		inventario.girar_trilho(1)

	if evento.is_action_pressed("prev"):
		inventario.girar_trilho(-1)

	if evento.is_action_pressed("1"):
		selecionar_item(0)

	if evento.is_action_pressed("2"):
		selecionar_item(1)

	if evento.is_action_pressed("3"):
		selecionar_item(2)


func selecionar_item(indice: int) -> bool:
	return inventario.selecionar_item(indice)


func definir_item(indice: int, nome_item: String) -> bool:
	return inventario.definir_item(indice, nome_item)


func obter_sentido(indice: int) -> Direcao.Sentido:
	return inventario.obter_sentido(indice)


func obter_eixo(indice: int) -> Direcao.Eixo:
	return inventario.obter_eixo(indice)


# Coleta os GridMaps dos biomas somente sob a raiz exportada (raiz_biomas),
# excluindo o GridMap de trilhos. Raiz vazia ou inválida gera aviso e
# nenhum mapa, em vez de varrer a cena pelo pai.
func _coletar_mapas_biomas() -> Array[GridMap]:
	var mapas: Array[GridMap] = []
	if not is_instance_valid(raiz_biomas):
		push_warning("Atribua a raiz dos biomas (raiz_biomas) no Player.")
		return mapas
	var raiz: Node = raiz_biomas
	for mapa in raiz.find_children("*", "GridMap", true, false):
		if mapa is GridMap and mapa != grid_trilhos:
			mapas.append(mapa as GridMap)
	return mapas


func _notificar_mudanca() -> void:
	inventario_alterado.emit()
	print(
		inventario.item_atual(),
		" ",
		Direcao.nome(inventario.sentido_trilho)
	)
