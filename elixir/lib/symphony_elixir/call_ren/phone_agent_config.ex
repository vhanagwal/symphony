defmodule SymphonyElixir.CallRen.PhoneAgentConfig do
  @moduledoc """
  Stores call-ren phone-agent runtime settings that can be updated from UI.
  """

  @pin_key {__MODULE__, :phone_call_pin}

  @spec set_phone_call_pin(String.t()) :: :ok
  def set_phone_call_pin(pin) when is_binary(pin) do
    :persistent_term.put(@pin_key, pin)
    :ok
  end

  @spec phone_call_pin() :: String.t()
  def phone_call_pin do
    :persistent_term.get(@pin_key, "")
  end

  @spec clear_phone_call_pin() :: :ok
  def clear_phone_call_pin do
    :persistent_term.erase(@pin_key)
    :ok
  rescue
    ArgumentError -> :ok
  end
end
