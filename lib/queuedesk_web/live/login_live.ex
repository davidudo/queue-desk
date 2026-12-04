defmodule QueueDeskWeb.LoginLive do
  use QueueDeskWeb, :live_view

  @impl true
  def mount(_params, _session, socket) do
    if socket.assigns[:current_user] do
      {:ok, push_navigate(socket, to: ~p"/dashboard")}
    else
      {:ok,
       assign(socket,
         page_title: "Sign In",
         form: to_form(%{"email" => "", "password" => ""})
       )}
    end
  end

  @impl true
  def handle_event("quick_fill", %{"email" => email, "password" => password}, socket) do
    {:noreply, assign(socket, form: to_form(%{"email" => email, "password" => password}))}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash} current_user={nil}>
      <div class="flex min-h-screen items-center justify-center p-4">
        <div class="w-full max-w-md space-y-6 rounded-2xl border border-base-300 bg-base-100 p-8 shadow-lg">
          <div class="space-y-2 text-center">
            <div class="mx-auto flex h-12 w-12 items-center justify-center rounded-xl bg-primary text-primary-content text-xl font-bold shadow">
              Q
            </div>
            <h1 class="text-2xl font-bold tracking-tight">QueueDesk</h1>
            <p class="text-sm text-base-content/60">
              Northstar Cloud · FlowOps Support Workspace
            </p>
          </div>

          <.form for={@form} action={~p"/login"} method="post" id="login-form" class="space-y-4">
            <.input
              field={@form[:email]}
              type="email"
              label="Email address"
              placeholder="agent1@queuedesk.local"
              required
            />
            <.input
              field={@form[:password]}
              type="password"
              label="Password"
              placeholder="••••••••••••"
              required
            />
            <button type="submit" id="login-submit" class="btn btn-primary w-full">
              Sign in
            </button>
          </.form>

          <div class="divider text-xs text-base-content/50">Quick Demo Accounts</div>

          <div class="grid grid-cols-3 gap-2">
            <button
              type="button"
              id="quick-admin"
              phx-click="quick_fill"
              phx-value-email="admin@queuedesk.local"
              phx-value-password="QueueDesk!Admin2026"
              class="btn btn-outline btn-xs"
            >
              Admin
            </button>
            <button
              type="button"
              id="quick-supervisor"
              phx-click="quick_fill"
              phx-value-email="supervisor@queuedesk.local"
              phx-value-password="QueueDesk!Super2026"
              class="btn btn-outline btn-xs"
            >
              Supervisor
            </button>
            <button
              type="button"
              id="quick-agent"
              phx-click="quick_fill"
              phx-value-email="agent1@queuedesk.local"
              phx-value-password="QueueDesk!Agent2026"
              class="btn btn-outline btn-xs"
            >
              Agent
            </button>
          </div>
        </div>
      </div>
    </Layouts.app>
    """
  end
end
