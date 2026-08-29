# BuscasElixir

mix local.hex --force # instala gerenciador de pacotes
mix deps.get  # baixa o benchee
mix run benchmark.exs mazes/ferramenta/mapa_caverna_128x128_invalido_20260711_113617.txt

## Installation

If [available in Hex](https://hex.pm/docs/publish), the package can be installed
by adding `buscas_elixir` to your list of dependencies in `mix.exs`:

```elixir
def deps do
  [
    {:buscas_elixir, "~> 0.1.0"}
  ]
end
```

Documentation can be generated with [ExDoc](https://github.com/elixir-lang/ex_doc)
and published on [HexDocs](https://hexdocs.pm). Once published, the docs can
be found at [https://hexdocs.pm/buscas_elixir](https://hexdocs.pm/buscas_elixir).

