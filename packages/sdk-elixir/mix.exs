defmodule StablecoinHotSubmit.MixProject do
  use Mix.Project

  def project do
    [
      app: :stablecoin_hot_submit,
      version: "0.1.0",
      elixir: "~> 1.15",
      start_permanent: Mix.env() == :prod,
      deps: deps(),
      description:
        "Submit stablecoin businesses and products to the stablecoin.hot directory using an API token.",
      package: package(),
      source_url: "https://github.com/payzum-hq/stablecoin-hot-sdks",
      homepage_url: "https://stablecoin.hot",
      docs: [main: "StablecoinHotSubmit"]
    ]
  end

  def application do
    [extra_applications: [:logger, :inets, :ssl]]
  end

  defp deps do
    [
      {:jason, "~> 1.4"}
    ]
  end

  defp package do
    [
      name: "stablecoin_hot_submit",
      licenses: ["MIT"],
      files: ["lib", "mix.exs", "README.md", "LICENSE"],
      links: %{
        "Homepage" => "https://stablecoin.hot",
        "GitHub" => "https://github.com/payzum-hq/stablecoin-hot-sdks",
        "Source" =>
          "https://github.com/payzum-hq/stablecoin-hot-sdks/tree/main/packages/sdk-elixir"
      }
    ]
  end
end
