defmodule QueueDeskWeb.API.V1.TicketController do
  use QueueDeskWeb, :controller

  alias QueueDesk.Support
  alias QueueDeskWeb.API.V1.JSONHelpers
  alias QueueDeskWeb.Auth
  import QueueDeskWeb.Auth, only: [require_api_permission: 2]

  action_fallback QueueDeskWeb.API.V1.FallbackController

  plug :require_api_permission, "tickets:read" when action in [:index, :show]
  plug :require_api_permission, "tickets:create" when action in [:create]
  plug :require_api_permission, "tickets:update" when action in [:update, :add_tag, :remove_tag]
  plug :require_api_permission, "tickets:comment" when action in [:add_comment]

  def index(conn, params) do
    %{items: items, meta: meta} = Support.list_tickets(params)

    json(conn, %{
      data: Enum.map(items, &JSONHelpers.ticket_summary_json/1),
      meta: meta
    })
  end

  def show(conn, %{"id" => id}) do
    with {:ok, uuid} <- Ecto.UUID.cast(id),
         %{} = ticket <- Support.get_ticket(uuid) do
      json(conn, %{data: JSONHelpers.ticket_detail_json(ticket)})
    else
      _ -> {:error, :not_found}
    end
  end

  def create(conn, params) do
    attrs = normalize_ticket_params(params)

    with {:ok, ticket} <-
           Support.create_ticket(attrs, conn.assigns.current_user, Auth.client_ip(conn)) do
      conn
      |> put_status(:created)
      |> json(%{data: JSONHelpers.ticket_detail_json(ticket)})
    end
  end

  def update(conn, %{"id" => id} = params) do
    attrs = normalize_ticket_params(params)

    with {:ok, uuid} <- Ecto.UUID.cast(id),
         {:ok, ticket} <-
           Support.update_ticket(uuid, attrs, conn.assigns.current_user, Auth.client_ip(conn)) do
      json(conn, %{data: JSONHelpers.ticket_detail_json(ticket)})
    else
      :error -> {:error, :not_found}
      other -> other
    end
  end

  def add_comment(conn, %{"id" => id} = params) do
    attrs = %{
      "body" => params["body"],
      "is_internal" => Map.get(params, "is_internal", Map.get(params, "isInternal", false))
    }

    with {:ok, uuid} <- Ecto.UUID.cast(id),
         {:ok, comment} <- Support.add_comment(uuid, attrs, conn.assigns.current_user) do
      conn
      |> put_status(:created)
      |> json(%{data: JSONHelpers.comment_json(comment)})
    else
      :error -> {:error, :not_found}
      other -> other
    end
  end

  def add_tag(conn, %{"id" => id} = params) do
    tag_id = params["tag_id"] || params["tagId"]

    with {:ok, ticket_uuid} <- Ecto.UUID.cast(id),
         {:ok, tag_uuid} <- Ecto.UUID.cast(tag_id || ""),
         {:ok, ticket} <- Support.add_tag(ticket_uuid, tag_uuid, conn.assigns.current_user) do
      json(conn, %{data: JSONHelpers.ticket_detail_json(ticket)})
    else
      :error -> {:error, :not_found}
      other -> other
    end
  end

  def remove_tag(conn, %{"id" => id, "tag_id" => tag_id}) do
    with {:ok, ticket_uuid} <- Ecto.UUID.cast(id),
         {:ok, tag_uuid} <- Ecto.UUID.cast(tag_id),
         {:ok, ticket} <- Support.remove_tag(ticket_uuid, tag_uuid, conn.assigns.current_user) do
      json(conn, %{data: JSONHelpers.ticket_detail_json(ticket)})
    else
      :error -> {:error, :not_found}
      other -> other
    end
  end

  defp normalize_ticket_params(params) do
    params
    |> maybe_rename("queueId", "queue_id")
    |> maybe_rename("assignedAgentId", "assigned_agent_id")
    |> maybe_rename("requesterName", "requester_name")
    |> maybe_rename("requesterEmail", "requester_email")
    |> maybe_rename("tagIds", "tag_ids")
  end

  defp maybe_rename(map, from, to) do
    if Map.has_key?(map, from) and not Map.has_key?(map, to) do
      Map.put(map, to, Map.get(map, from))
    else
      map
    end
  end
end
