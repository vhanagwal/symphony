defmodule SymphonyElixir.ProfileSettings do
  @moduledoc """
  In-memory profile/settings store for the observability dashboard.
  """

  alias SymphonyElixir.CallRen.PhoneAgentConfig

  @settings_key {__MODULE__, :settings}

  @typedoc "Profile/settings payload exposed to the settings view."
  @type t :: %{
          email: String.t(),
          phone: String.t(),
          call_pin: String.t(),
          insight_history: [String.t()],
          updated_at: DateTime.t() | nil
        }

  @spec fetch() :: t()
  def fetch do
    default_settings()
    |> Map.merge(:persistent_term.get(@settings_key, %{}))
    |> Map.put(:call_pin, PhoneAgentConfig.phone_call_pin())
  end

  @spec update_contact(String.t(), String.t()) :: t()
  def update_contact(email, phone) when is_binary(email) and is_binary(phone) do
    settings =
      fetch()
      |> Map.put(:email, String.trim(email))
      |> Map.put(:phone, String.trim(phone))
      |> touch_updated_at()

    persist(settings)
  end

  @spec update_call_pin(String.t()) :: {:ok, t()} | {:error, :invalid_pin}
  def update_call_pin(pin) when is_binary(pin) do
    normalized_pin = String.trim(pin)

    if valid_pin?(normalized_pin) do
      :ok = PhoneAgentConfig.set_phone_call_pin(normalized_pin)

      settings =
        fetch()
        |> Map.put(:call_pin, normalized_pin)
        |> touch_updated_at()

      {:ok, persist(settings)}
    else
      {:error, :invalid_pin}
    end
  end

  @spec append_insight(String.t()) :: t()
  def append_insight(insight) when is_binary(insight) do
    settings = fetch()

    trimmed_history =
      [String.trim(insight) | settings.insight_history]
      |> Enum.reject(&(&1 == ""))
      |> Enum.take(5)

    settings
    |> Map.put(:insight_history, trimmed_history)
    |> touch_updated_at()
    |> persist()
  end

  @spec clear() :: t()
  def clear do
    :ok = PhoneAgentConfig.clear_phone_call_pin()
    persist(default_settings())
  end

  defp persist(settings) do
    persisted = Map.drop(settings, [:call_pin])
    :persistent_term.put(@settings_key, persisted)
    settings
  end

  defp touch_updated_at(settings) do
    Map.put(settings, :updated_at, DateTime.utc_now() |> DateTime.truncate(:second))
  end

  defp valid_pin?(pin) do
    pin =~ ~r/^\d{4,8}$/
  end

  defp default_settings do
    %{
      email: "",
      phone: "",
      call_pin: "",
      insight_history: [],
      updated_at: nil
    }
  end
end
