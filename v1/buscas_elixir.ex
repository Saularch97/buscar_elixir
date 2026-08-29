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
  # Otimização (Diretriz 2.1): "visited" agora é uma tabela ETS (:set) em vez
  # de MapSet. Isso troca a recriação de uma estrutura persistente a cada
  # passo por leitura/escrita O(1) em uma tabela mutável nativa da BEAM.
  def dfs(grid, start_id, target_id, rows, cols) do
    visited = :ets.new(:dfs_visited, [:set, :private])

    try do
      do_dfs(grid, [start_id], visited, target_id, rows, cols)
    after
      :ets.delete(visited)
    end
  end

  defp do_dfs(_grid, [], _visited, _target_id, _rows, _cols), do: false

  defp do_dfs(grid, [current_id | rest_stack], visited, target_id, rows, cols) do
    cond do
      current_id == target_id ->
        true

      :ets.member(visited, current_id) ->
        do_dfs(grid, rest_stack, visited, target_id, rows, cols)

      true ->
        :ets.insert(visited, {current_id})

        # Desempacotamento 1D -> 2D
        x = rem(current_id, cols)
        y = div(current_id, cols)

        new_stack =
          Enum.reduce(@directions, rest_stack, fn {dx, dy}, acc_stack ->
            nx = x + dx
            ny = y + dy

            # Checagem de Limites da Matriz (Obstáculo do C/Python)
            if nx >= 0 and nx < cols and ny >= 0 and ny < rows do
              n_id = ny * cols + nx

              if :ets.member(visited, n_id) do
                acc_stack
              else
                # Leitura O(1) da matriz (usando Tupla de Tuplas)
                val = elem(elem(grid, ny), nx)

                if val == "1" or val == "S" do
                  # Push na Pilha
                  [n_id | acc_stack]
                else
                  acc_stack
                end
              end
            else
              acc_stack
            end
          end)

        do_dfs(grid, new_stack, visited, target_id, rows, cols)
    end
  end

  # ==========================================
  # 2. BREADTH-FIRST SEARCH (BFS)
  # ==========================================
  def bfs(grid, start_id, target_id, rows, cols) do
    visited = :ets.new(:bfs_visited, [:set, :private])
    :ets.insert(visited, {start_id})
    q = :queue.in(start_id, :queue.new())

    try do
      do_bfs(grid, q, visited, target_id, rows, cols)
    after
      :ets.delete(visited)
    end
  end

  defp do_bfs(grid, queue, visited, target_id, rows, cols) do
    case :queue.out(queue) do
      {:empty, _} ->
        false

      {{:value, current_id}, q_rest} ->
        if current_id == target_id do
          true
        else
          x = rem(current_id, cols)
          y = div(current_id, cols)

          new_q =
            Enum.reduce(@directions, q_rest, fn {dx, dy}, acc_q ->
              nx = x + dx
              ny = y + dy

              if nx >= 0 and nx < cols and ny >= 0 and ny < rows do
                n_id = ny * cols + nx

                if :ets.member(visited, n_id) do
                  acc_q
                else
                  val = elem(elem(grid, ny), nx)

                  if val == "1" or val == "S" do
                    # Marca como visitado já na enfileirada, evita duplicatas
                    :ets.insert(visited, {n_id})
                    :queue.in(n_id, acc_q)
                  else
                    acc_q
                  end
                end
              else
                acc_q
              end
            end)

          do_bfs(grid, new_q, visited, target_id, rows, cols)
        end
    end
  end

  # ==========================================
  # 3. DIJKSTRA
  # ==========================================
  # Otimização (Diretriz 2.1): duas tabelas ETS.
  #   - `visited`   -> nós já finalizados (Lazy Dijkstra, evita reprocessar).
  #   - `best_cost` -> "relaxamento de arestas": só empilha um vizinho na
  #     fila de prioridade se o novo custo for estritamente melhor que o
  #     melhor custo já conhecido para aquele nó. Isso é o que evita a fila
  #     de prioridade de encher com entradas obsoletas/duplicadas — a causa
  #     mais provável do estouro de 183 MB no Dijkstra original.
  def dijkstra(grid, start_id, target_id, rows, cols) do
    visited = :ets.new(:dijkstra_visited, [:set, :private])
    best_cost = :ets.new(:dijkstra_cost, [:set, :private])
    :ets.insert(best_cost, {start_id, 0})

    pq = PriorityQueue.push(PriorityQueue.new(), 0, start_id)

    try do
      do_dijkstra(grid, pq, visited, best_cost, target_id, rows, cols)
    after
      :ets.delete(visited)
      :ets.delete(best_cost)
    end
  end

  defp do_dijkstra(grid, pq, visited, best_cost, target_id, rows, cols) do
    case PriorityQueue.pop(pq) do
      :empty ->
        false

      {{cost, current_id}, pq_rest} ->
        cond do
          current_id == target_id ->
            true

          :ets.member(visited, current_id) ->
            do_dijkstra(grid, pq_rest, visited, best_cost, target_id, rows, cols)

          true ->
            :ets.insert(visited, {current_id})
            x = rem(current_id, cols)
            y = div(current_id, cols)

            pq_new =
              Enum.reduce(@directions, pq_rest, fn {dx, dy}, acc_pq ->
                nx = x + dx
                ny = y + dy

                if nx >= 0 and nx < cols and ny >= 0 and ny < rows do
                  n_id = ny * cols + nx

                  if :ets.member(visited, n_id) do
                    acc_pq
                  else
                    val = elem(elem(grid, ny), nx)

                    if val == "1" or val == "S" do
                      novo_custo = cost + 1

                      case :ets.lookup(best_cost, n_id) do
                        [{^n_id, existente}] when existente <= novo_custo ->
                          # já existe caminho igual ou melhor: não relaxa a aresta
                          acc_pq

                        _ ->
                          :ets.insert(best_cost, {n_id, novo_custo})
                          PriorityQueue.push(acc_pq, novo_custo, n_id)
                      end
                    else
                      acc_pq
                    end
                  end
                else
                  acc_pq
                end
              end)

            do_dijkstra(grid, pq_new, visited, best_cost, target_id, rows, cols)
        end
    end
  end

  # ==========================================
  # 4. A* (A-Star) - Com Distância de Manhattan Nativa
  # ==========================================
  # Mesma otimização de relaxamento via ETS do Dijkstra, comparando pelo
  # custo real do caminho (g_cost), não pelo f_score (que já inclui a
  # heurística e não é comparável entre nós diferentes).
  def a_star(grid, start_id, target_id, rows, cols) do
    visited = :ets.new(:astar_visited, [:set, :private])
    best_cost = :ets.new(:astar_cost, [:set, :private])
    :ets.insert(best_cost, {start_id, 0})

    h_start = manhattan(start_id, target_id, cols)
    # Estrutura: prioridade_f, {custo_g, current_id}
    pq = PriorityQueue.push(PriorityQueue.new(), h_start, {0, start_id})

    try do
      do_a_star(grid, pq, visited, best_cost, target_id, rows, cols)
    after
      :ets.delete(visited)
      :ets.delete(best_cost)
    end
  end

  defp do_a_star(grid, pq, visited, best_cost, target_id, rows, cols) do
    case PriorityQueue.pop(pq) do
      :empty ->
        false

      {{_f_score, {g_cost, current_id}}, pq_rest} ->
        cond do
          current_id == target_id ->
            true

          :ets.member(visited, current_id) ->
            do_a_star(grid, pq_rest, visited, best_cost, target_id, rows, cols)

          true ->
            :ets.insert(visited, {current_id})
            x = rem(current_id, cols)
            y = div(current_id, cols)

            pq_new =
              Enum.reduce(@directions, pq_rest, fn {dx, dy}, acc_pq ->
                nx = x + dx
                ny = y + dy

                if nx >= 0 and nx < cols and ny >= 0 and ny < rows do
                  n_id = ny * cols + nx

                  if :ets.member(visited, n_id) do
                    acc_pq
                  else
                    val = elem(elem(grid, ny), nx)

                    if val == "1" or val == "S" do
                      novo_g = g_cost + 1

                      case :ets.lookup(best_cost, n_id) do
                        [{^n_id, existente}] when existente <= novo_g ->
                          acc_pq

                        _ ->
                          :ets.insert(best_cost, {n_id, novo_g})
                          novo_h = manhattan(n_id, target_id, cols)
                          novo_f = novo_g + novo_h
                          PriorityQueue.push(acc_pq, novo_f, {novo_g, n_id})
                      end
                    else
                      acc_pq
                    end
                  end
                else
                  acc_pq
                end
              end)

            do_a_star(grid, pq_new, visited, best_cost, target_id, rows, cols)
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
