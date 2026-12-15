# Trem Rush

Jogo de construção de trilhos feito no Godot 4.8. Você coleta madeira,
constrói trilhos e guia o trem automático entre as estações dos biomas para
entregar os passageiros.

## O que é o jogo

Loop de jogo:

1. **Coletar madeira** nas árvores do mapa (o inventário começa com madeira;
   o slot Mão é usado para derrubar árvores).
2. **Construir trilhos** — retos e curvos — gastando madeira, para ligar as
   estações dos 4 biomas: planície, deserto, neve e montanha.
3. **O trem entrega passageiros**: ao alcançar uma estação (`Trem.estacao_alcancada`),
   os passageiros pendentes dela são entregues e novos passageiros são gerados
   nas outras estações (`GerenciadorPassageiros`).
4. **Vitória**: todos os passageiros pendentes entregues
   (`ControladorDeJogo` verifica `todos_entregues()`).
   **Derrota**: o trem chega a uma célula sem saída (`_derrota()` no controlador).

## Como rodar

Pré-requisitos: **Godot Engine 4.8** e, para contribuir, **Git**.

```bash
git clone https://github.com/JoaoR090/godot-dev_de_jogos-2026-2.git
cd godot-dev_de_jogos-2026-2
```

Abra o Godot, clique em **Importar**, selecione o arquivo `project.godot`
dentro da pasta clonada e confirme. Depois abra o projeto e pressione **F5**
(cena principal: `scenes/main.tscn`, definida em `project.godot`).

Comandos headless úteis (substituindo o caminho pelo seu executável do Godot):

```bash
# Abre o editor sem interface, reimportando recursos alterados:
godot --headless --editor --quit --path .

# Roda o jogo por 180 frames e sai:
godot --headless --quit-after 180 --path .
```

## Controles

Definidos no InputMap de `project.godot` e usados em `scripts/player.gd`,
`scripts/movimento_jogador.gd`, `scripts/construcao_trilhos.gd` e
`scripts/coleta_madeira.gd`:

| Ação | Tecla / botão | Ação no InputMap |
| --- | --- | --- |
| Mover para cima | **W** ou ↑ no D-pad do controle | `up` |
| Mover para baixo | **S** ou ↓ no D-pad do controle | `down` |
| Mover para a esquerda | **A** ou ← do controle (D-pad) | `left` |
| Mover para a direita | **D** ou → do controle (D-pad) | `right` |
| Girar a peça de trilho (sentido horário) | **E** | `next` |
| Girar a peça de trilho (sentido anti-horário) | **Q** | `prev` |
| Trocar para o próximo slot do inventário | Roda do mouse para cima | `changeNext` |
| Trocar para o slot anterior do inventário | Roda do mouse para baixo | `changePrev` |
| Selecionar slot 1 (Mão) | **1** | `1` |
| Selecionar slot 2 (Trilho_Reto) | **2** | `2` |
| Selecionar slot 3 (Trilho_Curvo) | **3** | `3` |
| Colocar trilho / derrubar árvore | Botão esquerdo do mouse | `place` |
| Remover trilho | Botão direito do mouse | `break` |

### Controles no joystick

| Ação | Botão / analógico no joystick | Ação no InputMap |
| --- | --- | --- |
| Mover | Analógico esquerdo ou D-pad (↑ ↓ ← →) | `up` / `down` / `left` / `right` |
| Mirar a célula de colocação/coleta | Analógico direito (empurrar na direção da célula) | — (lido via `Input.get_joy_axis`) |
| Colocar trilho / derrubar árvore | **A** (0) | `place` |
| Remover trilho | **B** (1) | `break` |
| Selecionar slot 1 (Mão) | **X** (2) | `1` |
| Selecionar slot 2 (Trilho_Reto) | **Y** (3) | `2` |
| Selecionar slot 3 (Trilho_Curvo) | **Back** (4) | `3` |
| Girar a peça de trilho (anti-horário / horário) | **LB** (9) / **RB** (10) | `prev` / `next` |
| Trocar para o slot anterior / próximo | **LT** (analógico 4) / **RT** (analógico 5) | `changePrev` / `changeNext` |
| Confirmar botão focado (menu) / selecionar slot focado | **A** (0) via `ui_accept` | `ui_accept` (padrão do Godot) |

Sem o analógico direito empurrado (ou sem joystick conectado), a mira volta
ao raio do mouse, como antes. Nos menus, o botão é focado automaticamente ao
abrir a tela, então **A** confirma; no HUD, os slots aceitam foco pelo D-pad
e **A** seleciona o slot focado.

## Arquitetura

Não há autoloads: a comunicação acontece por referências exportadas,
nós filhos e sinais.

- `scripts/player.gd` (`Player`) orquestra os componentes filhos:
  `MovimentoJogador` (`movimento_jogador.gd`), `ConstrucaoTrilhos`
  (`construcao_trilhos.gd`), `ColetaMadeira` (`coleta_madeira.gd`),
  `PreviewTrilhos` (`preview_trilhos.gd`) e `InventarioJogador`
  (`inventario_jogador.gd`, slots Mão / Trilho_Reto / Trilho_Curvo).
- `scripts/trem.gd` (`Trem`) mantém posição/direção e anima o trem entre
  células conectadas; emite `estacao_alcancada(celula: Vector3i)`.
- `scripts/trilho.gd` (`Trilhos`, estende `GridMap`) coloca/remove peças e
  responde `tem_conexao`; `scripts/direcao.gd` centraliza as conversões de
  direção.
- `scripts/controlador_de_jogo.gd` (`ControladorDeJogo`) controla os estados
  do jogo (aguardando, ativo, pausado, encerrado), a contagem inicial, a
  escolha da saída do trem, a vitória e a derrota.
- `scripts/hud_inventario.gd` (`HudInventario`) mostra madeira/inventário e
  reage aos sinais; `scripts/fonte_contador.gd` (`FonteContador`) fornece a
  fonte embutida (`assets/fonts/fonte_padrao_bold.ttf`) usada nos rótulos.
- Sinais principais: `Trem.estacao_alcancada`,
  `InventarioJogador.inventario_alterado` (re-emitido por `Player`) e
  `GerenciadorPassageiros.passageiros_alterados`.

### Arquivos gerados — não editar à mão

Os mapas dos biomas (`scenes/biomas/planice_mapa.tscn`,
`deserto_mapa.tscn`, `neve_mapa.tscn`, `montanha_mapa.tscn`) e a biblioteca de
malhas `assets/library/library.tres` são arquivos grandes/gerados. Evite
editá-los manualmente; regenere-os pelo editor quando necessário. Veja também
`docs/padrao-de-implementacao.md`.

## Exportação para Web

O preset **Web** em `export_presets.cfg` exporta para
`build/web/index.html` (a pasta `build/` está no `.gitignore`):

1. No Godot, abra **Projeto → Exportar**.
2. Selecione o preset **Web** e exporte.
3. Sirva a pasta `build/web/` por um servidor HTTP (a exportação Web precisa
   de HTTP, não de abrir o `index.html` direto do disco).

## Fluxo de trabalho no GitHub

Resumo do fluxo de contribuição:

1. Clone o repositório e atualize a branch principal (`master`):

   ```bash
   git switch master
   git pull origin master
   ```

2. Crie uma branch de trabalho:

   ```bash
   git switch -c feature/nome-da-funcionalidade   # ou fix/... , docs/...
   ```

3. Faça as alterações, verifique com `git status`, adicione e commite:

   ```bash
   git add .
   git commit -m "Descrição curta da alteração"
   ```

4. Envie a branch e abra um Pull Request (origem: sua branch, destino: `master`):

   ```bash
   git push -u origin nome-da-branch   # primeira vez; depois: git push
   ```

5. Para trazer atualizações da branch principal para a sua branch:

   ```bash
   git switch master && git pull origin master
   git switch nome-da-branch
   git merge master
   git push
   ```
