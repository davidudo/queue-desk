defmodule QueueDesk.Audit do
  @moduledoc """
  Audit logging context for tracking security and administrative events.
  """

  import Ecto.Query
  alias QueueDesk.Audit.AuditLog
  alias QueueDesk.Repo

  def log(attrs) when is_map(attrs) do
    %AuditLog{}
    |> AuditLog.changeset(attrs)
    |> Repo.insert()
  end

  def list_audit_logs(params \\ %{}) do
    page = max(1, parse_int(params["page"] || params[:page], 1))
    page_size = params["page_size"] || params["pageSize"] || params[:page_size] || 25
    page_size = page_size |> parse_int(25) |> min(100) |> max(1)
    action = params["action"] || params[:action]

    base_query =
      from(l in AuditLog,
        order_by: [desc: l.inserted_at]
      )

    query =
      if is_binary(action) and String.trim(action) != "" do
        pattern = "%#{String.trim(action)}%"
        where(base_query, [l], ilike(l.action, ^pattern))
      else
        base_query
      end

    total_count = Repo.aggregate(query, :count, :id)
    offset = (page - 1) * page_size

    items =
      query
      |> limit(^page_size)
      |> offset(^offset)
      |> Repo.all()

    %{
      items: items,
      meta: %{
        page: page,
        page_size: page_size,
        total_count: total_count,
        total_pages: max(1, ceil(total_count / page_size))
      }
    }
  end

  defp parse_int(nil, default), do: default
  defp parse_int(val, _default) when is_integer(val), do: val

  defp parse_int(val, default) when is_binary(val) do
    case Integer.parse(val) do
      {n, _} -> n
      :error -> default
    end
  end

  defp parse_int(_, default), do: default
end
