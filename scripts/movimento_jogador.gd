
extends Node

const VELOCIDADE: float = 20.0
const SFX_PASSO: AudioStream = preload("res://assets/sfx/walkstep.wav")
const VOLUME_PASSO: float = 0.3
const IDS_AGUA := {6: true, 7: true}

var jogador: Node3D
var grid_trilhos: Trilhos
var grid_arvores: GridMap
var coleta: Node
var mapas: Array[GridMap] = []

var _audio_passo: AudioStreamPlayer
var _passos_andados: int = 0

var _movendo_grade: bool = false
var _alvo_grade: Vector3 = Vector3.ZERO

var _obstaculos: Dictionary = {}
var _obstaculos_prontos: bool = false


func mover_em_grade(delta: float) -> void:
	if not is_instance_valid(jogador):
		return

	if not is_instance_valid(grid_trilhos):
		return

	if _movendo_grade:
		jogador.global_position = jogador.global_position.move_toward(
			_alvo_grade,
			VELOCIDADE * delta
		)

		if jogador.global_position.distance_to(_alvo_grade) <= 0.001:
			jogador.global_position = _alvo_grade
			_movendo_grade = false

		return

	var direcao_grade := Vector3i.ZERO

	if Input.is_action_pressed("up"):
		direcao_grade.z -= 1

	if Input.is_action_pressed("down"):
		direcao_grade.z += 1

	if Input.is_action_pressed("left"):
		direcao_grade.x -= 1

	if Input.is_action_pressed("right"):
		direcao_grade.x += 1

	if direcao_grade == Vector3i.ZERO:
		return

	var celula_atual: Vector3i = celula_jogador()
	var celula_alvo: Vector3i = celula_atual + direcao_grade

	if _celula_bloqueada(celula_alvo):
		return

	if direcao_grade.x != 0 and direcao_grade.z != 0:
		if (
			_celula_bloqueada(celula_atual + Vector3i(direcao_grade.x, 0, 0))
			or _celula_bloqueada(celula_atual + Vector3i(0, 0, direcao_grade.z))
		):
			return

	_alvo_grade = grid_trilhos.to_global(
		grid_trilhos.map_to_local(celula_alvo)
	)

	_alvo_grade.y = jogador.global_position.y
	_movendo_grade = true

	_passos_andados += 1
	if _passos_andados % 2 == 0:
		_tocar_passo()


func _tocar_passo() -> void:
	if not is_instance_valid(_audio_passo):
		if not is_instance_valid(jogador):
			return
		_audio_passo = AudioSfx.criar_player(
			jogador,
			SFX_PASSO,
			linear_to_db(VOLUME_PASSO)
		)

	_audio_passo.play()


func _celula_bloqueada(celula: Vector3i) -> bool:
	if estrutura_bloqueia(celula):
		return true

	var mundo: Vector3 = grid_trilhos.to_global(
		grid_trilhos.map_to_local(celula)
	)

	for mapa in _mapas():
		if not is_instance_valid(mapa):
			continue

		var cel_mapa: Vector3i = mapa.local_to_map(mapa.to_local(mundo))
		var cel := Vector3i(cel_mapa.x, 0, cel_mapa.z)
		var item: int = mapa.get_cell_item(cel)
		var abaixo: int = mapa.get_cell_item(cel + Vector3i(0, -1, 0))

		if _eh_agua(mapa, item) or _eh_agua(mapa, abaixo):
			if not grid_trilhos.tem_trilho(celula):
				return true

	return false


func estrutura_bloqueia(celula: Vector3i) -> bool:
	if not _obstaculos_prontos:
		_preparar_obstaculos()

	if grid_trilhos.celula_protegida(celula):
		return true

	var mundo: Vector3 = grid_trilhos.to_global(
		grid_trilhos.map_to_local(celula)
	)

	var dentro: bool = false

	for mapa in _mapas():
		if not is_instance_valid(mapa):
			continue

		var cel_mapa: Vector3i = mapa.local_to_map(mapa.to_local(mundo))
		var cel := Vector3i(cel_mapa.x, 0, cel_mapa.z)

		if _tem_chao(mapa, cel_mapa):
			dentro = true

		if _bloqueia_item(mapa, mapa.get_cell_item(cel)):
			return true

		if _coleta_bloqueia(mapa, cel):
			return true

		if _modelo_bloqueia(mapa, mapa.to_local(mundo)):
			return true

	return not dentro


func _preparar_obstaculos() -> void:
	_obstaculos_prontos = true
	_obstaculos.clear()

	for mapa in _mapas():
		if not is_instance_valid(mapa) or mapa.mesh_library == null:
			continue

		var lista: Array = []
		var biblioteca := mapa.mesh_library

		for item in biblioteca.get_item_list():
			var nome := _nome_item(mapa, item)
			if nome != "pedra" and nome.find("piram") == -1:
				continue

			var malha: Mesh = biblioteca.get_item_mesh(item)
			if malha == null:
				continue

			var caixa: AABB = malha.get_aabb()
			var transform_item: Transform3D = biblioteca.get_item_mesh_transform(item)

			for cel in mapa.get_used_cells_by_item(item):
				var base: Basis = mapa.get_basis_with_orthogonal_index(
					mapa.get_cell_item_orientation(cel)
				)
				var origem := Transform3D(base, mapa.map_to_local(cel)) * transform_item
				lista.append({
					"inversa": origem.affine_inverse(),
					"caixa": caixa,
				})

		_obstaculos[mapa] = lista


func _modelo_bloqueia(mapa: GridMap, local_mundo: Vector3) -> bool:
	var lista: Array = _obstaculos.get(mapa, [])

	for obstaculo in lista:
		var local: Vector3 = obstaculo["inversa"] * local_mundo
		var caixa: AABB = obstaculo["caixa"]

		if (
			local.x >= caixa.position.x
			and local.x <= caixa.position.x + caixa.size.x
			and local.z >= caixa.position.z
			and local.z <= caixa.position.z + caixa.size.z
		):
			return true

	return false


func _bloqueia_item(mapa: GridMap, item: int) -> bool:
	var nome := _nome_item(mapa, item)

	if nome.is_empty():
		return false

	return (
		nome.find("arvore") != -1
		or nome.find("pinheiro") != -1
		or nome.find("palmeira") != -1
		or nome.find("tree") != -1
		or nome == "cube_001"
		or nome.find("pedra") != -1
		or nome.find("rock") != -1
		or nome.find("stone") != -1
		or nome.find("estacao") != -1
		or nome.find("station") != -1
		or nome.find("piram") != -1
	)


func _tem_chao(mapa: GridMap, cel_mapa: Vector3i) -> bool:
	return (
		mapa.get_cell_item(Vector3i(cel_mapa.x, -1, cel_mapa.z))
		!= GridMap.INVALID_CELL_ITEM
	)


func _coleta_bloqueia(mapa: GridMap, cel: Vector3i) -> bool:
	if not is_instance_valid(coleta):
		return false

	return coleta.bloqueia_celula(mapa, cel)


func _eh_agua(mapa: GridMap, item: int) -> bool:
	if item == GridMap.INVALID_CELL_ITEM:
		return false

	if IDS_AGUA.has(item):
		return true

	var nome := _nome_item(mapa, item)
	return nome.find("agua") != -1 or nome.find("water") != -1


func _nome_item(mapa: GridMap, item: int) -> String:
	if item == GridMap.INVALID_CELL_ITEM or mapa.mesh_library == null:
		return ""

	return String(mapa.mesh_library.get_item_name(item)).to_lower()


func _mapas() -> Array[GridMap]:
	if mapas.is_empty() and is_instance_valid(grid_arvores):
		return [grid_arvores]

	return mapas


func celula_jogador() -> Vector3i:
	return grid_trilhos.local_to_map(
		grid_trilhos.to_local(jogador.global_position)
	)
