class_name IndicadoresDirecao
extends Node3D

const RAIO: float = 1.2
const ALTURA: float = 0.35
const ALPHA: float = 0.55
const TAMANHO_FONTE: int = 72

@export var trem: Node3D
@export var passageiros: Node

var _cursores_estacoes: Array[Label3D] = []
var _cursor_trem: Label3D


func _ready() -> void:
	_cursor_trem = _criar_cursor(Color(1.0, 1.0, 1.0, ALPHA))
	_cursor_trem.name = "CursorTrem"
	add_child(_cursor_trem)


func _process(_delta: float) -> void:
	_garantir_cursores_estacoes()
	_atualizar_cursores()


func _garantir_cursores_estacoes() -> void:
	if not is_instance_valid(passageiros) or not ("estacoes" in passageiros):
		return

	var quantidade: int = passageiros.estacoes.size()
	while _cursores_estacoes.size() < quantidade:
		var cursor := _criar_cursor(Color(1, 1, 1, ALPHA))
		cursor.name = "CursorEstacao%d" % _cursores_estacoes.size()
		add_child(cursor)
		_cursores_estacoes.append(cursor)


func _atualizar_cursores() -> void:
	_atualizar_cursor_trem()
	_atualizar_cursores_estacoes()


func _atualizar_cursor_trem() -> void:
	if not is_instance_valid(_cursor_trem):
		return

	if not is_instance_valid(trem):
		_cursor_trem.visible = false
		return

	_posicionar_cursor(_cursor_trem, trem.global_position, Color(1, 1, 1, ALPHA), true)


func _atualizar_cursores_estacoes() -> void:
	if not is_instance_valid(passageiros) or not ("estacoes" in passageiros):
		for cursor in _cursores_estacoes:
			cursor.visible = false
		return

	var lista: Array = passageiros.estacoes
	for i in range(_cursores_estacoes.size()):
		var cursor := _cursores_estacoes[i]
		if i >= lista.size():
			cursor.visible = false
			continue

		var estacao: Dictionary = lista[i]
		var pendentes: int = int(estacao.get("pendentes", 0))
		if pendentes <= 0:
			cursor.visible = false
			continue

		var posicao_alvo: Vector3 = Vector3.ZERO
		if is_instance_valid(trem) and trem.has_method("posicao_mundo_da_celula"):
			posicao_alvo = trem.posicao_mundo_da_celula(estacao.get("celula", Vector3i.ZERO))
		else:
			cursor.visible = false
			continue

		var cor: Color = estacao.get("cor", Color.WHITE)
		cor.a = ALPHA
		_posicionar_cursor(cursor, posicao_alvo, cor, true)


func _posicionar_cursor(cursor: Label3D, alvo: Vector3, cor: Color, visivel: bool) -> void:
	var origem := global_position
	var direcao := alvo - origem
	direcao.y = 0.0

	if direcao.length_squared() < 0.0001:
		cursor.visible = false
		return

	direcao = direcao.normalized()
	cursor.visible = visivel
	cursor.position = Vector3(direcao.x * RAIO, ALTURA, direcao.z * RAIO)
	cursor.modulate = cor

	var angulo := atan2(-direcao.x, -direcao.z)
	cursor.rotation = Vector3(-PI * 0.5, angulo + PI * 0.5, 0.0)


func _criar_cursor(cor: Color) -> Label3D:
	var cursor := Label3D.new()
	cursor.text = ">"
	cursor.font_size = TAMANHO_FONTE
	cursor.modulate = cor
	cursor.outline_size = 4
	cursor.outline_modulate = Color(0, 0, 0, cor.a * 0.5)
	cursor.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	cursor.no_depth_test = true
	cursor.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	cursor.visible = false
	return cursor
