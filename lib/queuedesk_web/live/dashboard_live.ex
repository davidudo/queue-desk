defmodule QueueDeskWeb.DashboardLive do
  use QueueDeskWeb, :live_view

  alias QueueDesk.Support
  import QueueDeskWeb.UIHelpers

  @impl true
  def mount(_params, _session, socket) do
    summary = Support.dashboard_summary()

    {:ok,
     assign(socket,
       page_title: "Operations Dashboard",
       summary: summary
     )}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash} current_user={@current_user} active_tab={:dashboard}>
      <div class="space-y-6">
        <div class="flex flex-col gap-2 sm:flex-row sm:items-center sm:justify-between">
          <div>
            <h1 class="text-2xl font-bold tracking-tight">Operations Dashboard</h1>
            <p class="text-sm text-base-content/60">
              Real-time overview of FlowOps support queues, ticket status, and agent workload.
            </p>
          </div>
          <.link navigate={~p"/tickets"} class="btn btn-primary btn-sm">
            <.icon name="hero-ticket" class="size-4" /> View All Tickets
          </.link>
        </div>

        <%!-- Status Totals --%>
        <div class="grid grid-cols-2 gap-4 sm:grid-cols-3 lg:grid-cols-6">
          <div class="rounded-xl border border-base-300 bg-base-100 p-4 shadow-xs">
            <p class="text-xs font-medium text-base-content/60">Total Tickets</p>
            <p id="stat-total" class="mt-1 text-2xl font-bold">{@summary.totals.all}</p>
          </div>
          <div class="rounded-xl border border-base-300 bg-base-100 p-4 shadow-xs">
            <p class="text-xs font-medium text-info">Open</p>
            <p id="stat-open" class="mt-1 text-2xl font-bold">{@summary.totals.open}</p>
          </div>
          <div class="rounded-xl border border-base-300 bg-base-100 p-4 shadow-xs">
            <p class="text-xs font-medium text-warning">In Progress</p>
            <p id="stat-in-progress" class="mt-1 text-2xl font-bold">{@summary.totals.in_progress}</p>
          </div>
          <div class="rounded-xl border border-base-300 bg-base-100 p-4 shadow-xs">
            <p class="text-xs font-medium text-secondary">Pending</p>
            <p id="stat-pending" class="mt-1 text-2xl font-bold">{@summary.totals.pending}</p>
          </div>
          <div class="rounded-xl border border-base-300 bg-base-100 p-4 shadow-xs">
            <p class="text-xs font-medium text-success">Resolved</p>
            <p id="stat-resolved" class="mt-1 text-2xl font-bold">{@summary.totals.resolved}</p>
          </div>
          <div class="rounded-xl border border-base-300 bg-base-100 p-4 shadow-xs">
            <p class="text-xs font-medium text-base-content/60">Closed</p>
            <p id="stat-closed" class="mt-1 text-2xl font-bold">{@summary.totals.closed}</p>
          </div>
        </div>

        <div class="grid gap-6 lg:grid-cols-2">
          <%!-- Queue Distribution --%>
          <section class="rounded-xl border border-base-300 bg-base-100 p-5 shadow-xs space-y-4">
            <h2 class="text-base font-semibold">Queue Distribution</h2>
            <div class="space-y-3">
              <%= for q <- @summary.by_queue do %>
                <% pct =
                  if(@summary.totals.all > 0, do: round(q.count * 100 / @summary.totals.all), else: 0) %>
                <div class="space-y-1">
                  <div class="flex items-center justify-between text-sm">
                    <span class="font-medium">{q.queue_name}</span>
                    <span class="text-base-content/60 font-mono text-xs">{q.count} ({pct}%)</span>
                  </div>
                  <progress class="progress progress-primary w-full" value={pct} max="100"></progress>
                </div>
              <% end %>
            </div>
          </section>

          <%!-- Priority Breakdown & Agent Workload --%>
          <section class="rounded-xl border border-base-300 bg-base-100 p-5 shadow-xs space-y-4">
            <h2 class="text-base font-semibold">Priority Breakdown</h2>
            <div class="grid grid-cols-2 gap-3 sm:grid-cols-4">
              <%= for p <- @summary.by_priority do %>
                <div class="rounded-lg bg-base-200/70 p-3 text-center">
                  <span class={["badge badge-sm", priority_badge_class(p.priority)]}>
                    {format_label(p.priority)}
                  </span>
                  <p class="mt-2 text-xl font-bold">{p.count}</p>
                </div>
              <% end %>
            </div>

            <div class="pt-2">
              <h3 class="text-sm font-semibold mb-3">Agent Workload</h3>
              <div class="overflow-x-auto">
                <table class="table table-xs">
                  <thead>
                    <tr>
                      <th>Agent</th>
                      <th>Department</th>
                      <th>Active / Cap</th>
                      <th>Status</th>
                    </tr>
                  </thead>
                  <tbody>
                    <%= for a <- @summary.agent_workload do %>
                      <tr>
                        <td class="font-medium">{a.full_name}</td>
                        <td class="text-base-content/60">{a.department}</td>
                        <td class="font-mono">{a.active_tickets} / {a.max_capacity}</td>
                        <td>
                          <span class={[
                            "badge badge-xs",
                            if(a.is_available, do: "badge-success", else: "badge-ghost")
                          ]}>
                            {if a.is_available, do: "Available", else: "Away"}
                          </span>
                        </td>
                      </tr>
                    <% end %>
                  </tbody>
                </table>
              </div>
            </div>
          </section>
        </div>

        <%!-- Recently Updated Tickets --%>
        <section class="rounded-xl border border-base-300 bg-base-100 p-5 shadow-xs space-y-4">
          <div class="flex items-center justify-between">
            <h2 class="text-base font-semibold">Recently Updated Tickets</h2>
            <.link navigate={~p"/tickets"} class="link link-primary text-sm">See all</.link>
          </div>
          <div class="divide-y divide-base-200">
            <%= for t <- @summary.recently_updated do %>
              <.link
                navigate={~p"/tickets/#{t.id}"}
                class="flex flex-col gap-2 py-3 sm:flex-row sm:items-center sm:justify-between hover:bg-base-200/40 px-2 rounded-lg transition-colors"
              >
                <div class="min-w-0">
                  <div class="flex items-center gap-2">
                    <span class="font-mono text-xs text-base-content/60">#{t.ticket_number}</span>
                    <span class="font-medium truncate">{t.subject}</span>
                  </div>
                  <p class="text-xs text-base-content/60">
                    {t.queue && t.queue.name} · {t.requester_name}
                  </p>
                </div>
                <div class="flex items-center gap-2 shrink-0">
                  <span class={["badge badge-sm", priority_badge_class(t.priority)]}>
                    {format_label(t.priority)}
                  </span>
                  <span class={["badge badge-sm", status_badge_class(t.status)]}>
                    {format_label(t.status)}
                  </span>
                </div>
              </.link>
            <% end %>
          </div>
        </section>
      </div>
    </Layouts.app>
    """
  end
end
