class_name ColetaMadeira
extends Node3D


const ID_ARVORE: int = 2
const MADEIRA_POR_ARVORE: int = 1
const TEMPO_QUEBRA: float = 0.5
const FRACAO_STUN: float = 0.4
const SFX_QUEBRA: AudioStream = preload("res://assets/sfx/break.wav")

var jogador: Node3D
var grid_arvores: GridMap
var construcao: Node
var inventario: Node
var mapas: Array[GridMap] = []

var _preview: MeshInstance3D
var _audio_quebra: AudioStreamPlayer3D

var _celula_alvo: Vector3i = Vector3i.ZERO
var _grid_alvo: GridMap
var _tem_alvo: bool = false

var _arvore_oculta: bool = false
var _celula_oculta: Vector3i = Vector3i.ZERO
var _orientacao_oculta: int = 0
var _grid_oculto: GridMap
var _item_oculto: int = -1

var _tempo_stun: float = 0.0
var _quebras: Array[Dictionary] = []


func _ready() -> void:
	_preview = _criar_preview()
	_audio_quebra = AudioSfx.criar_player_3d(self, SFX_QUEBRA, -6.0)


func atualizar(delta: float) -> void:
	_atualizar_quebras(delta)

	if _tempo_stun > 0.0:
		_tempo_stun = maxf(0.0, _tempo_stun - delta)
		return

	var alvo_info: Dictionary = {}
	if _pode_interagir():
		alvo_info = _alvo_arvore_interacao()

	if not alvo_info.get("valida", false):
		_restaurar_arvore_oculta()
		_tem_alvo = false
		_atualizar_preview()
		return

	var nova_celula: Vector3i = alvo_info.get("celula", Vector3i.ZERO)
	var novo_grid: GridMap = alvo_info.get("grid")

	if _arvore_oculta and _celula_oculta == nova_celula and _grid_oculto == novo_grid:
		_tem_alvo = true
		_celula_alvo = nova_celula
		_grid_alvo = novo_grid
		_atualizar_preview()
		return

	_restaurar_arvore_oculta()
	_celula_alvo = nova_celula
	_grid_alvo = novo_grid
	_ocultar_arvore(_celula_alvo, _grid_alvo)
	_tem_alvo = true
	_atualizar_preview()


func quebrar_arvore() -> void:
	if esta_atordoado():
		return

	if not _tem_alvo or not _pode_interagir():
		return

	if not Input.is_action_pressed("place"):
		return

	var quebra: Dictionary = {
		"celula": _celula_alvo,
		"orientacao": _orientacao_oculta,
		"tempo": TEMPO_QUEBRA,
		"preview": _preview,
		"grid": _grid_oculto,
		"item": _item_oculto,
	}

	_quebras.append(quebra)
	_arvore_oculta = false
	_tem_alvo = false
	_tempo_stun = TEMPO_QUEBRA * FRACAO_STUN
	_preview = _criar_preview()


func esta_atordoado() -> bool:
	return _tempo_stun > 0.0


func bloqueia_celula(mapa: GridMap, celula: Vector3i) -> bool:
	return _arvore_oculta and _grid_oculto == mapa and _celula_oculta == celula


func _atualizar_quebras(delta: float) -> void:
	for i in range(_quebras.size() - 1, -1, -1):
		var quebra: Dictionary = _quebras[i]
		quebra["tempo"] = quebra["tempo"] - delta

		if quebra["tempo"] <= 0.0:
			_concluir_quebra(quebra)
			_quebras.remove_at(i)
			continue

		_quebras[i] = quebra
		_aplicar_transformacao_preview(quebra)


func _concluir_quebra(quebra: Dictionary) -> void:
	var preview_quebra: MeshInstance3D = quebra["preview"]

	if is_instance_valid(preview_quebra):
		preview_quebra.queue_free()

	var grid: GridMap = quebra.get("grid")
	var celula: Vector3i = quebra.get("celula", Vector3i.ZERO)
	var posicao_mundo: Vector3 = grid.to_global(grid.map_to_local(celula)) if is_instance_valid(grid) else Vector3.ZERO

	inventario.adicionar_madeira(MADEIRA_POR_ARVORE)
	_tocar_quebra(posicao_mundo)


func _aplicar_transformacao_preview(quebra: Dictionary) -> void:
	var preview_quebra: MeshInstance3D = quebra["preview"]

	if not is_instance_valid(preview_quebra):
		return

	var grid: GridMap = quebra.get("grid")
	var item: int = int(quebra.get("item", -1))
	if not is_instance_valid(grid) or grid.mesh_library == null:
		return
	var malha: Mesh = grid.mesh_library.get_item_mesh(item)

	if malha == null:
		return

	preview_quebra.mesh = malha

	var progresso: float = clampf(float(quebra["tempo"]) / TEMPO_QUEBRA, 0.0, 1.0)
	var escala: float = progresso * progresso * (3.0 - 2.0 * progresso)

	preview_quebra.global_transform = _transformacao_preview(
		grid,
		item,
		int(quebra.get("orientacao", 0)),
		quebra.get("celula", Vector3i.ZERO),
		escala
	)
	preview_quebra.visible = true


func _alvo_arvore_interacao() -> Dictionary:
	var alvo: Dictionary = construcao.celula_alvo_interacao()

	if not alvo.get("valida", false):
		return {"valida": false}

	var celula_trilho: Vector3i = alvo.get("celula", Vector3i.ZERO)
	var mundo: Vector3 = construcao.grid_trilhos.to_global(
		construcao.grid_trilhos.map_to_local(celula_trilho)
	)

	if _arvore_oculta and is_instance_valid(_grid_oculto):
		var local_oculta: Vector3 = _grid_oculto.to_local(mundo)
		var cel_oculta_mapa: Vector3i = _grid_oculto.local_to_map(local_oculta)
		var cel_oculta := Vector3i(cel_oculta_mapa.x, 0, cel_oculta_mapa.z)
		if cel_oculta == _celula_oculta:
			return {"valida": true, "celula": _celula_oculta, "grid": _grid_oculto}

	for mapa in _mapas_busca():
		if not is_instance_valid(mapa):
			continue
		var local: Vector3 = mapa.to_local(mundo)
		var celula_mapa: Vector3i = mapa.local_to_map(local)
		var celula := Vector3i(celula_mapa.x, 0, celula_mapa.z)
		if _eh_arvore_item(mapa, mapa.get_cell_item(celula)):
			return {"valida": true, "celula": celula, "grid": mapa}

	return {"valida": false}

func _pode_interagir() -> bool:
	return (
		is_instance_valid(jogador)
		and is_instance_valid(construcao)
		and is_instance_valid(inventario)
		and inventario.usando_mao()
		and jogador.get_viewport().gui_get_hovered_control() == null
	)


func _mapas_busca() -> Array[GridMap]:
	if not mapas.is_empty():
		return mapas
	if is_instance_valid(grid_arvores):
		return [grid_arvores]
	return []


func _eh_arvore_item(mapa: GridMap, item: int) -> bool:
	if item == GridMap.INVALID_CELL_ITEM:
		return false
	var biblioteca := mapa.mesh_library
	if biblioteca == null:
		return item == ID_ARVORE
	var nome := String(biblioteca.get_item_name(item)).to_lower()
	return nome.find("arvore") != -1 or nome.find("pinheiro") != -1 or nome.find("palmeira") != -1 or nome.find("tree") != -1 or nome == "cube_001"


func _tem_arvore_em_grid(mapa: GridMap, celula: Vector3i) -> bool:
	if _arvore_oculta and is_instance_valid(_grid_oculto) and mapa == _grid_oculto and celula == _celula_oculta:
		return true
	return _eh_arvore_item(mapa, mapa.get_cell_item(celula))


func _grid_do_alvo(celula: Vector3i) -> GridMap:
	if _arvore_oculta and is_instance_valid(_grid_oculto) and celula == _celula_oculta:
		return _grid_oculto
	var mundo: Vector3 = construcao.grid_trilhos.to_global(
		construcao.grid_trilhos.map_to_local(celula)
	)
	for mapa in _mapas_busca():
		if not is_instance_valid(mapa):
			continue
		var local: Vector3 = mapa.to_local(mundo)
		var celula_mapa: Vector3i = mapa.local_to_map(local)
		var cel := Vector3i(celula_mapa.x, 0, celula_mapa.z)
		if _eh_arvore_item(mapa, mapa.get_cell_item(cel)):
			return mapa
	for mapa in _mapas_busca():
		if is_instance_valid(mapa):
			return mapa
	return grid_arvores


func _ocultar_arvore(celula: Vector3i, grid: GridMap) -> void:
	if not is_instance_valid(grid):
		return
	_grid_oculto = grid
	_celula_oculta = celula
	_orientacao_oculta = grid.get_cell_item_orientation(celula)
	_item_oculto = grid.get_cell_item(celula)
	_arvore_oculta = true
	grid.set_cell_item(celula, GridMap.INVALID_CELL_ITEM)


func _restaurar_arvore_oculta() -> void:
	if not _arvore_oculta:
		return

	if is_instance_valid(_grid_oculto):
		_grid_oculto.set_cell_item(
			_celula_oculta,
			_item_oculto,
			_orientacao_oculta
		)

	_arvore_oculta = false
	_grid_oculto = null
	_item_oculto = -1


func _criar_preview() -> MeshInstance3D:
	var preview_novo: MeshInstance3D = MeshInstance3D.new()
	preview_novo.name = "PreviewArvore"
	preview_novo.visible = false
	preview_novo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	preview_novo.material_override = _criar_material_preview()

	add_child(preview_novo)
	return preview_novo


func _criar_material_preview() -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(1.0, 0.2, 0.15, 0.45)
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	return material


func _transformacao_preview(grid: GridMap, item: int, orientacao: int, celula: Vector3i, escala: float) -> Transform3D:
	var base: Basis = grid.get_basis_with_orthogonal_index(
		orientacao
	).scaled(Vector3.ONE * escala)
	var transform_item: Transform3D = grid.mesh_library.get_item_mesh_transform(item)

	return (
		grid.global_transform
		* Transform3D(base, grid.map_to_local(celula))
		* transform_item
	)


func _atualizar_preview() -> void:
	if not is_instance_valid(_preview):
		return

	if not _tem_alvo:
		_preview.visible = false
		return

	var grid := _grid_alvo
	if _arvore_oculta and is_instance_valid(_grid_oculto) and _celula_oculta == _celula_alvo:
		grid = _grid_oculto
	if not is_instance_valid(grid) or grid.mesh_library == null:
		_preview.visible = false
		return

	var item := grid.get_cell_item(_celula_alvo)
	if not _eh_arvore_item(grid, item):
		item = _item_oculto if _arvore_oculta and _grid_oculto == grid and _celula_oculta == _celula_alvo else item
	if not _eh_arvore_item(grid, item):
		_preview.visible = false
		return

	var malha: Mesh = grid.mesh_library.get_item_mesh(item)
	if malha == null:
		_preview.visible = false
		return

	_preview.mesh = malha
	var orientacao := grid.get_cell_item_orientation(_celula_alvo)
	if _arvore_oculta and _grid_oculto == grid and _celula_oculta == _celula_alvo:
		orientacao = _orientacao_oculta
	_preview.global_transform = _transformacao_preview(
		grid,
		item,
		orientacao,
		_celula_alvo,
		1.0
	)
	_preview.visible = true


func _tocar_quebra(posicao_mundo: Vector3) -> void:
	if not is_instance_valid(_audio_quebra):
		return

	_audio_quebra.global_position = posicao_mundo
	_audio_quebra.play()
