defmodule SymphonyElixirWeb.SettingsLive do
  @moduledoc """
  Basic profile/settings surface for dashboard-level account controls.
  """

  use Phoenix.LiveView, layout: {SymphonyElixirWeb.Layouts, :app}

  alias SymphonyElixir.ProfileSettings
  alias SymphonyElixirWeb.{Endpoint, Presenter}

  @impl true
  def mount(_params, _session, socket) do
    settings = ProfileSettings.fetch()

    {:ok,
     socket
     |> assign_settings(settings)
     |> assign(:notice, nil)
     |> assign(:latest_insight, List.first(settings.insight_history))}
  end

  @impl true
  def handle_event("save_contact", %{"profile" => %{"email" => email, "phone" => phone}}, socket) do
    settings = ProfileSettings.update_contact(email, phone)

    {:noreply,
     socket
     |> assign_settings(settings)
     |> assign(:notice, "Contact settings saved.")}
  end

  @impl true
  def handle_event("save_call_pin", %{"profile" => %{"call_pin" => call_pin}}, socket) do
    case ProfileSettings.update_call_pin(call_pin) do
      {:ok, settings} ->
        {:noreply,
         socket
         |> assign_settings(settings)
         |> assign(:notice, "Phone-agent call PIN saved.")}

      {:error, :invalid_pin} ->
        {:noreply,
         socket
         |> assign(:notice, "PIN must be 4 to 8 digits.")}
    end
  end

  @impl true
  def handle_event("generate_insight", _params, socket) do
    insight = build_insight(ProfileSettings.fetch())
    settings = ProfileSettings.append_insight(insight)

    {:noreply,
     socket
     |> assign_settings(settings)
     |> assign(:latest_insight, insight)
     |> assign(:notice, "Insight generated.")}
  end

  @impl true
  def handle_event("logout", _params, socket) do
    ProfileSettings.clear()

    {:noreply, redirect(socket, to: "/")}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <section class="dashboard-shell settings-shell">
      <header class="hero-card">
        <div class="hero-grid">
          <div>
            <p class="eyebrow">
              Profile
            </p>
            <h1 class="hero-title settings-title">
              Settings
            </h1>
            <p class="hero-copy">
              Basic account controls for contact details, call PIN configuration, and runtime insight generation.
            </p>
          </div>

          <div class="status-stack settings-actions">
            <a class="subtle-button nav-pill" href="/">Back to Dashboard</a>
          </div>
        </div>
      </header>

      <%= if @notice do %>
        <section class="section-card settings-notice" role="status">
          <p class="section-copy"><%= @notice %></p>
        </section>
      <% end %>

      <section class="section-card settings-card">
        <div class="section-header">
          <div>
            <h2 class="section-title">Contact</h2>
            <p class="section-copy">Change email and phone number used for notifications.</p>
          </div>
        </div>

        <form class="settings-form" phx-submit="save_contact">
          <label for="profile-email">Email</label>
          <input id="profile-email" type="email" name="profile[email]" value={@email} autocomplete="email" />

          <label for="profile-phone">Phone number</label>
          <input
            id="profile-phone"
            type="tel"
            name="profile[phone]"
            value={@phone}
            autocomplete="tel"
            placeholder="+1 415 555 0100"
          />

          <div class="settings-form-actions">
            <button type="submit">Save Contact</button>
          </div>
        </form>
      </section>

      <section class="section-card settings-card">
        <div class="section-header">
          <div>
            <h2 class="section-title">Phone Agent</h2>
            <p class="section-copy">Set the PIN used by call-ren phone-agent flows.</p>
          </div>
        </div>

        <form class="settings-form" phx-submit="save_call_pin">
          <label for="call-pin">Call PIN</label>
          <input
            id="call-pin"
            type="password"
            name="profile[call_pin]"
            value={@call_pin}
            inputmode="numeric"
            pattern="[0-9]{4,8}"
            placeholder="4-8 digits"
          />

          <div class="settings-form-actions">
            <button type="submit">Save Call PIN</button>
          </div>
        </form>
      </section>

      <section class="section-card settings-card">
        <div class="section-header">
          <div>
            <h2 class="section-title">Insight Generation</h2>
            <p class="section-copy">Generate an operational insight from the current runtime snapshot.</p>
          </div>
        </div>

        <div class="settings-form-actions">
          <button type="button" phx-click="generate_insight">Generate Insight</button>
        </div>

        <%= if @latest_insight do %>
          <pre class="code-panel settings-insight"><%= @latest_insight %></pre>
        <% end %>
      </section>

      <section class="section-card settings-card settings-card-danger">
        <div class="section-header">
          <div>
            <h2 class="section-title">Session</h2>
            <p class="section-copy">Log out of this dashboard session.</p>
          </div>
        </div>

        <div class="settings-form-actions">
          <button type="button" class="danger-button" phx-click="logout">Log Out</button>
        </div>
      </section>
    </section>
    """
  end

  defp assign_settings(socket, settings) do
    socket
    |> assign(:email, settings.email)
    |> assign(:phone, settings.phone)
    |> assign(:call_pin, settings.call_pin)
    |> assign(:insight_history, settings.insight_history)
    |> assign(:updated_at, settings.updated_at)
  end

  defp build_insight(settings) do
    payload = Presenter.state_payload(orchestrator(), snapshot_timeout_ms())

    case payload do
      %{error: %{code: code, message: message}} ->
        "Insight unavailable (#{code}): #{message}."

      %{counts: counts, codex_totals: codex_totals, running: running} = runtime_payload ->
        insight_from_runtime_payload(runtime_payload, settings, counts, codex_totals, running)
    end
  end

  defp insight_from_runtime_payload(_payload, settings, counts, codex_totals, running) do
    "Runtime snapshot: #{counts.running} running, #{counts.retrying} retrying, #{codex_totals.total_tokens || 0} total tokens. " <>
      "#{issue_summary(running)} #{contact_summary(settings)} #{pin_summary(settings)}"
  end

  defp issue_summary(running) do
    case List.first(running) do
      %{issue_identifier: identifier, state: state} ->
        "Top active issue: #{identifier} (#{state})."

      _ ->
        "No active issue currently running."
    end
  end

  defp contact_summary(settings) do
    case String.trim(settings.phone) do
      "" -> "No phone number is configured for call follow-ups."
      phone -> "Phone follow-up channel: #{phone}."
    end
  end

  defp pin_summary(settings) do
    case String.trim(settings.call_pin) do
      "" -> "Phone-agent PIN is not configured."
      _ -> "Phone-agent PIN is configured for call-ren."
    end
  end

  defp orchestrator do
    Endpoint.config(:orchestrator) || SymphonyElixir.Orchestrator
  end

  defp snapshot_timeout_ms do
    Endpoint.config(:snapshot_timeout_ms) || 15_000
  end
end
