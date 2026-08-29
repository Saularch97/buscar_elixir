defmodule MazeLoader do
  @doc """
  Lê um arquivo .txt e retorna: {grid_tupla, start_id, target_id, rows, cols}
  """
  def load(filepath) do
    # 1. Lê o arquivo e separa por linhas, ignorando linhas em branco
    lines =
      File.read!(filepath)
      |> String.split("\n", trim: true)
      |> Enum.map(&String.trim/1) # Remove os \r invisíveis do Windows

    # 2. Descobre o tamanho do mapa
    rows = length(lines)
    cols = String.length(hd(lines))

    # 3. Converte a lista de Strings para a matriz super-rápida (Tupla de Tuplas)
    grid =
      lines
      |> Enum.map(fn line ->
        String.graphemes(line) |> List.to_tuple()
      end)
      |> List.to_tuple()

    # 4. Escaneia a matriz para achar os IDs 1D da Entrada e Saída
    {start_id, target_id} = find_points(lines, cols)

    # Retorna o "pacote" completo que o benchmark precisa
    {grid, start_id, target_id, rows, cols}
  end

  # Função auxiliar para rastrear as letras 'E' e 'S' calculando o ID 1D
  defp find_points(lines, cols) do
    lines
    |> Enum.with_index()
    |> Enum.reduce({nil, nil}, fn {line, y}, {s_acc, t_acc} ->
      chars = String.graphemes(line)

      s_idx = Enum.find_index(chars, &(&1 == "E"))
      t_idx = Enum.find_index(chars, &(&1 == "S"))

      new_start = if s_idx, do: y * cols + s_idx, else: s_acc
      new_target = if t_idx, do: y * cols + t_idx, else: t_acc

      {new_start, new_target}
    end)
  end
end
