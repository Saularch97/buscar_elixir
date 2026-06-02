# 1. Montamos um grafo de exemplo
graph = %{
  :A => [{:B, 1}, {:C, 4}],
  :B => [{:A, 1}, {:D, 2}, {:E, 5}],
  :C => [{:A, 4}, {:D, 1}, {:F, 3}],
  :D => [{:B, 2}, {:C, 1}, {:E, 1}, {:F, 2}],
  :E => [{:B, 5}, {:D, 1}, {:G, 2}],
  :F => [{:C, 3}, {:D, 2}, {:G, 4}],
  :G => [{:E, 2}, {:F, 4}]
}

# 2. Definimos início, fim e uma heurística simples para o A*
start_node = :A
end_node = :G
heuristica = fn _node, _target -> 0 end # Heurística zerada (atua como Dijkstra para teste)

IO.puts "Iniciando o Benchmark da Iniciação Científica..."

# 3. Executamos o comparativo de performance
Benchee.run(
  %{
    "DFS"      => fn -> GraphSearch.dfs(graph, start_node, end_node) end,
    "BFS"      => fn -> GraphSearch.bfs(graph, start_node, end_node) end,
    "Dijkstra" => fn -> GraphSearch.dijkstra(graph, start_node, end_node) end,
    "A*"       => fn -> GraphSearch.a_star(graph, start_node, end_node, heuristica) end
  },
  time: 3, # Tempo (em segundos) que ele vai ficar rodando cada algoritmo para tirar a média
  memory_time: 1 # Tempo para medir o consumo de memória
)
