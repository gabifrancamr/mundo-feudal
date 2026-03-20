# Tutorial: construir o **Mundo Feudal** no Godot 4.x

Este documento é um roteiro passo a passo para recriar o tabuleiro e a lógica do jogo **mundo feudal** até o estado atual do repositório. O foco é aprender o fluxo típico de um projeto Godot 4: cenas, nós, scripts, sinais, recursos em JSON e organização de pastas.

> **Versão do motor:** o `project.godot` do projeto usa Godot **4.6** com renderização **GL Compatibility**. O código é **GDScript 2.0** e funciona em qualquer Godot **4.0+** com ajustes mínimos nas opções do projeto. Se usar exatamente 4.0, prefira criar o projeto no editor e conferir que não há recursos exclusivos de versões posteriores.

---

## O que você vai construir

Um jogo de tabuleiro no estilo “monopólio medieval”:

- Tabuleiro em **perímetro retangular** com casas definidas em **JSON**.
- **2 a 4 jogadores** (nobres), com peões coloridos sobre as casas.
- **Dois dados**, movimento, **compra de territórios**, **tributos**, **taxas**, eventos de **ganho/perda de ouro**, **movimento forçado**, **cárcere (calabouco)** com fiança ou espera de turnos.
- Interface lateral com estado do jogo e botões de ação.

Arquitetura em alto nível:

```mermaid
flowchart LR
  subgraph cena_principal[main.tscn]
    Board[Board]
    UI[game_ui.tscn]
    GM[GameManager]
    TM[TurnManager]
  end
  GM --> Board
  GM --> TM
  GM --> UI
  TM -->|turn_started| GM
```

---

## Parte 1 — Projeto novo e pastas

### 1.1 Criar o projeto

1. Abra o **Godot 4.x** → **Novo projeto**.
2. Nome: por exemplo `mundo-feudal`.
3. Caminho: pasta vazia à sua escolha.
4. Renderizador: pode usar **Mobile** ou **Forward+**; o repositório original usa **GL Compatibility** (útil em GPUs mais antigas). Para seguir o tutorial, qualquer opção serve.
5. Crie o projeto.

### 1.2 Estrutura de pastas

No **FileSystem** do Godot, crie (botão direito → New Folder):

| Pasta    | Uso                                      |
|----------|------------------------------------------|
| `scenes` | Cenas `.tscn` (tabuleiro, peça, UI, main)|
| `scenes/ui` | Cena da interface lateral            |
| `scripts`| Scripts `.gd`                            |
| `data`   | JSON com definição das casas           |

Opcional: coloque um `icon.svg` na raiz (Godot já oferece ícone padrão).

### 1.3 Cena principal e nome do jogo

1. **Project → Project Settings → Application → Run**
   - **Main Scene**: deixe em branco por enquanto; após criar `main.tscn`, aponte para `res://scenes/main.tscn`.
2. **Application → Config Name**: `mundo feudal` (ou o nome que preferir).

---

## Parte 2 — Dados das casas (JSON)

O tabuleiro é **data-driven**: a ordem dos objetos no array define o índice de cada casa (`0` = partida, etc.).

1. Crie `data/tiles_data.json`.
2. Use um array de objetos. Cada objeto pode ter:

| Campo            | Uso |
|------------------|-----|
| `type`           | `start`, `territory`, `tax`, `gain_gold`, `lose_gold`, `move_to`, `go_to_jail`, `jail` |
| `name`           | Nome exibido na casa |
| `cost`, `tribute`| Territórios: preço e aluguel |
| `owner`          | Geralmente `-1` (sem dono no início) |
| `tax`            | Casas de imposto |
| `effect_values`  | Lista de valores para sorteio em ganho/perda de ouro |
| `move_targets`   | Índices de destino para movimento forçado (ex.: `[0]` volta ao portão) |

Para igualar ao repositório atual, copie o conteúdo de `data/tiles_data.json` do projeto (32 casas). A casa `jail` deve existir: o script procura o índice do tipo `"jail"` para enviar jogadores à prisão.

> **Nota:** existe também `data/cards_data.json` no repositório com ideias de cartas; **o código atual não carrega esse arquivo**. Pode ignorá-lo no tutorial ou usá-lo numa extensão futura.

---

## Parte 3 — Script dos dados: `Dice`

Objetivo: encapsular `randi_range` em um único lugar.

1. Crie `scripts/dice.gd`.
2. Conteúdo: classe `Dice` estendendo `RefCounted`, com método estático `roll_two_dice()` retornando um dicionário `die_a`, `die_b`, `total`.

No `_ready()` do gerenciador de jogo você chamará `randomize()` uma vez para embaralhar o gerador aleatório global.

---

## Parte 4 — Jogador lógico e visual (`NoblePlayer`)

### 4.1 Script `scripts/player.gd`

- `extends Node2D`
- `class_name NoblePlayer`
- Sinais: `bankrupt(player)`, `gold_changed(player)`
- Variáveis principais: `player_id`, `noble_name`, `color`, `gold`, `tile_index`, `owned_territories`, `dungeon_turns_remaining`, `is_bankrupt`
- Métodos: `setup_player(...)`, `adjust_gold(...)`, `can_pay(...)`, `add_territory(...)` / `remove_territory(...)`

Regras importantes:

- Em `adjust_gold`, se o ouro ficar ≤ 0, marque `is_bankrupt` e emita `bankrupt`.

### 4.2 Cena `scenes/player.tscn`

1. Raiz: **Node2D** com o script acima.
2. Filho **ColorRect** nomeado `Token` (ex.: 48×48), cor padrão qualquer (o script sobrescreve com `color`).
3. Filho **Label** nomeado `NameLabel` (ex.: texto `N1`, centralizado no peão).

O `GameManager` instancia esta cena para os peões no tabuleiro **e** instancia outra cópia “lógica” sem estar na árvore para a lista `players` — no código atual, `player.tscn` é usado em `_create_players` e o `Board` instancia de novo para o visual. Os dois compartilham `setup_player` com os mesmos dados.

---

## Parte 5 — Casa do tabuleiro (`Tile`)

### 5.1 Script `scripts/tile.gd`

- `extends ColorRect`
- `class_name Tile`
- Propriedades espelhando o JSON: `tile_index`, `tile_type`, `tile_name`, `cost`, `tribute`, `tax_amount`, `owner_id`, `effect_values`, `move_targets`
- Nós: `@onready` para `VBox/Title`, `VBox/SubTitle`, `VBox/Owner`
- `setup_tile(index_value, data: Dictionary)` lê o JSON com `data.get(...)`.
- `set_territory_owner` / `clear_owner` + `_refresh_labels()` para texto e cores.
- `_resolve_color(tile_type)` devolve cores distintas por tipo (start, territory, tax, etc.).

### 5.2 Cena `scenes/tile.tscn`

1. Raiz: **ColorRect** 120×120, script do `Tile`.
2. **VBoxContainer** com margens internas.
3. Três **Label**: `Title`, `SubTitle`, `Owner` (textos padrão podem ser placeholders).

---

## Parte 6 — Tabuleiro (`Board`)

### 6.1 Script `scripts/board.gd`

- `extends Control`
- `class_name Board`
- Sinal: `landed_on_tile(player, tile)` (útil para depuração ou extensões).
- `@export var tile_scene: PackedScene` e `@export var player_scene: PackedScene`
- Arrays: `tiles`, `player_nodes` (dicionário id → nó visual), `tile_data_cache`

Nós (caminhos usados no script):

- `$BoardScroll/BoardContent` — ajusta `custom_minimum_size` conforme o tamanho do perímetro.
- `$BoardScroll/BoardContent/TilesContainer` — **Control** onde as casas são filhas.
- `$BoardScroll/BoardContent/PlayersContainer` — **Node2D** onde ficam os peões.

Métodos centrais:

| Método | Função |
|--------|--------|
| `build_board(tile_data: Array)` | Limpa container, instancia cada `tile_scene`, posiciona, `setup_tile`, preenche `tiles`. |
| `spawn_players(players: Array)` | Instancia `player_scene` por jogador, posiciona na casa 0. |
| `move_player(player, steps)` | Calcula novo índice com `posmod(previous_index - steps, tile_count)`, atualiza posição visual, detecta “passou pelo portão” para bônus de 200 ouro (lógica complementar no `GameManager`). |
| `send_player_to_tile(player, tile_index)` | Teletransporte (cárcere, eventos). |
| `_build_tile_positions(count)` | Gera pontos ao longo do perímetro de um retângulo; se houver mais casas que pontos, repete posições. |
| `_get_player_position(tile_index, player_id)` | Posição do peão no canto da casa (offsets diferentes para até 4 jogadores). |

### 6.2 Cena `scenes/board.tscn`

1. Raiz: **Control** fullscreen (âncoras 0–1), script `board.gd`.
2. No inspetor, arraste `tile.tscn` e `player.tscn` para os exports `tile_scene` e `player_scene`.
3. Filho **ScrollContainer** `BoardScroll` (preenche o pai).
4. Dentro, **Control** `BoardContent` com `custom_minimum_size` inicial (ex.: 800×640).
5. Em `BoardContent`: **Control** `TilesContainer` e **Node2D** `PlayersContainer`.

Isso permite tabuleiros grandes com rolagem.

---

## Parte 7 — Interface `game_ui.tscn`

Cena **Control** raiz (pode usar `mouse_filter = Ignore` na raiz se quiser cliques passando — o projeto usa filtro que ignora mouse na raiz conforme a cena).

Hierarquia sugerida (igual ao repositório):

- `Panel` (fundo)
  - `MarginContainer` (`Margin`)
    - `VBoxContainer` (`VBox`)
      - `OptionButton` `PlayersSelector` — itens: “2 nobres”, “3 nobres”, “4 nobres” (ids 0, 1, 2).
      - `Label` `StatusLabel` (autowrap)
      - `Label` `CurrentPlayerLabel`
      - `Label` `GoldLabel`
      - `Label` `DiceLabel`
      - `Label` `OwnersLabel` (expande verticalmente se quiser lista de territórios)
      - `VBoxContainer` `Buttons`
        - `StartButton`, `RollButton`, `BuyButton`, `PayDungeonButton`, `EndTurnButton`

Textos iniciais podem ser `-` ou vazios; o `GameManager` preenche tudo em tempo de execução.

---

## Parte 8 — `TurnManager`

Arquivo `scripts/turn_manager.gd`:

- `extends Node`, `class_name TurnManager`
- Sinais: `turn_started(player)`, `turn_ended(player)`
- `setup(new_players)`, `start_first_turn()`, `get_current_player()`, `advance_turn()`
- Em `advance_turn`, **pule jogadores falidos** (`is_bankrupt`) até achar o próximo válido ou esgotar tentativas.

Anexe este script a um nó **Node** filho da cena principal (ex.: nó `TurnManager`).

---

## Parte 9 — `GameManager` (cérebro do jogo)

Arquivo `scripts/game_manager.gd`:

- `extends Node`, `class_name GameManager`
- Constantes: lista de cores e nomes dos nobres (4 entradas; usa só quantos forem necessários).
- Estado: `players`, `has_rolled_in_turn`, `awaiting_territory_choice`, `pending_tile`, `game_started`, `dungeon_tile_index`
- `@onready` para `Board`, `TurnManager` e todos os nós da UI (caminhos relativos como `../Board`, `../UI/Panel/...` — depende da hierarquia de `main.tscn` descrita abaixo).

### 9.1 `_ready`

- `randomize()`
- Conectar `turn_manager.turn_started` a `_on_turn_started`
- Conectar botões: Start, Roll, Buy, Pay Dungeon, End Turn
- `_set_buttons(false)` e mensagem inicial

### 9.2 Iniciar partida (`_on_start_pressed`)

1. Carregar `res://data/tiles_data.json` com `FileAccess` + `JSON.parse_string`; validar que é `Array`.
2. `dungeon_tile_index = _find_tile_index_by_type(tiles_data, "jail")`
3. `board.build_board(tiles_data)`
4. `_create_players(players_selector.get_selected_id() + 2)` → 2 a 4 jogadores
5. `board.spawn_players(players)`
6. `turn_manager.setup(players)`, `game_started = true`, desabilitar Start, habilitar demais conforme `_set_buttons`
7. `turn_manager.start_first_turn()`

### 9.3 Turno (`_on_turn_started`)

- Resetar flags de dado e compra; limpar `pending_tile`
- Se o jogador está no calabouco (`dungeon_turns_remaining > 0`): só **Pagar fiança** e **Encerrar turno** (e mensagem); senão, habilitar **Rolar dados** e bloquear fim de turno até rolar e resolver casa

### 9.4 Rolar (`_on_roll_pressed`)

- `Dice.roll_two_dice()`, atualizar label dos dados
- `board.move_player(player, total)`
- Se “passou pelo portão” ou parou exatamente no `start`, aplicar +200 ouro (como no script de referência)
- `_resolve_tile(player, tile)`

### 9.5 `_resolve_tile` (match por `tile_type`)

Implementar ramos: `start`, `territory`, `tax`, `gain_gold`, `lose_gold`, `move_to`, `go_to_jail`, `jail`. Território vazio e ouro suficiente → permitir compra (`awaiting_territory_choice`, `buy_button`). Território de outro → tributo. Eventos de movimento podem chamar `board.send_player_to_tile` e `_resolve_tile` de novo (cuidado com recursão e textos no `status_label`).

### 9.6 Calabouco

- `go_to_jail`: definir `dungeon_turns_remaining = 2` e enviar ao índice da casa `jail`
- Turnos no calabouco: pagar 100 ouro para sair, ou reduzir contador ao encerrar turno
- `_on_end_turn_pressed`: se ainda preso, decrementar turnos restantes antes de `advance_turn`

### 9.7 Falência e vitória

- Conectar `bankrupt` dos jogadores: limpar donos das casas no `board.tiles`, atualizar painel
- `_check_for_winner`: se restar um jogador com ouro/jogo ativo, declarar vencedor e desabilitar botões

### 9.8 Painel

- `_update_player_panel`, `_update_owners_panel` (lista territórios com dono)

Função auxiliar `_load_json_array(path)` como no repositório.

---

## Parte 10 — Cena principal `main.tscn`

1. Raiz: **Control** em tela cheia (âncoras full rect, layout anchors preset “Full”).
2. Instancie `board.tscn` como filho `Board`:
   - O tabuleiro ocupa quase toda a largura; no projeto atual há **offset** à direita para a coluna da UI (ex.: `offset_right = -348` no `Board` para deixar ~340 px para o painel).
3. Instancie `game_ui.tscn` como filho `UI`:
   - Ancorar à **direita** (ex.: `anchor_left = 1`, `anchor_right = 1`, `offset_left = -340`) para a coluna fixa de interface.
4. Nó **Node** `GameManager` com `game_manager.gd`.
5. Nó **Node** `TurnManager` com `turn_manager.gd`.

Ordem dos filhos não altera a lógica, mas os `@onready` usam `../Board` e `../UI/...` — mantenha os nomes `Board`, `UI`, `GameManager`, `TurnManager`.

Defina **Main Scene** em Project Settings para `res://scenes/main.tscn`.

---

## Parte 11 — Testar e depurar

1. Rode o projeto (**F5**).
2. Escolha número de nobres → **Iniciar Partida** — o tabuleiro deve aparecer com casas coloridas e peões na casa 0.
3. **Rolar dados** — peão move; status deve refletir a casa.
4. Compre um território vazio com ouro suficiente; verifique `OwnersLabel`.
5. Pare em território alheio — tributo deve transferir ouro.
6. Teste imposto, eventos de ouro, carta de “vá ao calabouco”, fiança e vitória quando todos menos um falirem (pode simular reduzindo ouro no código temporariamente).

### Problemas comuns

| Sintoma | Causa provável |
|---------|----------------|
| `Invalid get index` nos `@onready` | Caminho da UI não bate com `main.tscn` (nomes dos nós ou profundidade). |
| JSON vazio | Caminho errado, arquivo não importado como resource, ou JSON inválido. |
| Peões sobrepostos | `_get_player_position` e offsets; confira `player_id` 0..3. |
| Tabuleiro cortado | Aumente `custom_minimum_size` do `BoardContent` ou use `ScrollContainer` corretamente. |

---

## Parte 12 — Boas práticas Godot que este projeto ilustra

1. **Separação de responsabilidades:** `Board` = geometria e instâncias; `GameManager` = regras e UI; `TurnManager` = ordem circular.
2. **Dados fora do código:** balanceamento em JSON sem recompilar.
3. **class_name** para tipos reutilizáveis (`Tile`, `Board`, `NoblePlayer`, `GameManager`, `TurnManager`, `Dice`).
4. **Sinais** para turnos e falência, em vez de acoplar tudo em um único script gigante.
5. **Exports** (`PackedScene`) no `Board` para arrastar cenas no editor.

---

## Checklist final (estado alinhado ao repositório)

- [ ] `project.godot` com `run/main_scene` → `scenes/main.tscn`
- [ ] `data/tiles_data.json` com tipos e ordem corretos (incluindo `jail`)
- [ ] `scripts/dice.gd`, `player.gd`, `tile.gd`, `board.gd`, `turn_manager.gd`, `game_manager.gd`
- [ ] `scenes/tile.tscn`, `player.tscn`, `board.tscn`, `ui/game_ui.tscn`, `main.tscn`
- [ ] `Board` com exports apontando para tile e player
- [ ] UI conectada aos métodos do `GameManager`

Com isso você reproduz o **Mundo Feudal** atual e ganha uma base sólida para evoluir: temas visuais, áudio, animações de movimento, cartas usando `cards_data.json`, multijogador em rede, etc.
