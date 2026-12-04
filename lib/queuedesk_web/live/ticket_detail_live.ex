defmodule QueueDeskWeb.TicketDetailLive do
  use QueueDeskWeb, :live_view

  alias QueueDesk.{Accounts, Support}
  alias QueueDesk.Support.{Comment, Ticket}
  import QueueDeskWeb.UIHelpers

  @impl true
  def mount(%{"id" => id}, _session, socket) do
    case Ecto.UUID.cast(id) do
      {:ok, uuid} ->
        case Support.get_ticket(uuid) do
          nil ->
            {:ok,
             socket
             |> put_flash(:error, "Ticket not found.")
             |> push_navigate(to: ~p"/tickets")}

          ticket ->
            {:ok,
             assign(socket,
               page_title: "Ticket ##{ticket.ticket_number}",
               ticket: ticket,
               queues: Support.list_queues(),
               agents: Accounts.list_agents(),
               all_tags: Support.list_tags(),
               comment_form:
                 to_form(
                   Comment.changeset(%Comment{}, %{}, ticket.id, socket.assigns.current_user.id)
                 ),
               properties_form: to_form(Ticket.update_changeset(ticket, %{}))
             )}
        end

      :error ->
        {:ok,
         socket
         |> put_flash(:error, "Invalid ticket ID.")
         |> push_navigate(to: ~p"/tickets")}
    end
  end

  @impl true
  def handle_event("update_ticket", %{"ticket" => params}, socket) do
    case Support.update_ticket(socket.assigns.ticket.id, params, socket.assigns.current_user) do
      {:ok, updated} ->
        {:noreply,
         socket
         |> assign(
           ticket: updated,
           properties_form: to_form(Ticket.update_changeset(updated, %{}))
         )
         |> put_flash(:info, "Ticket updated.")}

      {:error, %Ecto.Changeset{} = cs} ->
        {:noreply, assign(socket, properties_form: to_form(cs))}
    end
  end

  def handle_event("quick_status", %{"status" => status}, socket) do
    case Support.update_ticket(
           socket.assigns.ticket.id,
           %{"status" => status},
           socket.assigns.current_user
         ) do
      {:ok, updated} ->
        {:noreply,
         socket
         |> assign(
           ticket: updated,
           properties_form: to_form(Ticket.update_changeset(updated, %{}))
         )
         |> put_flash(:info, "Ticket marked as #{format_label(status)}.")}

      {:error, _} ->
        {:noreply, put_flash(socket, :error, "Could not update ticket status.")}
    end
  end

  def handle_event("add_comment", %{"comment" => params}, socket) do
    ticket = socket.assigns.ticket
    user = socket.assigns.current_user

    case Support.add_comment(ticket.id, params, user) do
      {:ok, _comment} ->
        refreshed = Support.get_ticket(ticket.id)

        {:noreply,
         socket
         |> assign(
           ticket: refreshed,
           comment_form: to_form(Comment.changeset(%Comment{}, %{}, ticket.id, user.id))
         )
         |> put_flash(:info, "Comment added.")}

      {:error, %Ecto.Changeset{} = cs} ->
        {:noreply, assign(socket, comment_form: to_form(cs))}
    end
  end

  def handle_event("add_tag", %{"tag_id" => tag_id}, socket) when tag_id != "" do
    case Support.add_tag(socket.assigns.ticket.id, tag_id, socket.assigns.current_user) do
      {:ok, updated} -> {:noreply, assign(socket, ticket: updated)}
      _ -> {:noreply, socket}
    end
  end

  def handle_event("add_tag", _params, socket), do: {:noreply, socket}

  def handle_event("remove_tag", %{"tag_id" => tag_id}, socket) do
    case Support.remove_tag(socket.assigns.ticket.id, tag_id, socket.assigns.current_user) do
      {:ok, updated} -> {:noreply, assign(socket, ticket: updated)}
      _ -> {:noreply, socket}
    end
  end

  @impl true
  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash} current_user={@current_user} active_tab={:tickets}>
      <div class="space-y-6">
        <%!-- Header --%>
        <div class="flex flex-col gap-3 sm:flex-row sm:items-start sm:justify-between">
          <div class="space-y-1">
            <div class="flex items-center gap-2 text-sm text-base-content/60">
              <.link navigate={~p"/tickets"} class="hover:underline">Tickets</.link>
              <span>/</span>
              <span class="font-mono">#{@ticket.ticket_number}</span>
            </div>
            <h1 class="text-2xl font-bold tracking-tight">{@ticket.subject}</h1>
            <div class="flex flex-wrap items-center gap-2 pt-1">
              <span class={["badge", status_badge_class(@ticket.status)]}>
                {format_label(@ticket.status)}
              </span>
              <span class={["badge", priority_badge_class(@ticket.priority)]}>
                {format_label(@ticket.priority)}
              </span>
              <span class="text-xs text-base-content/60">
                Requester: <strong>{@ticket.requester_name}</strong> ({@ticket.requester_email})
              </span>
            </div>
          </div>

          <div class="flex items-center gap-2 shrink-0">
            <%= if @ticket.status in ["resolved", "closed"] do %>
              <button
                type="button"
                id="reopen-ticket-btn"
                phx-click="quick_status"
                phx-value-status="open"
                class="btn btn-outline btn-sm"
              >
                Reopen Ticket
              </button>
            <% else %>
              <button
                type="button"
                id="resolve-ticket-btn"
                phx-click="quick_status"
                phx-value-status="resolved"
                class="btn btn-success btn-sm"
              >
                Resolve Ticket
              </button>
            <% end %>
          </div>
        </div>

        <div class="grid gap-6 lg:grid-cols-3">
          <%!-- Main Column: Description, Comments, Activity --%>
          <div class="lg:col-span-2 space-y-6">
            <section class="rounded-xl border border-base-300 bg-base-100 p-5 shadow-xs space-y-2">
              <h2 class="text-sm font-semibold uppercase tracking-wider text-base-content/60">
                Description
              </h2>
              <p class="whitespace-pre-wrap text-sm leading-relaxed">{@ticket.description}</p>
            </section>

            <%!-- Comments --%>
            <section class="rounded-xl border border-base-300 bg-base-100 p-5 shadow-xs space-y-4">
              <h2 class="text-base font-semibold">
                Conversation ({length(@ticket.comments)})
              </h2>

              <div class="space-y-3">
                <%= if @ticket.comments == [] do %>
                  <p class="text-sm text-base-content/60">No comments yet.</p>
                <% end %>
                <%= for c <- @ticket.comments do %>
                  <div class={[
                    "rounded-lg border p-4 text-sm",
                    if(c.is_internal,
                      do: "border-warning/40 bg-warning/10",
                      else: "border-base-300 bg-base-200/40"
                    )
                  ]}>
                    <div class="flex items-center justify-between gap-2 mb-1.5">
                      <div class="flex items-center gap-2">
                        <span class="font-semibold">{c.author && c.author.full_name}</span>
                        <%= if c.is_internal do %>
                          <span class="badge badge-warning badge-xs">Internal Note</span>
                        <% end %>
                      </div>
                      <span class="text-xs text-base-content/60">
                        {format_datetime(c.inserted_at)}
                      </span>
                    </div>
                    <p class="whitespace-pre-wrap">{c.body}</p>
                  </div>
                <% end %>
              </div>

              <.form
                for={@comment_form}
                id="add-comment-form"
                phx-submit="add_comment"
                class="space-y-3 pt-2 border-t border-base-200"
              >
                <.input
                  field={@comment_form[:body]}
                  type="textarea"
                  label="Add Reply or Internal Note"
                  placeholder="Write an update for the customer or an internal investigation note..."
                  rows="3"
                  required
                />
                <div class="flex items-center justify-between">
                  <.input
                    field={@comment_form[:is_internal]}
                    type="checkbox"
                    label="Internal note (hidden from customer)"
                  />
                  <button type="submit" id="submit-comment-btn" class="btn btn-primary btn-sm">
                    Post Comment
                  </button>
                </div>
              </.form>
            </section>

            <%!-- Activity History --%>
            <section class="rounded-xl border border-base-300 bg-base-100 p-5 shadow-xs space-y-3">
              <h2 class="text-base font-semibold">Activity History</h2>
              <div class="space-y-2 text-xs">
                <%= for act <- @ticket.activities do %>
                  <div class="flex items-center justify-between py-1.5 border-b border-base-200 last:border-0">
                    <div>
                      <span class="font-semibold">
                        {(act.actor && act.actor.full_name) || "System"}
                      </span>
                      <span class="text-base-content/70"> · {act.action}</span>
                      <%= if act.field_name do %>
                        <span class="text-base-content/60">
                          ({act.field_name}: {act.old_value || "none"} → {act.new_value || "none"})
                        </span>
                      <% end %>
                    </div>
                    <span class="text-base-content/50">{format_datetime(act.inserted_at)}</span>
                  </div>
                <% end %>
              </div>
            </section>
          </div>

          <%!-- Sidebar: Properties & Tags --%>
          <div class="space-y-6">
            <section class="rounded-xl border border-base-300 bg-base-100 p-5 shadow-xs space-y-4">
              <h2 class="text-base font-semibold">Properties</h2>
              <.form
                for={@properties_form}
                id="ticket-properties-form"
                phx-submit="update_ticket"
                class="space-y-3"
              >
                <.input
                  field={@properties_form[:status]}
                  type="select"
                  label="Status"
                  options={Enum.map(Ticket.statuses(), &{format_label(&1), &1})}
                />
                <.input
                  field={@properties_form[:priority]}
                  type="select"
                  label="Priority"
                  options={Enum.map(Ticket.priorities(), &{format_label(&1), &1})}
                />
                <.input
                  field={@properties_form[:queue_id]}
                  type="select"
                  label="Queue"
                  options={Enum.map(@queues, &{&1.name, &1.id})}
                />
                <.input
                  field={@properties_form[:assigned_agent_id]}
                  type="select"
                  label="Assignee"
                  prompt="Unassigned"
                  options={Enum.map(@agents, &{&1.user.full_name, &1.id})}
                />
                <button type="submit" id="save-properties-btn" class="btn btn-primary btn-sm w-full">
                  Save Changes
                </button>
              </.form>
            </section>

            <section class="rounded-xl border border-base-300 bg-base-100 p-5 shadow-xs space-y-3">
              <h2 class="text-base font-semibold">Tags</h2>
              <div class="flex flex-wrap gap-1.5">
                <%= if @ticket.tags == [] do %>
                  <span class="text-xs text-base-content/60">No tags attached.</span>
                <% end %>
                <%= for tag <- @ticket.tags do %>
                  <span
                    class="badge badge-sm gap-1 text-white"
                    style={"background-color: #{tag.color}"}
                  >
                    {tag.name}
                    <button
                      type="button"
                      phx-click="remove_tag"
                      phx-value-tag_id={tag.id}
                      class="hover:opacity-75"
                      aria-label={"Remove tag #{tag.name}"}
                    >
                      ×
                    </button>
                  </span>
                <% end %>
              </div>

              <.form for={%{}} id="add-tag-form" phx-submit="add_tag" class="flex gap-2 pt-2">
                <select name="tag_id" class="select select-bordered select-xs flex-1">
                  <option value="">Add a tag...</option>
                  <%= for tag <- @all_tags do %>
                    <option value={tag.id}>{tag.name}</option>
                  <% end %>
                </select>
                <button type="submit" class="btn btn-xs btn-outline">Add</button>
              </.form>
            </section>
          </div>
        </div>
      </div>
    </Layouts.app>
    """
  end
end
