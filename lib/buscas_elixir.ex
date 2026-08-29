# A Fila de Prioridade O(log N) original do seu colega (Mantida intacta!)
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

defmodule GridSearch do
  # Direções cardeais: Cima, Baixo, Esquerda, Direita
  @directions [{-1, 0}, {1, 0}, {0, -1}, {0, 1}]

  # ==========================================
  # 1. DEPTH-FIRST SEARCH (DFS)
  # ==========================================
  def dfs(grid, start_id, target_id, rows, cols) do
    # Usamos uma lista como Pilha (LIFO)
    do_dfs(grid, [start_id], MapSet.new(), target_id, rows, cols)
  end

  defp do_dfs(_grid, [], _visited, _target_id, _rows, _cols), do: false

  defp do_dfs(grid, [current_id | rest_stack], visited, target_id, rows, cols) do
    if current_id == target_id do
      true
    else
      if MapSet.member?(visited, current_id) do
        do_dfs(grid, rest_stack, visited, target_id, rows, cols)
      else
        v_new = MapSet.put(visited, current_id)

        # Desempacotamento 1D -> 2D
        x = rem(current_id, cols)
        y = div(current_id, cols)

        new_stack = Enum.reduce(@directions, rest_stack, fn {dx, dy}, acc_stack ->
          nx = x + dx
          ny = y + dy

          # Checagem de Limites da Matriz (Obstáculo do C/Python)
          if nx >= 0 and nx < cols and ny >= 0 and ny < rows do
            n_id = ny * cols + nx
            if not MapSet.member?(v_new, n_id) do
              # Leitura O(1) da matriz (usando Tupla de Tuplas)
              val = elem(elem(grid, ny), nx)

              if val == "1" or val == "S" do
                [n_id | acc_stack] # Push na Pilha
              else
                acc_stack
              end
            else
              acc_stack
            end
          else
            acc_stack
          end
        end)

        do_dfs(grid, new_stack, v_new, target_id, rows, cols)
      end
    end
  end

  # ==========================================
  # 2. BREADTH-FIRST SEARCH (BFS)
  # ==========================================
  def bfs(grid, start_id, target_id, rows, cols) do
    # Usamos a biblioteca :queue nativa (FIFO O(1))
    q = :queue.in(start_id, :queue.new())
    do_bfs(grid, q, MapSet.new([start_id]), target_id, rows, cols)
  end

  defp do_bfs(grid, queue, visited, target_id, rows, cols) do
    case :queue.out(queue) do
      {:empty, _} -> false
      {{:value, current_id}, q_rest} ->
        if current_id == target_id do
          true
        else
          x = rem(current_id, cols)
          y = div(current_id, cols)

          {new_q, new_v} = Enum.reduce(@directions, {q_rest, visited}, fn {dx, dy}, {acc_q, acc_v} ->
            nx = x + dx
            ny = y + dy

            if nx >= 0 and nx < cols and ny >= 0 and ny < rows do
              n_id = ny * cols + nx
              if not MapSet.member?(acc_v, n_id) do
                val = elem(elem(grid, ny), nx)

                if val == "1" or val == "S" do
                  # Enfileira e já marca como visitado para evitar loops
                  {:queue.in(n_id, acc_q), MapSet.put(acc_v, n_id)}
                else
                  {acc_q, acc_v}
                end
              else
                {acc_q, acc_v}
              end
            else
              {acc_q, acc_v}
            end
          end)

          do_bfs(grid, new_q, new_v, target_id, rows, cols)
        end
    end
  end

  # ==========================================
  # 3. DIJKSTRA
  # ==========================================
  def dijkstra(grid, start_id, target_id, rows, cols) do
    # Insere apenas o Custo e o ID no Min-Heap (Sem caminho!)
    pq = PriorityQueue.push(PriorityQueue.new(), 0, start_id)
    do_dijkstra(grid, pq, MapSet.new(), target_id, rows, cols)
  end

  defp do_dijkstra(grid, pq, visited, target_id, rows, cols) do
    case PriorityQueue.pop(pq) do
      :empty -> false
      {{cost, current_id}, pq_rest} ->
        if current_id == target_id do
          true
        else
          # Lazy Dijkstra (Ignora visitados previamente)
          if MapSet.member?(visited, current_id) do
            do_dijkstra(grid, pq_rest, visited, target_id, rows, cols)
          else
            v_new = MapSet.put(visited, current_id)
            x = rem(current_id, cols)
            y = div(current_id, cols)

            pq_new = Enum.reduce(@directions, pq_rest, fn {dx, dy}, acc_pq ->
              nx = x + dx
              ny = y + dy

              if nx >= 0 and nx < cols and ny >= 0 and ny < rows do
                n_id = ny * cols + nx
                if not MapSet.member?(v_new, n_id) do
                  val = elem(elem(grid, ny), nx)

                  if val == "1" or val == "S" do
                    novo_custo = cost + 1
                    PriorityQueue.push(acc_pq, novo_custo, n_id)
                  else
                    acc_pq
                  end
                else
                  acc_pq
                end
              else
                acc_pq
              end
            end)

            do_dijkstra(grid, pq_new, v_new, target_id, rows, cols)
          end
        end
    end
  end

  # ==========================================
  # 4. A* (A-Star) - Com Distância de Manhattan Nativa
  # ==========================================
  def a_star(grid, start_id, target_id, rows, cols) do
    h_start = manhattan(start_id, target_id, cols)
    # Estrutura: prioridade_f, {custo_g, current_id}
    pq = PriorityQueue.push(PriorityQueue.new(), h_start, {0, start_id})
    do_a_star(grid, pq, MapSet.new(), target_id, rows, cols)
  end

  defp do_a_star(grid, pq, visited, target_id, rows, cols) do
    case PriorityQueue.pop(pq) do
      :empty -> false
      {{_f_score, {g_cost, current_id}}, pq_rest} ->
        if current_id == target_id do
          true
        else
          if MapSet.member?(visited, current_id) do
            do_a_star(grid, pq_rest, visited, target_id, rows, cols)
          else
            v_new = MapSet.put(visited, current_id)
            x = rem(current_id, cols)
            y = div(current_id, cols)

            pq_new = Enum.reduce(@directions, pq_rest, fn {dx, dy}, acc_pq ->
              nx = x + dx
              ny = y + dy

              if nx >= 0 and nx < cols and ny >= 0 and ny < rows do
                n_id = ny * cols + nx
                if not MapSet.member?(v_new, n_id) do
                  val = elem(elem(grid, ny), nx)

                  if val == "1" or val == "S" do
                    novo_g = g_cost + 1
                    novo_h = manhattan(n_id, target_id, cols)
                    novo_f = novo_g + novo_h

                    PriorityQueue.push(acc_pq, novo_f, {novo_g, n_id})
                  else
                    acc_pq
                  end
                else
                  acc_pq
                end
              else
                acc_pq
              end
            end)

            do_a_star(grid, pq_new, v_new, target_id, rows, cols)
          end
        end
    end
  end

  # Função Auxiliar: Heurística Distância de Manhattan
  defp manhattan(id_atual, id_alvo, cols) do
    x1 = rem(id_atual, cols)
    y1 = div(id_atual, cols)
    x2 = rem(id_alvo, cols)
    y2 = div(id_alvo, cols)

    abs(x1 - x2) + abs(y1 - y2)
  end
end
