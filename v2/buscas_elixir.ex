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
  # Otimização v2: como o ID do nó já é um inteiro denso em [0, rows*cols),
  # trocamos a tabela hash (ETS) por um vetor mutável de inteiros nativo
  # (:atomics). Não existe cálculo de hash nem busca em árvore/bucket:
  # "visitado?" vira um acesso direto por índice, O(1) real, sem overhead
  # de tabela. :atomics não precisa de delete explícito (ao contrário de
  # ETS) — é coletado pelo GC normal do processo como qualquer outro termo.
  def dfs(grid, start_id, target_id, rows, cols) do
    visited = :atomics.new(rows * cols, signed: false)
    do_dfs(grid, [start_id], visited, target_id, rows, cols)
  end

  defp do_dfs(_grid, [], _visited, _target_id, _rows, _cols), do: false

  defp do_dfs(grid, [current_id | rest_stack], visited, target_id, rows, cols) do
    cond do
      current_id == target_id ->
        true

      :atomics.get(visited, current_id + 1) == 1 ->
        do_dfs(grid, rest_stack, visited, target_id, rows, cols)

      true ->
        :atomics.put(visited, current_id + 1, 1)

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

              if :atomics.get(visited, n_id + 1) == 1 do
                acc_stack
              else
                # Leitura O(1) da matriz (usando Tupla de Tuplas)
                val = elem(elem(grid, ny), nx)

                if val == "1" or val == "S" do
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
    visited = :atomics.new(rows * cols, signed: false)
    :atomics.put(visited, start_id + 1, 1)
    q = :queue.in(start_id, :queue.new())

    do_bfs(grid, q, visited, target_id, rows, cols)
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

                if :atomics.get(visited, n_id + 1) == 1 do
                  acc_q
                else
                  val = elem(elem(grid, ny), nx)

                  if val == "1" or val == "S" do
                    # Marca como visitado já na enfileirada, evita duplicatas
                    :atomics.put(visited, n_id + 1, 1)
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
  # `best_cost` guarda `custo + 1` em cada posição (0 = "nunca relaxado",
  # já que 0 é o valor inicial de todo slot no :atomics). Isso evita ter
  # que inicializar o vetor inteiro com um valor de "infinito" na criação.
  def dijkstra(grid, start_id, target_id, rows, cols) do
    visited = :atomics.new(rows * cols, signed: false)
    best_cost = :atomics.new(rows * cols, signed: false)
    :atomics.put(best_cost, start_id + 1, 0 + 1)

    pq = PriorityQueue.push(PriorityQueue.new(), 0, start_id)
    do_dijkstra(grid, pq, visited, best_cost, target_id, rows, cols)
  end

  defp do_dijkstra(grid, pq, visited, best_cost, target_id, rows, cols) do
    case PriorityQueue.pop(pq) do
      :empty ->
        false

      {{cost, current_id}, pq_rest} ->
        cond do
          current_id == target_id ->
            true

          :atomics.get(visited, current_id + 1) == 1 ->
            do_dijkstra(grid, pq_rest, visited, best_cost, target_id, rows, cols)

          true ->
            :atomics.put(visited, current_id + 1, 1)
            x = rem(current_id, cols)
            y = div(current_id, cols)

            pq_new =
              Enum.reduce(@directions, pq_rest, fn {dx, dy}, acc_pq ->
                nx = x + dx
                ny = y + dy

                if nx >= 0 and nx < cols and ny >= 0 and ny < rows do
                  n_id = ny * cols + nx

                  if :atomics.get(visited, n_id + 1) == 1 do
                    acc_pq
                  else
                    val = elem(elem(grid, ny), nx)

                    if val == "1" or val == "S" do
                      novo_custo = cost + 1
                      existente = :atomics.get(best_cost, n_id + 1)

                      if existente == 0 or existente - 1 > novo_custo do
                        # 0 = nunca relaxado, ou o novo caminho é estritamente melhor
                        :atomics.put(best_cost, n_id + 1, novo_custo + 1)
                        PriorityQueue.push(acc_pq, novo_custo, n_id)
                      else
                        # já existe caminho igual ou melhor: não relaxa a aresta
                        acc_pq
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
  def a_star(grid, start_id, target_id, rows, cols) do
    visited = :atomics.new(rows * cols, signed: false)
    best_cost = :atomics.new(rows * cols, signed: false)
    :atomics.put(best_cost, start_id + 1, 0 + 1)

    h_start = manhattan(start_id, target_id, cols)
    # Estrutura: prioridade_f, {custo_g, current_id}
    pq = PriorityQueue.push(PriorityQueue.new(), h_start, {0, start_id})

    do_a_star(grid, pq, visited, best_cost, target_id, rows, cols)
  end

  defp do_a_star(grid, pq, visited, best_cost, target_id, rows, cols) do
    case PriorityQueue.pop(pq) do
      :empty ->
        false

      {{_f_score, {g_cost, current_id}}, pq_rest} ->
        cond do
          current_id == target_id ->
            true

          :atomics.get(visited, current_id + 1) == 1 ->
            do_a_star(grid, pq_rest, visited, best_cost, target_id, rows, cols)

          true ->
            :atomics.put(visited, current_id + 1, 1)
            x = rem(current_id, cols)
            y = div(current_id, cols)

            pq_new =
              Enum.reduce(@directions, pq_rest, fn {dx, dy}, acc_pq ->
                nx = x + dx
                ny = y + dy

                if nx >= 0 and nx < cols and ny >= 0 and ny < rows do
                  n_id = ny * cols + nx

                  if :atomics.get(visited, n_id + 1) == 1 do
                    acc_pq
                  else
                    val = elem(elem(grid, ny), nx)

                    if val == "1" or val == "S" do
                      novo_g = g_cost + 1
                      existente = :atomics.get(best_cost, n_id + 1)

                      if existente == 0 or existente - 1 > novo_g do
                        :atomics.put(best_cost, n_id + 1, novo_g + 1)
                        novo_h = manhattan(n_id, target_id, cols)
                        novo_f = novo_g + novo_h
                        PriorityQueue.push(acc_pq, novo_f, {novo_g, n_id})
                      else
                        acc_pq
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
