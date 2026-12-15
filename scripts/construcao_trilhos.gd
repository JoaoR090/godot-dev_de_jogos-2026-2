
extends Node

const SFX_COLOCACAO: AudioStream = preload("res://assets/sfx/place.wav")
const IDS_AGUA := {6: true, 7: true}
const CUSTO_MADEIRA_AGUA: int = 3
const LIMIAR_ANALOGICO_DIREITO: float = 0.3

var jogador: Node3D
var grid_trilhos: Trilhos
var grid_arvores: GridMap
var inventario: Node
var movimento: Node

var raio_colocacao: int = 1

var _audio_colocacao: AudioStreamPlayer3D
var _pontes: Dictionary = {}


func celula_alvo_interacao() -> Dictionary:
	if not is_instance_valid(grid_trilhos):
		return {"valida": false, "celula": Vector3i.ZERO}

	var centro: Vector3i = _celula_jogador()

	var direcaoAnalogico: Vector2 = _analogico_direito()

	if direcaoAnalogico.length() > LIMIAR_ANALOGICO_DIREITO:
		var deslocamento: Vector3i = Direcao.deslocamento_analogico(
			direcaoAnalogico
		)
		var dxAnalogico: int = clampi(
			deslocamento.x,
			-raio_colocacao,
			raio_colocacao
		)
		var dzAnalogico: int = clampi(
			deslocamento.z,
			-raio_colocacao,
			raio_colocacao
		)

		return {
			"valida": true,
			"celula": centro + Vector3i(dxAnalogico, 0, dzAnalogico)
		}

	var camera := jogador.get_viewport().get_camera_3d()

	if camera == null:
		return {"valida": false, "celula": centro}

	var mouse: Vector2 = jogador.get_viewport().get_mouse_position()

	var origem: Vector3 = camera.project_ray_origin(mouse)
	var direcao: Vector3 = camera.project_ray_normal(mouse)

	var centro_mundo: Vector3 = grid_trilhos.to_global(
		grid_trilhos.map_to_local(centro)
	)

	var plano := Plane(Vector3.UP, centro_mundo.y)
	var ponto = plano.intersects_ray(origem, direcao)

	if ponto == null:
		return {"valida": true, "celula": centro}

	var alvo: Vector3i = grid_trilhos.local_to_map(
		grid_trilhos.to_local(ponto)
	)

	var dx: int = clampi(
		alvo.x - centro.x,
		-raio_colocacao,
		raio_colocacao
	)

	var dz: int = clampi(
		alvo.z - centro.z,
		-raio_colocacao,
		raio_colocacao
	)

	alvo = centro + Vector3i(dx, 0, dz)

	return {"valida": true, "celula": alvo}


func colocar_trilho() -> void:
	if not Input.is_action_pressed("place"):
		return

	if jogador.get_viewport().gui_get_hovered_control() != null:
		return

	if not is_instance_valid(grid_trilhos):
		return

	var alvo: Dictionary = celula_alvo_interacao()

	if not alvo.get("valida", false):
		return

	var posicao: Vector3i = alvo.get(
		"celula",
		_celula_jogador()
	)

	if movimento.estrutura_bloqueia(posicao):
		return

	if grid_trilhos.tem_trilho(posicao):
		return

	if not inventario.item_atual_e_trilho():
		return

	if inventario.sentido_trilho == Direcao.Sentido.INVALIDO:
		return

	var custo: int = CUSTO_MADEIRA_AGUA if _eh_agua_em(posicao) else 1

	if not inventario.tem_madeira(custo):
		return

	if not inventario.gastar_madeira(custo):
		return

	match inventario.item_atual():
		"Trilho_Reto":
			grid_trilhos.colocar_reto(
				posicao,
				Direcao.eixo_do_sentido(
					inventario.sentido_trilho
				)
			)

		"Trilho_Curvo":
			grid_trilhos.colocar_curva(
				posicao,
				inventario.sentido_trilho
			)

	if custo > 1:
		_criar_ponte(posicao)

	_tocar_colocacao(posicao)


func _tocar_colocacao(posicao: Vector3i) -> void:
	if not is_instance_valid(_audio_colocacao):
		_audio_colocacao = AudioSfx.criar_player_3d(jogador, SFX_COLOCACAO)

	_audio_colocacao.global_position = grid_trilhos.to_global(
		grid_trilhos.map_to_local(posicao)
	)
	_audio_colocacao.play()


func remover_trilho() -> void:
	if not Input.is_action_pressed("break"):
		return

	if jogador.get_viewport().gui_get_hovered_control() != null:
		return

	if not is_instance_valid(grid_trilhos):
		return

	if inventario.usando_mao():
		return

	var alvo: Dictionary = celula_alvo_interacao()

	if not alvo.get("valida", false):
		return

	var posicao: Vector3i = alvo.get(
		"celula",
		_celula_jogador()
	)

	grid_trilhos.remover_trilho(posicao)
	_remover_ponte(posicao)


func _eh_agua_em(celula: Vector3i) -> bool:
	if not is_instance_valid(grid_arvores):
		return false

	var mundo: Vector3 = grid_trilhos.to_global(
		grid_trilhos.map_to_local(celula)
	)
	var celula_mapa: Vector3i = grid_arvores.local_to_map(
		grid_arvores.to_local(mundo)
	)
	var item: int = grid_arvores.get_cell_item(celula_mapa)
	var abaixo: int = grid_arvores.get_cell_item(celula_mapa + Vector3i(0, -1, 0))

	return IDS_AGUA.has(item) or IDS_AGUA.has(abaixo)


func _criar_ponte(celula: Vector3i) -> void:
	if _pontes.has(celula):
		return

	var ponte := MeshInstance3D.new()
	ponte.name = "Ponte"
	ponte.mesh = BoxMesh.new()
	(ponte.mesh as BoxMesh).size = Vector3(0.95, 0.08, 0.95)

	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.45, 0.28, 0.12, 1.0)
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ponte.material_override = material

	grid_trilhos.add_child(ponte)
	ponte.global_position = grid_trilhos.to_global(
		grid_trilhos.map_to_local(celula)
	) + Vector3(0.0, -0.05, 0.0)
	_pontes[celula] = ponte


func _remover_ponte(celula: Vector3i) -> void:
	if not _pontes.has(celula):
		return

	var ponte: Node = _pontes[celula]
	if is_instance_valid(ponte):
		ponte.queue_free()
	_pontes.erase(celula)

func _analogico_direito() -> Vector2:
	var dispositivos: Array[int] = Input.get_connected_joypads()

	if dispositivos.is_empty():
		return Vector2.ZERO

	var dispositivo: int = dispositivos[0]

	return Vector2(
		Input.get_joy_axis(dispositivo, JOY_AXIS_RIGHT_X),
		Input.get_joy_axis(dispositivo, JOY_AXIS_RIGHT_Y)
	)


func _celula_jogador() -> Vector3i:
	return grid_trilhos.local_to_map(
		grid_trilhos.to_local(jogador.global_position)
	)
