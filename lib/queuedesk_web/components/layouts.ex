defmodule QueueDeskWeb.Layouts do
  @moduledoc """
  This module holds layouts and related functionality
  used by your application.
  """
  use QueueDeskWeb, :html

  # Embed all files in layouts/* within this module.
  # The default root.html.heex file contains the HTML
  # skeleton of your application, namely HTML headers
  # and other static content.
  embed_templates "layouts/*"

  @doc """
  Renders your app layout.

  This function is typically invoked from every template,
  and it often contains your application menu, sidebar,
  or similar.

  ## Examples

      <Layouts.app flash={@flash}>
        <h1>Content</h1>
      </Layouts.app>

  """
  attr :flash, :map, required: true, doc: "the map of flash messages"
  attr :current_user, :any, default: nil, doc: "the currently authenticated user"
  attr :active_tab, :atom, default: :dashboard, doc: "the active navigation tab"

  attr :current_scope, :map,
    default: nil,
    doc: "the current [scope](https://phoenix.hexdocs.pm/scopes.html)"

  slot :inner_block, required: true

  def app(assigns) do
    ~H"""
    <%= if @current_user do %>
      <div class="flex min-h-screen bg-base-200/60 text-base-content">
        <aside class="hidden md:flex w-64 shrink-0 flex-col border-r border-base-300 bg-base-100">
          <div class="flex h-14 items-center justify-between border-b border-base-300 px-4">
            <.link
              navigate={~p"/dashboard"}
              class="flex items-center gap-2.5 font-bold tracking-tight"
            >
              <span class="flex h-7 w-7 items-center justify-center rounded-lg bg-primary text-primary-content text-sm font-bold shadow-sm">
                Q
              </span>
              <span class="text-base">QueueDesk</span>
            </.link>
            <span class="badge badge-xs badge-ghost font-mono">FlowOps</span>
          </div>

          <nav class="flex-1 space-y-1 p-3" aria-label="Primary navigation">
            <.link
              navigate={~p"/dashboard"}
              class={[
                "flex items-center gap-3 rounded-lg px-3 py-2 text-sm font-medium transition-colors",
                if(@active_tab == :dashboard,
                  do: "bg-primary/10 text-primary",
                  else: "text-base-content/70 hover:bg-base-200 hover:text-base-content"
                )
              ]}
            >
              <.icon name="hero-squares-2x2" class="size-4 shrink-0" />
              <span>Dashboard</span>
            </.link>

            <.link
              navigate={~p"/tickets"}
              class={[
                "flex items-center gap-3 rounded-lg px-3 py-2 text-sm font-medium transition-colors",
                if(@active_tab == :tickets,
                  do: "bg-primary/10 text-primary",
                  else: "text-base-content/70 hover:bg-base-200 hover:text-base-content"
                )
              ]}
            >
              <.icon name="hero-ticket" class="size-4 shrink-0" />
              <span>Tickets</span>
            </.link>

            <%= if QueueDesk.RBAC.has_any_permission?(@current_user, ["queues:manage", "users:manage", "audit:read", "queues:read"]) do %>
              <.link
                navigate={~p"/admin"}
                class={[
                  "flex items-center gap-3 rounded-lg px-3 py-2 text-sm font-medium transition-colors",
                  if(@active_tab == :admin,
                    do: "bg-primary/10 text-primary",
                    else: "text-base-content/70 hover:bg-base-200 hover:text-base-content"
                  )
                ]}
              >
                <.icon name="hero-shield-check" class="size-4 shrink-0" />
                <span>Administration</span>
              </.link>
            <% end %>
          </nav>

          <div class="border-t border-base-300 p-3 space-y-3">
            <div class="flex items-center justify-between">
              <div class="min-w-0">
                <p class="truncate text-sm font-semibold">{@current_user.full_name}</p>
                <p class="truncate text-xs text-base-content/60">
                  {@current_user.role &&
                    String.replace(@current_user.role.name, "_", " ") |> String.capitalize()}
                </p>
              </div>
              <.theme_toggle />
            </div>

            <.form for={%{}} action={~p"/logout"} method="delete" id="logout-form">
              <button
                type="submit"
                class="btn btn-ghost btn-sm w-full justify-start gap-2 text-base-content/70 hover:text-error"
              >
                <.icon name="hero-arrow-right-on-rectangle" class="size-4" />
                <span>Sign out</span>
              </button>
            </.form>
          </div>
        </aside>

        <div class="flex flex-1 flex-col min-w-0">
          <header class="flex md:hidden h-14 items-center justify-between border-b border-base-300 bg-base-100 px-4">
            <.link navigate={~p"/dashboard"} class="flex items-center gap-2 font-bold">
              <span class="flex h-7 w-7 items-center justify-center rounded-lg bg-primary text-primary-content text-sm">
                Q
              </span>
              <span>QueueDesk</span>
            </.link>
            <div class="flex items-center gap-2">
              <.link navigate={~p"/dashboard"} class="btn btn-ghost btn-xs">Dashboard</.link>
              <.link navigate={~p"/tickets"} class="btn btn-ghost btn-xs">Tickets</.link>
              <.link navigate={~p"/admin"} class="btn btn-ghost btn-xs">Admin</.link>
              <.theme_toggle />
            </div>
          </header>

          <main class="flex-1 p-4 sm:p-6 lg:p-8 max-w-7xl w-full mx-auto">
            {render_slot(@inner_block)}
          </main>
        </div>
      </div>
    <% else %>
      <main class="min-h-screen bg-base-200/60 text-base-content">
        {render_slot(@inner_block)}
      </main>
    <% end %>

    <.flash_group flash={@flash} />
    """
  end

  @doc """
  Shows the flash group with standard titles and content.

  ## Examples

      <.flash_group flash={@flash} />
  """
  attr :flash, :map, required: true, doc: "the map of flash messages"
  attr :id, :string, default: "flash-group", doc: "the optional id of flash container"

  def flash_group(assigns) do
    ~H"""
    <div id={@id} aria-live="polite">
      <.flash kind={:info} flash={@flash} />
      <.flash kind={:error} flash={@flash} />

      <.flash
        id="client-error"
        kind={:error}
        title={gettext("We can't find the internet")}
        phx-disconnected={
          show(".phx-client-error #client-error")
          |> JS.remove_attribute("hidden", to: ".phx-client-error #client-error")
        }
        phx-connected={hide("#client-error") |> JS.set_attribute({"hidden", ""})}
        hidden
      >
        {gettext("Attempting to reconnect")}
        <.icon name="hero-arrow-path" class="ml-1 size-3 motion-safe:animate-spin" />
      </.flash>

      <.flash
        id="server-error"
        kind={:error}
        title={gettext("Something went wrong!")}
        phx-disconnected={
          show(".phx-server-error #server-error")
          |> JS.remove_attribute("hidden", to: ".phx-server-error #server-error")
        }
        phx-connected={hide("#server-error") |> JS.set_attribute({"hidden", ""})}
        hidden
      >
        {gettext("Attempting to reconnect")}
        <.icon name="hero-arrow-path" class="ml-1 size-3 motion-safe:animate-spin" />
      </.flash>
    </div>
    """
  end

  @doc """
  Provides dark vs light theme toggle based on themes defined in app.css.

  See <head> in root.html.heex which applies the theme before page load.
  """
  def theme_toggle(assigns) do
    ~H"""
    <div class="card relative flex flex-row items-center border-2 border-base-300 bg-base-300 rounded-full">
      <div class="absolute w-1/3 h-full rounded-full border-1 border-base-200 bg-base-100 brightness-200 left-0 [[data-theme=light]_&]:left-1/3 [[data-theme=dark]_&]:left-2/3 [[data-theme-source=system]_&]:!left-0 transition-[left]" />

      <button
        class="flex p-2 cursor-pointer w-1/3"
        phx-click={JS.dispatch("phx:set-theme")}
        data-phx-theme="system"
      >
        <.icon name="hero-computer-desktop-micro" class="size-4 opacity-75 hover:opacity-100" />
      </button>

      <button
        class="flex p-2 cursor-pointer w-1/3"
        phx-click={JS.dispatch("phx:set-theme")}
        data-phx-theme="light"
      >
        <.icon name="hero-sun-micro" class="size-4 opacity-75 hover:opacity-100" />
      </button>

      <button
        class="flex p-2 cursor-pointer w-1/3"
        phx-click={JS.dispatch("phx:set-theme")}
        data-phx-theme="dark"
      >
        <.icon name="hero-moon-micro" class="size-4 opacity-75 hover:opacity-100" />
      </button>
    </div>
    """
  end
end
