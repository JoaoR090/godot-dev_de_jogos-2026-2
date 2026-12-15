class_name ControladorDeJogo
extends Node

enum Estado {
	AGUARDANDO,
	ATIVO,
	PAUSADO,
	ENCERRADO
}

const ALTURA_ROTULO_CONTAGEM: float = 2.6

@export var trem: Trem
@export var tempo_inicial: float = 10.0
@export var criar_circuito_demo: bool = false
@export var depurar: bool = false
@export var passageiros: Node

var estado: Estado = Estado.AGUARDANDO
var _som_batida_tocado: bool = false
var _rotulo_contagem: Label3D
var _tempo_contagem: float = 0.0
var _tela: Control
var _iniciado: bool = false
var _inicio_liberado: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if get_tree().root.has_meta("pular_tela_inicio"):
		get_tree().root.remove_meta("pular_tela_inicio")
		_inicio_liberado = true
		get_tree().paused = false
		call_deferred("iniciar_fluxo")
		return
	_mostrar_tela_inicio()


func _mostrar_tela_inicio() -> void:
	_inicio_liberado = false
	estado = Estado.AGUARDANDO
	get_tree().paused = true
	_criar_tela("inicio")


func iniciar_fluxo() -> void:
	if _iniciado:
		return

	_inicio_liberado = true
	get_tree().paused = false
	_remover_tela_pai()

	if not is_instance_valid(trem) or not is_instance_valid(trem.trilhos):
		push_error("O controlador precisa de um trem conectado aos trilhos.")
		encerrar_jogo()
		return

	_iniciado = true
	_criar_rotulo_contagem()

	if tempo_inicial > 0.0:
		await get_tree().create_timer(tempo_inicial).timeout

	if estado == Estado.ENCERRADO or not is_instance_valid(trem):
		return

	if criar_circuito_demo:
		Circuito.criar(trem.trilhos, trem.posicao_trem, trem.direcao_inicial)

	iniciar_jogo()


func iniciar_jogo() -> void:
	if estado != Estado.ENCERRADO:
		estado = Estado.ATIVO

	if is_instance_valid(_rotulo_contagem):
		_rotulo_contagem.queue_free()
		_rotulo_contagem = null


func _criar_rotulo_contagem() -> void:
	if tempo_inicial <= 0.0:
		return

	_tempo_contagem = tempo_inicial
	_rotulo_contagem = Label3D.new()
	_rotulo_contagem.name = "RotuloContagem"
	_rotulo_contagem.text = str(ceili(_tempo_contagem))
	_rotulo_contagem.position = Vector3(0.0, ALTURA_ROTULO_CONTAGEM, 0.0)
	FonteContador.criar_billboard(_rotulo_contagem)
	trem.add_child(_rotulo_contagem)


func _atualizar_contagem(delta: float) -> void:
	if not is_instance_valid(_rotulo_contagem):
		return

	_tempo_contagem = maxf(0.0, _tempo_contagem - delta)
	_rotulo_contagem.text = str(ceili(_tempo_contagem))

	if _tempo_contagem <= 0.0:
		_rotulo_contagem.queue_free()
		_rotulo_contagem = null


func pausar_jogo() -> void:
	if estado == Estado.ATIVO:
		estado = Estado.PAUSADO


func encerrar_jogo() -> void:
	estado = Estado.ENCERRADO


func _process(delta: float) -> void:
	if not _inicio_liberado:
		return

	if estado == Estado.ENCERRADO:
		return

	if estado != Estado.ATIVO:
		_atualizar_contagem(delta)
		return

	_verificar_vitoria()

	if not is_instance_valid(trem) or trem.esta_movendo():
		return

	var saidas: Array[Direcao.Sentido] = _saidas_disponiveis(
		trem.posicao_trem,
		trem.direcao_trem
	)
	saidas.erase(Direcao.sentido_oposto(trem.direcao_trem))

	if saidas.is_empty():
		_derrota()
		return

	if depurar:
		print("Saida escolhida: ", Direcao.nome(saidas[0]))
	trem.movimento(saidas[0])


func _verificar_vitoria() -> void:
	if not is_instance_valid(passageiros):
		return

	if passageiros.todos_entregues():
		estado = Estado.ENCERRADO
		get_tree().paused = true
		_criar_tela("vitoria")


func _derrota() -> void:
	if _som_batida_tocado:
		return

	_som_batida_tocado = true
	if is_instance_valid(trem):
		trem.tocar_batida()
	encerrar_jogo()
	get_tree().paused = true
	_criar_tela("derrota")


func _saidas_disponiveis(
	posicao: Vector3i,
	sentido_inicial: Direcao.Sentido
) -> Array[Direcao.Sentido]:
	var saidas: Array[Direcao.Sentido] = []
	for passo in range(4):
		var sentido: Direcao.Sentido = Direcao.avancar_sentido(sentido_inicial, passo)
		if trem.trilhos.tem_conexao(posicao, sentido):
			saidas.append(sentido)
	return saidas


func reiniciar() -> void:
	get_tree().paused = false
	get_tree().root.set_meta("pular_tela_inicio", true)
	get_tree().reload_current_scene()


func _remover_tela() -> void:
	if is_instance_valid(_tela):
		_tela.queue_free()
		_tela = null


func _criar_tela(modo: String) -> void:
	_remover_tela()

	_tela = Control.new()
	_tela.name = "TelaEstado"
	_tela.process_mode = Node.PROCESS_MODE_ALWAYS
	_tela.set_anchors_preset(Control.PRESET_FULL_RECT)

	var fundo := ColorRect.new()
	fundo.set_anchors_preset(Control.PRESET_FULL_RECT)
	fundo.color = Color(1.0, 1.0, 1.0, 0.25)
	_tela.add_child(fundo)

	var centro := CenterContainer.new()
	centro.set_anchors_preset(Control.PRESET_FULL_RECT)
	_tela.add_child(centro)

	var caixa := VBoxContainer.new()
	caixa.alignment = BoxContainer.ALIGNMENT_CENTER
	caixa.add_theme_constant_override("separation", 14)
	centro.add_child(caixa)

	if modo != "inicio":
		var titulo := Label.new()
		titulo.text = "Parabens!!!!!" if modo == "vitoria" else "O trem bateu..."
		titulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		titulo.add_theme_font_override("font", FonteContador.fonte())
		titulo.add_theme_font_size_override("font_size", 28)
		titulo.add_theme_color_override("font_color", FonteContador.COR_TEXTO)
		titulo.add_theme_color_override("font_shadow_color", FonteContador.COR_SOMBRA)
		titulo.add_theme_constant_override("shadow_offset_x", 2)
		titulo.add_theme_constant_override("shadow_offset_y", 2)
		caixa.add_child(titulo)
	else:
		var imagem := TextureRect.new()
		imagem.texture = _textura_tela()
		var tamanho_tela := get_viewport().get_visible_rect().size
		imagem.custom_minimum_size = tamanho_tela * 0.55
		imagem.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		imagem.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		imagem.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		caixa.add_child(imagem)

	var botao := Button.new()
	botao.text = "Jogar" if modo == "inicio" else "Reiniciar"
	botao.custom_minimum_size = Vector2(140, 36)
	botao.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	botao.add_theme_font_override("font", FonteContador.fonte())
	botao.add_theme_font_size_override("font_size", 16)
	botao.pressed.connect(_ao_botao_tela.bind(modo))
	caixa.add_child(botao)

	var canvas := CanvasLayer.new()
	canvas.name = "TelaEstadoLayer"
	canvas.layer = 100
	canvas.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(canvas)
	canvas.add_child(_tela)
	botao.grab_focus()


func _ao_botao_tela(modo: String) -> void:
	if modo == "inicio":
		_remover_tela_pai()
		iniciar_fluxo()
		return

	reiniciar()


func _remover_tela_pai() -> void:
	if not is_instance_valid(_tela):
		return

	var pai := _tela.get_parent()
	_tela.queue_free()
	_tela = null
	if is_instance_valid(pai):
		pai.queue_free()


func _textura_tela() -> Texture2D:
	var caminho_res := "res://assets/hud/tela_inicio.png"
	if ResourceLoader.exists(caminho_res):
		return load(caminho_res) as Texture2D

	var caminho_abs := ProjectSettings.globalize_path(caminho_res)
	if FileAccess.file_exists(caminho_abs):
		var imagem := Image.new()
		if imagem.load(caminho_abs) == OK:
			return ImageTexture.create_from_image(imagem)
	return null
