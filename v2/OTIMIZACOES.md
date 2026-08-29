# Registro de Otimizações — GridSearch (BuscasElixir)

Este documento descreve, em duas rodadas, as otimizações aplicadas em `buscas_elixir.ex`
seguindo as diretrizes de **Equidade Metodológica** (arquivo `Diretrizes_de_Otimização_em_Elixir`):
sem concorrência, sem NIFs de terceiros, sem pré-processamento de grafo — apenas módulos
nativos do BEAM/OTP e recursão de cauda.

Todas as mudanças abaixo foram validadas comparando o **resultado** (true/false) de cada
versão contra a anterior, em 4 mapas de teste (caminho trivial, sem solução, labirinto
40×40 e labirinto denso 100×100/220×220 gerados por random walk), e todas bateram 100%.

---

## Rodada 1 — `MapSet` → `ETS` (entrega anterior)

### Problema no código original
`visited` era um `MapSet`, recriado (via `MapSet.put/2`) a cada nó expandido e
**passado como parâmetro para toda a recursão**. Mesmo sendo uma estrutura persistente
com compartilhamento estrutural, cada inserção ainda aloca memória nova — é essa
recriação constante, motivada pela imutabilidade, que o PDF aponta como causa provável
dos ~183 MB observados no Dijkstra original.

### O que foi trocado
| Algoritmo | Antes | Depois |
|---|---|---|
| DFS / BFS | `MapSet` de visitados | Tabela `:ets` (`:set`) de visitados |
| Dijkstra / A* | `MapSet` de visitados | Tabela `:ets` de visitados **+** tabela `:ets` de **custo relaxado** (`best_cost`) |

- **Visited em ETS**: `:ets.member/2` e `:ets.insert/2` dão leitura/escrita O(1) real
  (tabela hash mutável nativa), em vez de O(log n) com realocação parcial do `MapSet`.
- **`best_cost` (novidade real, não só troca de estrutura)**: antes, Dijkstra/A* empilhavam
  um vizinho na fila de prioridade toda vez que ele era encontrado, mesmo que um caminho
  melhor para aquele nó já estivesse na fila — isso é o que mais incha a `PriorityQueue`
  (`:gb_trees`) em grids com muitos caminhos alternativos de custo igual. Com `best_cost`,
  um vizinho só é empilhado se o novo custo for **estritamente melhor** que o melhor já
  conhecido para aquele nó — implementando relaxamento de aresta de verdade.
- Cada função pública cria suas tabelas localmente e usa `try/after` para garantir
  `:ets.delete/1` mesmo quando o resultado (`true`) retorna de dentro da recursão —
  necessário porque o Benchee chama essas funções milhares de vezes seguidas, e uma
  tabela ETS vazando por chamada estouraria o limite global de tabelas do node.

### O que foi mantido intacto (e por quê)
- **`PriorityQueue` (`:gb_trees`)** — já está na lista de módulos liberados pelo PDF e o
  comentário original já pedia para não mexer.
- **Recursão de cauda** — já estava correta no código original; só foi reconferido que
  continuou assim após a troca do `visited`.
- **ID de coordenada em inteiro único (`y * cols + x`)** — já satisfaz "nada de Maps/Structs
  na fila"; não troquei por bit-shift porque isso exigiria mudar também o esquema de
  codificação no `MazeLoader.ex`, criando risco de inconsistência entre os dois módulos
  sem ganho claro (a codificação atual já é um único inteiro, sem alocação por coordenada).
- **`MazeLoader.ex`** — carrega o mapa fora do cronômetro do Benchee e já entrega Grid 2D
  (tupla de tuplas), sem grafo pré-processado. Não precisou de alterações.

### Resultado medido
Em labirinto denso 100×100 (muitos caminhos alternativos de custo igual — cenário que mais
penaliza a ausência de relaxamento de aresta), medição de heap de processo isolado mostrou
**~62% de redução de memória no Dijkstra** (1,80 MB → 0,69 MB) e no BFS, com resultado
idêntico ao original em todos os casos.

---

## Rodada 2 — `ETS` → `:atomics` (esta entrega)

### Motivação
`:atomics` é módulo nativo do OTP (desde 21.2), no mesmo status que `:ets`/`:gb_trees` —
não é NIF de terceiro, é primitiva da própria VM. A diferença para o caso do labirinto:
os IDs de nó já são inteiros **densos e contíguos** (`0..rows*cols-1`, do achatamento 1D).
Isso significa que dá para trocar uma tabela hash por um **vetor mutável indexado
diretamente**, eliminando o cálculo de hash por completo.

### O que foi trocado
- `visited`: de tabela `:ets` para `:atomics.new(rows * cols, signed: false)`, com
  0 = não visitado / 1 = visitado, indexado por `node_id + 1` (atomics é indexado a
  partir de 1).
- `best_cost` (Dijkstra/A*): mesmo princípio, guardando `custo + 1` em cada posição
  (o "+1" existe só para usar o 0 — valor inicial de todo slot — como sentinela de
  "nunca relaxado", sem precisar inicializar o vetor manualmente).
- **`:ets.delete` e `try/after` foram removidos** — `:atomics` não usa um registro global
  como o ETS; a referência é coletada pelo GC do processo como qualquer outro termo, então
  não há risco de vazamento de tabela mesmo sem limpeza explícita. Isso simplifica o código.

### Validação
- Corretude: os 4 algoritmos, nos 4 mapas de teste, batem exatamente com a Rodada 1
  (ETS) e com a versão original (`MapSet`) — nenhuma divergência.
- Estabilidade: 2.000 chamadas repetidas (simulando o padrão do Benchee) sem erro.

### ⚠️ Achado importante: `:atomics` não é sempre melhor que `ETS`

Ao medir com precisão (via `:ets.info(tab, :memory)` contra o tamanho fixo teórico do
`:atomics`) no labirinto denso 220×220 (48.400 células), o resultado depende de **quanto
do grid cada algoritmo efetivamente visita** antes de terminar:

| Algoritmo | % do grid visitado | Memória ETS (Rodada 1) | Memória `:atomics` (Rodada 2) | Quem ganha |
|---|---|---|---|---|
| BFS | 85,1% | 2,31 MB | 0,38 MB | **`:atomics` ~6× menor** |
| Dijkstra | 85,1% | 4,95 MB | 0,77 MB | **`:atomics` ~6,4× menor** |
| DFS | 3,7% | 0,10 MB | 0,38 MB | **ETS ~3,6× menor** |
| A* | 2,8–3,9% | 0,21 MB | 0,77 MB | **ETS ~3,6× menor** |

**Por quê:** `:atomics` aloca o vetor completo (`rows * cols` posições) de uma vez,
independente de quantas células são realmente usadas — é um custo fixo. `ETS` só gasta
memória pelas entradas que de fato insere, mas paga um overhead por entrada (estrutura de
tabela hash). Como BFS e Dijkstra, na malha usada nos testes, exploram a maior parte da
região alcançável antes de parar (processam nós em ordem de distância/custo crescente),
o custo fixo do `:atomics` compensa. Já A* (guiado pela heurística de Manhattan) e DFS
(nesse mapa específico, por causa da ordem de exploração das direções) terminam
visitando uma fração pequena do grid — nesse regime esparso, pagar pelo vetor inteiro é
desperdício, e a tabela hash esparsa do ETS sai na frente.

**Decisão tomada nesta entrega:** apliquei `:atomics` de forma uniforme nos 4 algoritmos,
como solicitado. Isso é uma escolha defensável — o ganho em BFS/Dijkstra é grande e o
"prejuízo" em DFS/A* é pequeno em termos absolutos (algumas centenas de KB) — mas o dado
honesto é que a escolha estruturalmente ótima seria uma versão **híbrida**
(`:atomics` para BFS/Dijkstra, `ETS` para DFS/A*). Fica registrado aqui como próximo passo
possível, caso vocês queiram extrair o máximo de cada algoritmo individualmente para o
relatório.

---

## Metodologia de validação (ambas as rodadas)

1. **Corretude**: as três versões (`MapSet` original, `ETS`, `:atomics`) rodadas lado a
   lado nos mesmos 4 mapas, comparando o booleano de retorno.
2. **Estabilidade sob repetição**: laço de 500 iterações × 4 algoritmos chamando a versão
   corrente, simulando o padrão de chamada do Benchee, checando ausência de erros/vazamento.
3. **Memória**: duas técnicas —
   - Grosseira: `Process.info(pid, :memory)` de um processo isolado logo após a chamada
     (sensível a efeitos de arredondamento de heap do BEAM — útil para diferenças grandes,
     como a Rodada 1, mas ruidosa demais para diferenças pequenas).
   - Precisa: `:ets.info(tabela, :memory)` (em words) contra o tamanho teórico do
     `:atomics` (`rows * cols * 8` bytes) — foi essa técnica que revelou a tabela de
     trade-off acima.

**Limitação**: este ambiente de sandbox não tem acesso a hex.pm, então não foi possível
rodar `mix run benchmark.exs` com o Benchee real (que é a metodologia oficial do projeto).
Os números acima vêm de instrumentação manual equivalente. Recomendo rodar
`mix deps.get && mix run benchmark.exs mapas/seu_labirinto.txt` no ambiente de vocês para
obter os números oficiais (tempo + `memory_time` do Benchee) e usar esses no relatório.
