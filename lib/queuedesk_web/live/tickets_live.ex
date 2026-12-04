defmodule QueueDeskWeb.TicketsLive do
  use QueueDeskWeb, :live_view

  alias QueueDesk.{Accounts, Support}
  alias QueueDesk.Support.Ticket
  import QueueDeskWeb.UIHelpers

  @impl true
  def mount(_params, _session, socket) do
    queues = Support.list_queues()
    agents = Accounts.list_agents()
    tags = Support.list_tags()

    {:ok,
     socket
     |> assign(
       page_title: "Tickets",
       queues: queues,
       agents: agents,
       tags: tags,
       show_create_modal: false,
       create_form: new_ticket_form(queues),
       filters: default_filters(),
       meta: %{page: 1, page_size: 25, total_count: 0, total_pages: 1},
       tickets_empty?: false
     )
     |> stream(:tickets, [])}
  end

  @impl true
  def handle_params(params, _uri, socket) do
    filters = %{
      "search" => Map.get(params, "search", ""),
      "status" => Map.get(params, "status", ""),
      "priority" => Map.get(params, "priority", ""),
      "queue_id" => Map.get(params, "queue_id", ""),
      "sort_by" => Map.get(params, "sort_by", "created_at"),
      "sort_order" => Map.get(params, "sort_order", "desc"),
      "page" => Map.get(params, "page", "1")
    }

    %{items: items, meta: meta} = Support.list_tickets(filters)

    {:noreply,
     socket
     |> assign(filters: filters, meta: meta, tickets_empty?: items == [])
     |> stream(:tickets, items, reset: true)}
  end

  @impl true
  def handle_event("filter", params, socket) do
    next_params =
      %{
        "search" => Map.get(params, "search", ""),
        "status" => Map.get(params, "status", ""),
        "priority" => Map.get(params, "priority", ""),
        "queue_id" => Map.get(params, "queue_id", ""),
        "sort_by" => Map.get(params, "sort_by", "created_at"),
        "sort_order" => Map.get(params, "sort_order", "desc"),
        "page" => "1"
      }
      |> Enum.reject(fn {_k, v} -> v == "" end)
      |> Map.new()

    {:noreply, push_patch(socket, to: ~p"/tickets?#{next_params}")}
  end

  def handle_event("paginate", %{"page" => page}, socket) do
    next_params =
      socket.assigns.filters
      |> Map.put("page", page)
      |> Enum.reject(fn {_k, v} -> v == "" end)
      |> Map.new()

    {:noreply, push_patch(socket, to: ~p"/tickets?#{next_params}")}
  end

  def handle_event("open_create_modal", _params, socket) do
    {:noreply,
     assign(socket,
       show_create_modal: true,
       create_form: new_ticket_form(socket.assigns.queues)
     )}
  end

  def handle_event("close_create_modal", _params, socket) do
    {:noreply, assign(socket, show_create_modal: false)}
  end

  def handle_event("create_ticket", %{"ticket" => ticket_params}, socket) do
    case Support.create_ticket(ticket_params, socket.assigns.current_user) do
      {:ok, ticket} ->
        {:noreply,
         socket
         |> assign(show_create_modal: false)
         |> put_flash(:info, "Ticket ##{ticket.ticket_number} created.")
         |> push_navigate(to: ~p"/tickets/#{ticket.id}")}

      {:error, %Ecto.Changeset{} = changeset} ->
        {:noreply, assign(socket, create_form: to_form(changeset))}
    end
  end

  defp default_filters do
    %{
      "search" => "",
      "status" => "",
      "priority" => "",
      "queue_id" => "",
      "sort_by" => "created_at",
      "sort_order" => "desc",
      "page" => "1"
    }
  end

  defp new_ticket_form(queues) do
    default_queue_id =
      case queues do
        [first | _] -> first.id
        [] -> nil
      end

    %Ticket{}
    |> Ticket.create_changeset(
      %{queue_id: default_queue_id, priority: "medium"},
      nil
    )
    |> to_form()
  end

  @impl true
  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash} current_user={@current_user} active_tab={:tickets}>
      <div class="space-y-5">
        <div class="flex flex-col gap-3 sm:flex-row sm:items-center sm:justify-between">
          <div>
            <h1 class="text-2xl font-bold tracking-tight">Tickets</h1>
            <p class="text-sm text-base-content/60">
              {@meta.total_count} total support cases across Northstar Cloud queues.
            </p>
          </div>
          <button
            type="button"
            id="new-ticket-btn"
            phx-click="open_create_modal"
            class="btn btn-primary btn-sm"
          >
            <.icon name="hero-plus" class="size-4" /> New Ticket
          </button>
        </div>

        <%!-- Filter Bar --%>
        <.form
          for={%{}}
          id="ticket-filter-form"
          phx-change="filter"
          phx-submit="filter"
          class="grid grid-cols-1 gap-3 rounded-xl border border-base-300 bg-base-100 p-4 sm:grid-cols-2 lg:grid-cols-6"
        >
          <div class="lg:col-span-2">
            <input
              type="text"
              name="search"
              id="filter-search"
              value={@filters["search"]}
              placeholder="Search #number, subject, requester..."
              phx-debounce="300"
              class="input input-bordered input-sm w-full"
            />
          </div>

          <select name="status" id="filter-status" class="select select-bordered select-sm w-full">
            <option value="">All Statuses</option>
            <%= for s <- Ticket.statuses() do %>
              <option value={s} selected={@filters["status"] == s}>{format_label(s)}</option>
            <% end %>
          </select>

          <select name="priority" id="filter-priority" class="select select-bordered select-sm w-full">
            <option value="">All Priorities</option>
            <%= for p <- Ticket.priorities() do %>
              <option value={p} selected={@filters["priority"] == p}>{format_label(p)}</option>
            <% end %>
          </select>

          <select name="queue_id" id="filter-queue" class="select select-bordered select-sm w-full">
            <option value="">All Queues</option>
            <%= for q <- @queues do %>
              <option value={q.id} selected={@filters["queue_id"] == q.id}>{q.name}</option>
            <% end %>
          </select>

          <select name="sort_by" id="filter-sort" class="select select-bordered select-sm w-full">
            <option value="created_at" selected={@filters["sort_by"] == "created_at"}>
              Newest First
            </option>
            <option value="updated_at" selected={@filters["sort_by"] == "updated_at"}>
              Recently Updated
            </option>
            <option value="priority" selected={@filters["sort_by"] == "priority"}>Priority</option>
            <option value="status" selected={@filters["sort_by"] == "status"}>Status</option>
            <option value="ticket_number" selected={@filters["sort_by"] == "ticket_number"}>
              Ticket #
            </option>
          </select>
        </.form>

        <%!-- Tickets Table --%>
        <div class="overflow-x-auto rounded-xl border border-base-300 bg-base-100 shadow-xs">
          <table class="table table-sm">
            <thead>
              <tr>
                <th>#</th>
                <th>Subject</th>
                <th>Status</th>
                <th>Priority</th>
                <th>Queue</th>
                <th>Assignee</th>
                <th>Updated</th>
              </tr>
            </thead>
            <tbody id="tickets-list" phx-update="stream">
              <tr id="tickets-empty-state" class="hidden only:table-row">
                <td colspan="7" class="py-12 text-center text-base-content/60">
                  No tickets match your current filters.
                </td>
              </tr>
              <tr
                :for={{id, ticket} <- @streams.tickets}
                id={id}
                class="hover:bg-base-200/50 transition-colors"
              >
                <td class="font-mono text-xs text-base-content/60">#{ticket.ticket_number}</td>
                <td class="max-w-md">
                  <.link
                    navigate={~p"/tickets/#{ticket.id}"}
                    class="font-medium hover:text-primary hover:underline block truncate"
                  >
                    {ticket.subject}
                  </.link>
                  <div class="text-xs text-base-content/60 truncate">
                    {ticket.requester_name} ({ticket.requester_email})
                  </div>
                </td>
                <td>
                  <span class={["badge badge-sm", status_badge_class(ticket.status)]}>
                    {format_label(ticket.status)}
                  </span>
                </td>
                <td>
                  <span class={["badge badge-sm", priority_badge_class(ticket.priority)]}>
                    {format_label(ticket.priority)}
                  </span>
                </td>
                <td class="text-sm">{ticket.queue && ticket.queue.name}</td>
                <td class="text-sm">
                  {if(ticket.assigned_agent && ticket.assigned_agent.user,
                    do: ticket.assigned_agent.user.full_name,
                    else: "Unassigned"
                  )}
                </td>
                <td class="text-xs text-base-content/60 whitespace-nowrap">
                  {format_datetime(ticket.updated_at)}
                </td>
              </tr>
            </tbody>
          </table>
        </div>

        <%!-- Pagination --%>
        <div class="flex items-center justify-between text-sm">
          <span class="text-base-content/60">
            Page {@meta.page} of {@meta.total_pages}
          </span>
          <div class="join">
            <button
              type="button"
              class="join-item btn btn-sm"
              disabled={@meta.page <= 1}
              phx-click="paginate"
              phx-value-page={max(1, @meta.page - 1)}
            >
              Previous
            </button>
            <button
              type="button"
              class="join-item btn btn-sm"
              disabled={@meta.page >= @meta.total_pages}
              phx-click="paginate"
              phx-value-page={min(@meta.total_pages, @meta.page + 1)}
            >
              Next
            </button>
          </div>
        </div>
      </div>

      <%!-- Create Ticket Modal --%>
      <%= if @show_create_modal do %>
        <div class="modal modal-open" id="create-ticket-modal">
          <div class="modal-box max-w-2xl">
            <div class="flex items-center justify-between mb-4">
              <h3 class="text-lg font-bold">Create New Ticket</h3>
              <button
                type="button"
                phx-click="close_create_modal"
                class="btn btn-ghost btn-sm btn-circle"
              >
                <.icon name="hero-x-mark" class="size-4" />
              </button>
            </div>

            <.form
              for={@create_form}
              id="create-ticket-form"
              phx-submit="create_ticket"
              class="space-y-4"
            >
              <.input field={@create_form[:subject]} label="Subject" required />
              <.input
                field={@create_form[:description]}
                type="textarea"
                label="Description"
                rows="4"
                required
              />

              <div class="grid grid-cols-1 gap-4 sm:grid-cols-2">
                <.input
                  field={@create_form[:queue_id]}
                  type="select"
                  label="Queue"
                  options={Enum.map(@queues, &{&1.name, &1.id})}
                  required
                />
                <.input
                  field={@create_form[:priority]}
                  type="select"
                  label="Priority"
                  options={Enum.map(Ticket.priorities(), &{format_label(&1), &1})}
                  required
                />
              </div>

              <div class="grid grid-cols-1 gap-4 sm:grid-cols-2">
                <.input field={@create_form[:requester_name]} label="Requester Name" required />
                <.input
                  field={@create_form[:requester_email]}
                  type="email"
                  label="Requester Email"
                  required
                />
              </div>

              <.input
                field={@create_form[:assigned_agent_id]}
                type="select"
                label="Assign Agent (Optional)"
                prompt="Unassigned"
                options={Enum.map(@agents, &{&1.user.full_name, &1.id})}
              />

              <div class="modal-action">
                <button type="button" phx-click="close_create_modal" class="btn btn-ghost">
                  Cancel
                </button>
                <button type="submit" id="submit-create-ticket" class="btn btn-primary">
                  Create Ticket
                </button>
              </div>
            </.form>
          </div>
        </div>
      <% end %>
    </Layouts.app>
    """
  end
end
