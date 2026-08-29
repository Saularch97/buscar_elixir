# Captura o argumento passado no terminal (ex: mix run benchmark.exs mapas/labirinto.txt)
caminho_arquivo =
  case System.argv() do
    [arquivo | _rest] -> arquivo
    [] ->
      IO.puts("Erro: Você precisa informar o caminho do labirinto.")
      IO.puts("Uso: mix run benchmark.exs mapas/labirinto.txt")
      System.halt(1)
  end

IO.puts("Carregando mapa: #{caminho_arquivo}...")

# 1. O Leitor de Arquivos gera a Tupla O(1) e os parâmetros
{grid, start_id, target_id, rows, cols} = MazeLoader.load(caminho_arquivo)

IO.puts("Mapa carregado! Dimensões: #{rows}x#{cols}")
IO.puts("Iniciando o Benchmark da Iniciação Científica...\n")

# 2. Benchee dispara a corrida com os motores atualizados
Benchee.run(
  %{
    "1. DFS"      => fn -> GridSearch.dfs(grid, start_id, target_id, rows, cols) end,
    "2. BFS"      => fn -> GridSearch.bfs(grid, start_id, target_id, rows, cols) end,
    "3. Dijkstra" => fn -> GridSearch.dijkstra(grid, start_id, target_id, rows, cols) end,
    "4. A*"       => fn -> GridSearch.a_star(grid, start_id, target_id, rows, cols) end
  },
  time: 3,        # 3 segundos rodando o algoritmo repetidamente para tirar a média
  memory_time: 1  # 1 segundo dedicado a monitorar o Garbage Collector
)
