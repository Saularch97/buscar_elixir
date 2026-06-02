# Fila de Prioridade O(log N) usando Árvores Balanceadas (gb_trees) do Erlang
defmodule PriorityQueue do
  def new(), do: :gb_trees.empty()

  def push(pq, priority, item) do
    case :gb_trees.lookup(priority, pq) do
      :none -> :gb_trees.insert(priority, [item], pq)
      {:value, items} -> :gb_trees.update(priority, [item | items], pq)
    end
  end

  def pop(pq) do
    if :gb_trees.is_empty(pq) do
      :empty
    else
      {priority, items, new_pq} = :gb_trees.take_smallest(pq)
      case items do
        [item] -> {{priority, item}, new_pq}
        [item | rest] -> {{priority, item}, :gb_trees.insert(priority, rest, new_pq)}
      end
    end
  end
end

defmodule GraphSearch do
  # ==========================================
  # 1. DEPTH-FIRST SEARCH (DFS)
  # ==========================================
  def dfs(graph, start, target) do
    dfs_explore(graph, start, target, MapSet.new(), [])
  end

  defp dfs_explore(_graph, current, target, _visited, path) when current == target do
    Enum.reverse([current | path]) # Caminho encontrado!
  end

  defp dfs_explore(graph, current, target, visited, path) do
    if MapSet.member?(visited, current) do
      nil
    else
      visited = MapSet.put(visited, current)

      # Retorna vizinhos e itera usando reduce_while para parar assim que encontrar o alvo
      neighbors = Map.get(graph, current, []) |> Enum.map(fn {n, _weight} -> n end)

      Enum.reduce_while(neighbors, nil, fn neighbor, _acc ->
        case dfs_explore(graph, neighbor, target, visited, [current | path]) do
          nil -> {:cont, nil}
          res -> {:halt, res}
        end
      end)
    end
  end

  # ==========================================
  # 2. BREADTH-FIRST SEARCH (BFS)
  # ==========================================
  def bfs(graph, start, target) do
    # Iniciamos a fila com o caminho contendo apenas o nó inicial
    q = :queue.in([start], :queue.new())
    do_bfs(graph, q, MapSet.new([start]), target)
  end

  defp do_bfs(graph, queue, visited, target) do
    case :queue.out(queue) do
      {:empty, _} -> nil # Fila vazia, caminho não encontrado

      {{:value, path}, queue_rest} ->
        current = hd(path)

        if current == target do
          Enum.reverse(path)
        else
          neighbors = Map.get(graph, current, []) |> Enum.map(fn {n, _} -> n end)

          # Acumula novos vizinhos na fila e marca como visitados
          {new_queue, new_visited} =
            Enum.reduce(neighbors, {queue_rest, visited}, fn neighbor, {q, v} ->
              if MapSet.member?(v, neighbor) do
                {q, v}
              else
                {:queue.in([neighbor | path], q), MapSet.put(v, neighbor)}
              end
            end)

          do_bfs(graph, new_queue, new_visited, target)
        end
    end
  end

  # ==========================================
  # 3. DIJKSTRA
  # ==========================================
  def dijkstra(graph, start, target) do
    # Armazena {CustoAtual, Caminho} na fila de prioridade (A chave de prioridade é o custo)
    pq = PriorityQueue.push(PriorityQueue.new(), 0, {start, [start]})
    do_dijkstra(graph, pq, MapSet.new(), target)
  end

  defp do_dijkstra(graph, pq, visited, target) do
    case PriorityQueue.pop(pq) do
      :empty -> nil

      {{cost, {current, path}}, pq_rest} ->
        if current == target do
          {cost, Enum.reverse(path)} # Retorna o Custo Total e o Caminho
        else
          if MapSet.member?(visited, current) do
            do_dijkstra(graph, pq_rest, visited, target)
          else
            visited_new = MapSet.put(visited, current)
            neighbors = Map.get(graph, current, [])

            pq_new = Enum.reduce(neighbors, pq_rest, fn {neighbor, weight}, pq_acc ->
              if MapSet.member?(visited_new, neighbor) do
                pq_acc
              else
                PriorityQueue.push(pq_acc, cost + weight, {neighbor, [neighbor | path]})
              end
            end)

            do_dijkstra(graph, pq_new, visited_new, target)
          end
        end
    end
  end

  # ==========================================
  # 4. A* (A-Star)
  # ==========================================
  # Requer uma função heurística: heuristic_fn.(node, target) -> estimativa de custo
  def a_star(graph, start, target, heuristic_fn) do
    # O PQ agora ordena pelo "f_score", mas também precisamos guardar o custo real passado.
    # Estrutura: prioridade = f_score, item = {custo_real, {atual, caminho}}
    h_start = heuristic_fn.(start, target)
    pq = PriorityQueue.push(PriorityQueue.new(), h_start, {0, {start, [start]}})

    do_a_star(graph, pq, MapSet.new(), target, heuristic_fn)
  end

  defp do_a_star(graph, pq, visited, target, h_fn) do
    case PriorityQueue.pop(pq) do
      :empty -> nil

      {{_f_score, {cost, {current, path}}}, pq_rest} ->
        if current == target do
          {cost, Enum.reverse(path)}
        else
          if MapSet.member?(visited, current) do
            do_a_star(graph, pq_rest, visited, target, h_fn)
          else
            visited_new = MapSet.put(visited, current)
            neighbors = Map.get(graph, current, [])

            pq_new = Enum.reduce(neighbors, pq_rest, fn {neighbor, weight}, pq_acc ->
              if MapSet.member?(visited_new, neighbor) do
                pq_acc
              else
                new_cost = cost + weight
                f_score = new_cost + h_fn.(neighbor, target)

                PriorityQueue.push(pq_acc, f_score, {new_cost, {neighbor, [neighbor | path]}})
              end
            end)

            do_a_star(graph, pq_new, visited_new, target, h_fn)
          end
        end
    end
  end
end
