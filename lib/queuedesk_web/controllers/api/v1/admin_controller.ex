defmodule QueueDeskWeb.API.V1.AdminController do
  use QueueDeskWeb, :controller

  alias QueueDesk.Accounts
  alias QueueDesk.Audit
  alias QueueDesk.Support
  alias QueueDeskWeb.API.V1.JSONHelpers
  alias QueueDeskWeb.Auth
  import QueueDeskWeb.Auth, only: [require_api_permission: 2]

  action_fallback QueueDeskWeb.API.V1.FallbackController

  plug :require_api_permission, "queues:read" when action in [:list_queues]
  plug :require_api_permission, "queues:manage" when action in [:create_queue, :update_queue]
  plug :require_api_permission, "tags:read" when action in [:list_tags]
  plug :require_api_permission, "tags:manage" when action in [:create_tag, :delete_tag]
  plug :require_api_permission, "agents:read" when action in [:list_agents]
  plug :require_api_permission, "agents:manage" when action in [:update_agent]
  plug :require_api_permission, "users:read" when action in [:list_users]
  plug :require_api_permission, "users:manage" when action in [:create_user, :update_user_role]
  plug :require_api_permission, "audit:read" when action in [:list_audit_logs]

  def list_queues(conn, _params) do
    json(conn, %{data: Enum.map(Support.list_queues(), &JSONHelpers.queue_json/1)})
  end

  def create_queue(conn, params) do
    attrs = maybe_rename(params, "isActive", "is_active")

    with {:ok, queue} <-
           Support.create_queue(attrs, conn.assigns.current_user, Auth.client_ip(conn)) do
      conn
      |> put_status(:created)
      |> json(%{data: JSONHelpers.queue_json(queue)})
    end
  end

  def update_queue(conn, %{"id" => id} = params) do
    attrs = maybe_rename(params, "isActive", "is_active")

    with {:ok, uuid} <- Ecto.UUID.cast(id),
         {:ok, queue} <-
           Support.update_queue(uuid, attrs, conn.assigns.current_user, Auth.client_ip(conn)) do
      json(conn, %{data: JSONHelpers.queue_json(queue)})
    else
      :error -> {:error, :not_found}
      other -> other
    end
  end

  def list_tags(conn, _params) do
    json(conn, %{data: Enum.map(Support.list_tags(), &JSONHelpers.tag_json/1)})
  end

  def create_tag(conn, params) do
    with {:ok, tag} <-
           Support.create_tag(params, conn.assigns.current_user, Auth.client_ip(conn)) do
      conn
      |> put_status(:created)
      |> json(%{data: JSONHelpers.tag_json(tag)})
    end
  end

  def delete_tag(conn, %{"id" => id}) do
    with {:ok, uuid} <- Ecto.UUID.cast(id),
         :ok <- Support.delete_tag(uuid, conn.assigns.current_user, Auth.client_ip(conn)) do
      json(conn, %{data: %{deleted: true}})
    else
      :error -> {:error, :not_found}
      other -> other
    end
  end

  def list_agents(conn, _params) do
    json(conn, %{data: Enum.map(Accounts.list_agents(), &JSONHelpers.agent_json/1)})
  end

  def update_agent(conn, %{"id" => id} = params) do
    attrs =
      params
      |> maybe_rename("maxCapacity", "max_capacity")
      |> maybe_rename("isAvailable", "is_available")

    with {:ok, uuid} <- Ecto.UUID.cast(id),
         {:ok, agent} <-
           Accounts.update_agent(uuid, attrs, conn.assigns.current_user, Auth.client_ip(conn)) do
      json(conn, %{data: JSONHelpers.agent_json(agent)})
    else
      :error -> {:error, :not_found}
      other -> other
    end
  end

  def list_users(conn, _params) do
    json(conn, %{data: Enum.map(Accounts.list_users(), &JSONHelpers.user_json/1)})
  end

  def create_user(conn, params) do
    attrs = maybe_rename(params, "fullName", "full_name")

    with {:ok, user} <-
           Accounts.create_user(attrs, conn.assigns.current_user, Auth.client_ip(conn)) do
      conn
      |> put_status(:created)
      |> json(%{data: JSONHelpers.user_json(user)})
    end
  end

  def update_user_role(conn, %{"id" => id} = params) do
    attrs = maybe_rename(params, "isActive", "is_active")

    with {:ok, uuid} <- Ecto.UUID.cast(id),
         {:ok, user} <-
           Accounts.update_user_role(uuid, attrs, conn.assigns.current_user, Auth.client_ip(conn)) do
      json(conn, %{data: JSONHelpers.user_json(user)})
    else
      :error -> {:error, :not_found}
      other -> other
    end
  end

  def list_audit_logs(conn, params) do
    %{items: items, meta: meta} = Audit.list_audit_logs(params)

    json(conn, %{
      data: Enum.map(items, &JSONHelpers.audit_log_json/1),
      meta: meta
    })
  end

  defp maybe_rename(map, from, to) do
    if Map.has_key?(map, from) and not Map.has_key?(map, to) do
      Map.put(map, to, Map.get(map, from))
    else
      map
    end
  end
end
