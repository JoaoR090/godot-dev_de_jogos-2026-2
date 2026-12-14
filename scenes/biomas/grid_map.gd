extends GridMap

# Isso cria uma lista no painel Inspector do Godot!
@export var blocos_para_girar: Array[int] = []
# Seed da rotacao aleatoria dos blocos, para o resultado ser deterministico.
@export var seed: int = 42

func _ready() -> void:
	embaralhar_blocos_especificos()

func embaralhar_blocos_especificos() -> void:
	var celulas_usadas: Array[Vector3i] = get_used_cells()
	var angulos: Array[float] = [0.0, PI/2.0, PI, 3.0*PI/2.0]
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed
	
	for posicao in celulas_usadas:
		var item: int = get_cell_item(posicao)
		
		# A mágica acontece aqui: Só gira SE o item estiver na sua lista
		if item in blocos_para_girar:
			var angulo_sorteado: float = angulos[rng.randi_range(0, angulos.size() - 1)]
			var base_rotacao: Basis = Basis().rotated(Vector3.UP, angulo_sorteado)
			var orientacao: int = get_orthogonal_index_from_basis(base_rotacao)
			
			set_cell_item(posicao, item, orientacao)
