defmodule QueueDeskWeb.AdminLive do
  use QueueDeskWeb, :live_view

  alias QueueDesk.{Accounts, Audit, RBAC, Support}
  alias QueueDesk.Accounts.Role
  alias QueueDesk.Support.{Queue, Tag}
  import QueueDeskWeb.UIHelpers

  @impl true
  def mount(_params, _session, socket) do
    {:ok,
     assign(socket,
       page_title: "Administration",
       active_admin_tab: :queues,
       queues: Support.list_queues(),
       tags: Support.list_tags(),
       agents: Accounts.list_agents(),
       users: Accounts.list_users(),
       audit_logs: Audit.list_audit_logs(%{"page" => 1, "page_size" => 25}),
       queue_form: to_form(Queue.create_changeset(%Queue{}, %{})),
       tag_form: to_form(Tag.changeset(%Tag{}, %{color: "#6366f1"})),
       user_form:
         to_form(
           %{
             "email" => "",
             "full_name" => "",
             "password" => "",
             "role" => "support_agent",
             "department" => "General Support"
           },
           as: :user
         )
     )}
  end

  @impl true
  def handle_event("switch_tab", %{"tab" => tab}, socket) do
    tab_atom =
      case tab do
        "queues" -> :queues
        "tags" -> :tags
        "agents" -> :agents
        "users" -> :users
        "audit" -> :audit
        _ -> :queues
      end

    {:noreply, assign(socket, active_admin_tab: tab_atom)}
  end

  def handle_event("create_queue", %{"queue" => params}, socket) do
    user = socket.assigns.current_user

    if RBAC.has_permission?(user, "queues:manage") do
      case Support.create_queue(params, user) do
        {:ok, _} ->
          {:noreply,
           socket
           |> assign(
             queues: Support.list_queues(),
             queue_form: to_form(Queue.create_changeset(%Queue{}, %{}))
           )
           |> put_flash(:info, "Queue created.")}

        {:error, %Ecto.Changeset{} = cs} ->
          {:noreply, assign(socket, queue_form: to_form(cs))}
      end
    else
      {:noreply, put_flash(socket, :error, "Permission denied.")}
    end
  end

  def handle_event("toggle_queue", %{"id" => id, "active" => active}, socket) do
    user = socket.assigns.current_user

    if RBAC.has_permission?(user, "queues:manage") do
      Support.update_queue(id, %{"is_active" => active == "true"}, user)
      {:noreply, assign(socket, queues: Support.list_queues())}
    else
      {:noreply, put_flash(socket, :error, "Permission denied.")}
    end
  end

  def handle_event("create_tag", %{"tag" => params}, socket) do
    user = socket.assigns.current_user

    if RBAC.has_permission?(user, "tags:manage") do
      case Support.create_tag(params, user) do
        {:ok, _} ->
          {:noreply,
           socket
           |> assign(
             tags: Support.list_tags(),
             tag_form: to_form(Tag.changeset(%Tag{}, %{color: "#6366f1"}))
           )
           |> put_flash(:info, "Tag created.")}

        {:error, %Ecto.Changeset{} = cs} ->
          {:noreply, assign(socket, tag_form: to_form(cs))}
      end
    else
      {:noreply, put_flash(socket, :error, "Permission denied.")}
    end
  end

  def handle_event("delete_tag", %{"id" => id}, socket) do
    user = socket.assigns.current_user

    if RBAC.has_permission?(user, "tags:manage") do
      Support.delete_tag(id, user)
      {:noreply, assign(socket, tags: Support.list_tags()) |> put_flash(:info, "Tag deleted.")}
    else
      {:noreply, put_flash(socket, :error, "Permission denied.")}
    end
  end

  def handle_event("toggle_agent_availability", %{"id" => id, "available" => available}, socket) do
    user = socket.assigns.current_user

    if RBAC.has_permission?(user, "agents:manage") do
      Accounts.update_agent(id, %{"is_available" => available == "true"}, user)
      {:noreply, assign(socket, agents: Accounts.list_agents())}
    else
      {:noreply, put_flash(socket, :error, "Permission denied.")}
    end
  end

  def handle_event("create_user", %{"user" => params}, socket) do
    user = socket.assigns.current_user

    if RBAC.has_permission?(user, "users:manage") do
      case Accounts.create_user(params, user) do
        {:ok, _} ->
          {:noreply,
           socket
           |> assign(
             users: Accounts.list_users(),
             agents: Accounts.list_agents(),
             user_form:
               to_form(
                 %{
                   "email" => "",
                   "full_name" => "",
                   "password" => "",
                   "role" => "support_agent",
                   "department" => "General Support"
                 },
                 as: :user
               )
           )
           |> put_flash(:info, "User created.")}

        {:error, %Ecto.Changeset{} = cs} ->
          {:noreply, assign(socket, user_form: to_form(cs))}

        {:error, _} ->
          {:noreply, put_flash(socket, :error, "Could not create user.")}
      end
    else
      {:noreply, put_flash(socket, :error, "Permission denied.")}
    end
  end

  def handle_event("update_user_role", %{"user_id" => id, "role" => role}, socket) do
    user = socket.assigns.current_user

    if RBAC.has_permission?(user, "users:manage") do
      Accounts.update_user_role(id, %{"role" => role}, user)

      {:noreply,
       assign(socket, users: Accounts.list_users()) |> put_flash(:info, "Role updated.")}
    else
      {:noreply, put_flash(socket, :error, "Permission denied.")}
    end
  end

  @impl true
  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash} current_user={@current_user} active_tab={:admin}>
      <div class="space-y-6">
        <div>
          <h1 class="text-2xl font-bold tracking-tight">Administration</h1>
          <p class="text-sm text-base-content/60">
            Manage support queues, tags, agent availability, user roles, and audit logs.
          </p>
        </div>

        <div role="tablist" class="tabs tabs-boxed bg-base-100 border border-base-300 p-1 w-fit">
          <button
            type="button"
            role="tab"
            phx-click="switch_tab"
            phx-value-tab="queues"
            class={["tab tab-sm", @active_admin_tab == :queues && "tab-active"]}
          >
            Queues
          </button>
          <button
            type="button"
            role="tab"
            phx-click="switch_tab"
            phx-value-tab="tags"
            class={["tab tab-sm", @active_admin_tab == :tags && "tab-active"]}
          >
            Tags
          </button>
          <button
            type="button"
            role="tab"
            phx-click="switch_tab"
            phx-value-tab="agents"
            class={["tab tab-sm", @active_admin_tab == :agents && "tab-active"]}
          >
            Agents
          </button>
          <%= if RBAC.has_permission?(@current_user, "users:read") do %>
            <button
              type="button"
              role="tab"
              phx-click="switch_tab"
              phx-value-tab="users"
              class={["tab tab-sm", @active_admin_tab == :users && "tab-active"]}
            >
              Users & Roles
            </button>
          <% end %>
          <%= if RBAC.has_permission?(@current_user, "audit:read") do %>
            <button
              type="button"
              role="tab"
              phx-click="switch_tab"
              phx-value-tab="audit"
              class={["tab tab-sm", @active_admin_tab == :audit && "tab-active"]}
            >
              Audit Logs
            </button>
          <% end %>
        </div>

        <%= case @active_admin_tab do %>
          <% :queues -> %>
            <div class="grid gap-6 lg:grid-cols-3">
              <div class="lg:col-span-2 rounded-xl border border-base-300 bg-base-100 p-5 shadow-xs overflow-x-auto">
                <h2 class="text-base font-semibold mb-4">Support Queues</h2>
                <table class="table table-sm">
                  <thead>
                    <tr>
                      <th>Name</th>
                      <th>Slug</th>
                      <th>Status</th>
                      <th>Action</th>
                    </tr>
                  </thead>
                  <tbody>
                    <%= for q <- @queues do %>
                      <tr>
                        <td>
                          <div class="font-medium">{q.name}</div>
                          <div class="text-xs text-base-content/60">{q.description}</div>
                        </td>
                        <td class="font-mono text-xs">{q.slug}</td>
                        <td>
                          <span class={[
                            "badge badge-xs",
                            if(q.is_active, do: "badge-success", else: "badge-ghost")
                          ]}>
                            {if q.is_active, do: "Active", else: "Inactive"}
                          </span>
                        </td>
                        <td>
                          <%= if RBAC.has_permission?(@current_user, "queues:manage") do %>
                            <button
                              type="button"
                              phx-click="toggle_queue"
                              phx-value-id={q.id}
                              phx-value-active={to_string(!q.is_active)}
                              class="btn btn-ghost btn-xs"
                            >
                              {if q.is_active, do: "Disable", else: "Enable"}
                            </button>
                          <% end %>
                        </td>
                      </tr>
                    <% end %>
                  </tbody>
                </table>
              </div>

              <%= if RBAC.has_permission?(@current_user, "queues:manage") do %>
                <div class="rounded-xl border border-base-300 bg-base-100 p-5 shadow-xs space-y-4">
                  <h2 class="text-base font-semibold">Add Queue</h2>
                  <.form
                    for={@queue_form}
                    id="create-queue-form"
                    phx-submit="create_queue"
                    class="space-y-3"
                  >
                    <.input field={@queue_form[:name]} label="Name" required />
                    <.input
                      field={@queue_form[:slug]}
                      label="Slug"
                      placeholder="e.g. mobile-sdk"
                      required
                    />
                    <.input
                      field={@queue_form[:description]}
                      type="textarea"
                      label="Description"
                      rows="2"
                    />
                    <button type="submit" class="btn btn-primary btn-sm w-full">Create Queue</button>
                  </.form>
                </div>
              <% end %>
            </div>
          <% :tags -> %>
            <div class="grid gap-6 lg:grid-cols-3">
              <div class="lg:col-span-2 rounded-xl border border-base-300 bg-base-100 p-5 shadow-xs">
                <h2 class="text-base font-semibold mb-4">Tags</h2>
                <div class="flex flex-wrap gap-2">
                  <%= for t <- @tags do %>
                    <div class="flex items-center gap-2 rounded-lg border border-base-300 px-3 py-1.5 text-sm">
                      <span class="h-3 w-3 rounded-full" style={"background-color: #{t.color}"}></span>
                      <span class="font-medium">{t.name}</span>
                      <%= if RBAC.has_permission?(@current_user, "tags:manage") do %>
                        <button
                          type="button"
                          phx-click="delete_tag"
                          phx-value-id={t.id}
                          class="btn btn-ghost btn-xs text-error px-1"
                        >
                          ×
                        </button>
                      <% end %>
                    </div>
                  <% end %>
                </div>
              </div>

              <%= if RBAC.has_permission?(@current_user, "tags:manage") do %>
                <div class="rounded-xl border border-base-300 bg-base-100 p-5 shadow-xs space-y-4">
                  <h2 class="text-base font-semibold">Add Tag</h2>
                  <.form
                    for={@tag_form}
                    id="create-tag-form"
                    phx-submit="create_tag"
                    class="space-y-3"
                  >
                    <.input field={@tag_form[:name]} label="Tag Name" required />
                    <.input
                      field={@tag_form[:color]}
                      label="Hex Color"
                      placeholder="#6366f1"
                      required
                    />
                    <button type="submit" class="btn btn-primary btn-sm w-full">Create Tag</button>
                  </.form>
                </div>
              <% end %>
            </div>
          <% :agents -> %>
            <div class="rounded-xl border border-base-300 bg-base-100 p-5 shadow-xs overflow-x-auto">
              <h2 class="text-base font-semibold mb-4">Support Agents</h2>
              <table class="table table-sm">
                <thead>
                  <tr>
                    <th>Agent</th>
                    <th>Department</th>
                    <th>Max Capacity</th>
                    <th>Availability</th>
                    <th>Action</th>
                  </tr>
                </thead>
                <tbody>
                  <%= for a <- @agents do %>
                    <tr>
                      <td>
                        <div class="font-medium">{a.user.full_name}</div>
                        <div class="text-xs text-base-content/60">{a.user.email}</div>
                      </td>
                      <td>{a.department}</td>
                      <td class="font-mono">{a.max_capacity}</td>
                      <td>
                        <span class={[
                          "badge badge-xs",
                          if(a.is_available, do: "badge-success", else: "badge-ghost")
                        ]}>
                          {if a.is_available, do: "Available", else: "Unavailable"}
                        </span>
                      </td>
                      <td>
                        <%= if RBAC.has_permission?(@current_user, "agents:manage") do %>
                          <button
                            type="button"
                            phx-click="toggle_agent_availability"
                            phx-value-id={a.id}
                            phx-value-available={to_string(!a.is_available)}
                            class="btn btn-ghost btn-xs"
                          >
                            {if a.is_available, do: "Set Away", else: "Set Available"}
                          </button>
                        <% end %>
                      </td>
                    </tr>
                  <% end %>
                </tbody>
              </table>
            </div>
          <% :users -> %>
            <div class="grid gap-6 lg:grid-cols-3">
              <div class="lg:col-span-2 rounded-xl border border-base-300 bg-base-100 p-5 shadow-xs overflow-x-auto">
                <h2 class="text-base font-semibold mb-4">Users & Roles</h2>
                <table class="table table-sm">
                  <thead>
                    <tr>
                      <th>Name</th>
                      <th>Email</th>
                      <th>Role</th>
                      <th>Status</th>
                    </tr>
                  </thead>
                  <tbody>
                    <%= for u <- @users do %>
                      <tr>
                        <td class="font-medium">{u.full_name}</td>
                        <td class="text-xs font-mono">{u.email}</td>
                        <td>
                          <%= if RBAC.has_permission?(@current_user, "users:manage") do %>
                            <.form for={%{}} id={"role-form-#{u.id}"} phx-change="update_user_role">
                              <input type="hidden" name="user_id" value={u.id} />
                              <select name="role" class="select select-bordered select-xs">
                                <%= for r <- Role.valid_roles() do %>
                                  <option value={r} selected={u.role.name == r}>
                                    {format_label(r)}
                                  </option>
                                <% end %>
                              </select>
                            </.form>
                          <% else %>
                            <span class="badge badge-sm badge-ghost">{format_label(u.role.name)}</span>
                          <% end %>
                        </td>
                        <td>
                          <span class={[
                            "badge badge-xs",
                            if(u.is_active, do: "badge-success", else: "badge-error")
                          ]}>
                            {if u.is_active, do: "Active", else: "Disabled"}
                          </span>
                        </td>
                      </tr>
                    <% end %>
                  </tbody>
                </table>
              </div>

              <%= if RBAC.has_permission?(@current_user, "users:manage") do %>
                <div class="rounded-xl border border-base-300 bg-base-100 p-5 shadow-xs space-y-4">
                  <h2 class="text-base font-semibold">Create User</h2>
                  <.form
                    for={@user_form}
                    id="create-user-form"
                    phx-submit="create_user"
                    class="space-y-3"
                  >
                    <.input field={@user_form[:full_name]} label="Full Name" required />
                    <.input field={@user_form[:email]} type="email" label="Email" required />
                    <.input field={@user_form[:password]} type="password" label="Password" required />
                    <.input
                      field={@user_form[:role]}
                      type="select"
                      label="Role"
                      options={Enum.map(Role.valid_roles(), &{format_label(&1), &1})}
                    />
                    <.input field={@user_form[:department]} label="Department" />
                    <button type="submit" class="btn btn-primary btn-sm w-full">Create User</button>
                  </.form>
                </div>
              <% end %>
            </div>
          <% :audit -> %>
            <div class="rounded-xl border border-base-300 bg-base-100 p-5 shadow-xs overflow-x-auto">
              <h2 class="text-base font-semibold mb-4">Audit Logs</h2>
              <table class="table table-xs">
                <thead>
                  <tr>
                    <th>Time</th>
                    <th>Actor</th>
                    <th>Action</th>
                    <th>Entity</th>
                    <th>IP</th>
                  </tr>
                </thead>
                <tbody>
                  <%= for log <- @audit_logs.items do %>
                    <tr>
                      <td class="whitespace-nowrap">{format_datetime(log.inserted_at)}</td>
                      <td>{log.actor_email || "System"}</td>
                      <td class="font-mono">{log.action}</td>
                      <td>{log.entity_type}</td>
                      <td class="font-mono text-base-content/60">{log.ip_address || "—"}</td>
                    </tr>
                  <% end %>
                </tbody>
              </table>
            </div>
        <% end %>
      </div>
    </Layouts.app>
    """
  end
end
