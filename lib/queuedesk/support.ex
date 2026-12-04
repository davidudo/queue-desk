defmodule QueueDesk.Support do
  @moduledoc """
  Support context: queues, tags, tickets, comments, activity, and dashboard metrics.
  """

  import Ecto.Query
  alias QueueDesk.Accounts.Agent
  alias QueueDesk.Audit
  alias QueueDesk.Repo
  alias QueueDesk.Support.{Comment, Queue, Tag, Ticket, TicketActivity, TicketTag}

  # --- Queues ---

  def list_queues do
    from(q in Queue, order_by: [asc: q.name])
    |> Repo.all()
  end

  def create_queue(attrs, actor, ip_address \\ nil) do
    case %Queue{} |> Queue.create_changeset(attrs) |> Repo.insert() do
      {:ok, queue} ->
        Audit.log(%{
          actor_id: actor.id,
          actor_email: actor.email,
          action: "queue.created",
          entity_type: "queue",
          entity_id: queue.id,
          metadata: %{name: queue.name, slug: queue.slug},
          ip_address: ip_address
        })

        {:ok, queue}

      error ->
        error
    end
  end

  def update_queue(id, attrs, actor, ip_address \\ nil) do
    with %Queue{} = queue <- Repo.get(Queue, id) || {:error, :not_found},
         {:ok, updated} <- queue |> Queue.update_changeset(attrs) |> Repo.update() do
      Audit.log(%{
        actor_id: actor.id,
        actor_email: actor.email,
        action: "queue.updated",
        entity_type: "queue",
        entity_id: updated.id,
        metadata: %{name: updated.name, is_active: updated.is_active},
        ip_address: ip_address
      })

      {:ok, updated}
    end
  end

  # --- Tags ---

  def list_tags do
    from(t in Tag, order_by: [asc: t.name])
    |> Repo.all()
  end

  def create_tag(attrs, actor, ip_address \\ nil) do
    case %Tag{} |> Tag.changeset(attrs) |> Repo.insert() do
      {:ok, tag} ->
        Audit.log(%{
          actor_id: actor.id,
          actor_email: actor.email,
          action: "tag.created",
          entity_type: "tag",
          entity_id: tag.id,
          metadata: %{name: tag.name},
          ip_address: ip_address
        })

        {:ok, tag}

      error ->
        error
    end
  end

  def delete_tag(id, actor, ip_address \\ nil) do
    with %Tag{} = tag <- Repo.get(Tag, id) || {:error, :not_found},
         {:ok, _} <- Repo.delete(tag) do
      Audit.log(%{
        actor_id: actor.id,
        actor_email: actor.email,
        action: "tag.deleted",
        entity_type: "tag",
        entity_id: id,
        ip_address: ip_address
      })

      :ok
    end
  end

  # --- Tickets ---

  def list_tickets(params \\ %{}) do
    page = max(1, parse_int(params["page"] || params[:page], 1))
    page_size = params["page_size"] || params["pageSize"] || params[:page_size] || 25
    page_size = page_size |> parse_int(25) |> min(100) |> max(1)

    query =
      from(t in Ticket)
      |> apply_ticket_filters(params)
      |> apply_ticket_sort(params)

    total_count = Repo.aggregate(exclude(query, :order_by), :count, :id)
    offset = (page - 1) * page_size

    items =
      query
      |> limit(^page_size)
      |> offset(^offset)
      |> preload([:queue, :tags, assigned_agent: :user, created_by_user: :role])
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

  defp apply_ticket_filters(query, params) do
    query
    |> filter_search(params["search"] || params[:search])
    |> filter_eq(:status, params["status"] || params[:status])
    |> filter_eq(:priority, params["priority"] || params[:priority])
    |> filter_eq(:queue_id, params["queue_id"] || params["queueId"] || params[:queue_id])
    |> filter_assignee(params)
    |> filter_tag(params["tag_id"] || params["tagId"] || params[:tag_id])
  end

  defp filter_search(query, search) when is_binary(search) do
    trimmed = String.trim(search)

    if trimmed == "" do
      query
    else
      pattern = "%#{trimmed}%"

      case Integer.parse(trimmed) do
        {num, ""} ->
          where(
            query,
            [t],
            t.ticket_number == ^num or ilike(t.subject, ^pattern) or
              ilike(t.requester_name, ^pattern) or ilike(t.requester_email, ^pattern)
          )

        _ ->
          where(
            query,
            [t],
            ilike(t.subject, ^pattern) or ilike(t.requester_name, ^pattern) or
              ilike(t.requester_email, ^pattern)
          )
      end
    end
  end

  defp filter_search(query, _), do: query

  defp filter_eq(query, _field, nil), do: query
  defp filter_eq(query, _field, ""), do: query

  defp filter_eq(query, field, value) do
    where(query, [t], field(t, ^field) == ^value)
  end

  defp filter_assignee(query, params) do
    unassigned = params["unassigned"] || params[:unassigned]

    agent_id =
      params["assigned_agent_id"] || params["assignedAgentId"] || params[:assigned_agent_id]

    cond do
      unassigned in [true, "true"] ->
        where(query, [t], is_nil(t.assigned_agent_id))

      is_binary(agent_id) and agent_id != "" ->
        where(query, [t], t.assigned_agent_id == ^agent_id)

      true ->
        query
    end
  end

  defp filter_tag(query, tag_id) when is_binary(tag_id) and tag_id != "" do
    from(t in query,
      join: tt in TicketTag,
      on: tt.ticket_id == t.id and tt.tag_id == ^tag_id
    )
  end

  defp filter_tag(query, _), do: query

  defp apply_ticket_sort(query, params) do
    sort_by = params["sort_by"] || params["sortBy"] || params[:sort_by] || "created_at"
    sort_order = params["sort_order"] || params["sortOrder"] || params[:sort_order] || "desc"
    dir = if sort_order == "asc", do: :asc, else: :desc

    case sort_by do
      "updated_at" -> order_by(query, [t], [{^dir, t.updated_at}])
      "priority" -> order_by(query, [t], [{^dir, t.priority}, desc: t.inserted_at])
      "status" -> order_by(query, [t], [{^dir, t.status}, desc: t.inserted_at])
      "ticket_number" -> order_by(query, [t], [{^dir, t.ticket_number}])
      _ -> order_by(query, [t], [{^dir, t.inserted_at}])
    end
  end

  def get_ticket(id) do
    comments_query = from(c in Comment, order_by: [asc: c.inserted_at], preload: [:author])

    activities_query =
      from(a in TicketActivity, order_by: [desc: a.inserted_at], preload: [:actor])

    Ticket
    |> Repo.get(id)
    |> Repo.preload([
      :queue,
      :tags,
      assigned_agent: :user,
      created_by_user: :role,
      comments: comments_query,
      activities: activities_query
    ])
  end

  def create_ticket(attrs, actor, ip_address \\ nil) do
    tag_ids =
      Map.get(attrs, "tag_ids") || Map.get(attrs, "tagIds") || Map.get(attrs, :tag_ids) || []

    Repo.transaction(fn ->
      case %Ticket{} |> Ticket.create_changeset(attrs, actor.id) |> Repo.insert() do
        {:ok, ticket} ->
          Enum.each(Enum.uniq(tag_ids), fn tag_id ->
            Repo.insert!(%TicketTag{ticket_id: ticket.id, tag_id: tag_id}, on_conflict: :nothing)
          end)

          Repo.insert!(%TicketActivity{
            ticket_id: ticket.id,
            actor_id: actor.id,
            action: "ticket.created",
            new_value: ticket.subject
          })

          Audit.log(%{
            actor_id: actor.id,
            actor_email: actor.email,
            action: "ticket.created",
            entity_type: "ticket",
            entity_id: ticket.id,
            metadata: %{ticket_number: ticket.ticket_number, subject: ticket.subject},
            ip_address: ip_address
          })

          get_ticket(ticket.id)

        {:error, changeset} ->
          Repo.rollback(changeset)
      end
    end)
  end

  def update_ticket(id, attrs, actor, ip_address \\ nil) do
    case Repo.get(Ticket, id) do
      nil ->
        {:error, :not_found}

      ticket ->
        Repo.transaction(fn ->
          changeset = Ticket.update_changeset(ticket, attrs)

          changeset =
            case Ecto.Changeset.get_change(changeset, :status) do
              s when s in ["resolved", "closed"] ->
                Ecto.Changeset.put_change(
                  changeset,
                  :resolved_at,
                  ticket.resolved_at || DateTime.utc_now() |> DateTime.truncate(:second)
                )

              s when s in ["open", "in_progress", "pending"] ->
                Ecto.Changeset.put_change(changeset, :resolved_at, nil)

              nil ->
                changeset
            end

          case Repo.update(changeset) do
            {:ok, updated} ->
              record_field_changes(ticket, changeset.changes, actor.id)

              Audit.log(%{
                actor_id: actor.id,
                actor_email: actor.email,
                action: "ticket.updated",
                entity_type: "ticket",
                entity_id: updated.id,
                metadata: Map.keys(changeset.changes) |> Map.new(&{to_string(&1), true}),
                ip_address: ip_address
              })

              get_ticket(updated.id)

            {:error, cs} ->
              Repo.rollback(cs)
          end
        end)
    end
  end

  defp record_field_changes(ticket, changes, actor_id) do
    tracked = [:status, :priority, :queue_id, :assigned_agent_id, :subject]

    Enum.each(tracked, fn field ->
      if Map.has_key?(changes, field) do
        old_val = Map.get(ticket, field)
        new_val = Map.get(changes, field)

        if old_val != new_val do
          Repo.insert!(%TicketActivity{
            ticket_id: ticket.id,
            actor_id: actor_id,
            action: "ticket.field_updated",
            field_name: Atom.to_string(field),
            old_value: old_val && to_string(old_val),
            new_value: new_val && to_string(new_val)
          })
        end
      end
    end)
  end

  def add_comment(ticket_id, attrs, actor) do
    case Repo.get(Ticket, ticket_id) do
      nil ->
        {:error, :not_found}

      ticket ->
        Repo.transaction(fn ->
          case %Comment{} |> Comment.changeset(attrs, ticket.id, actor.id) |> Repo.insert() do
            {:ok, comment} ->
              now = DateTime.utc_now() |> DateTime.truncate(:second)

              from(t in Ticket, where: t.id == ^ticket.id)
              |> Repo.update_all(set: [updated_at: now])

              Repo.insert!(%TicketActivity{
                ticket_id: ticket.id,
                actor_id: actor.id,
                action:
                  if(comment.is_internal, do: "comment.internal_added", else: "comment.added")
              })

              Repo.preload(comment, [:author])

            {:error, cs} ->
              Repo.rollback(cs)
          end
        end)
    end
  end

  def add_tag(ticket_id, tag_id, actor) do
    with %Ticket{} <- Repo.get(Ticket, ticket_id) || {:error, :not_found},
         %Tag{} = tag <- Repo.get(Tag, tag_id) || {:error, :not_found} do
      Repo.insert!(%TicketTag{ticket_id: ticket_id, tag_id: tag_id}, on_conflict: :nothing)

      Repo.insert!(%TicketActivity{
        ticket_id: ticket_id,
        actor_id: actor.id,
        action: "tag.added",
        new_value: tag.name
      })

      {:ok, get_ticket(ticket_id)}
    end
  end

  def remove_tag(ticket_id, tag_id, actor) do
    with %Ticket{} <- Repo.get(Ticket, ticket_id) || {:error, :not_found} do
      tag = Repo.get(Tag, tag_id)

      from(tt in TicketTag, where: tt.ticket_id == ^ticket_id and tt.tag_id == ^tag_id)
      |> Repo.delete_all()

      if tag do
        Repo.insert!(%TicketActivity{
          ticket_id: ticket_id,
          actor_id: actor.id,
          action: "tag.removed",
          old_value: tag.name
        })
      end

      {:ok, get_ticket(ticket_id)}
    end
  end

  # --- Dashboard ---

  def dashboard_summary do
    status_counts =
      from(t in Ticket, group_by: t.status, select: {t.status, count(t.id)})
      |> Repo.all()
      |> Map.new()

    open = Map.get(status_counts, "open", 0)
    in_progress = Map.get(status_counts, "in_progress", 0)
    pending = Map.get(status_counts, "pending", 0)
    resolved = Map.get(status_counts, "resolved", 0)
    closed = Map.get(status_counts, "closed", 0)

    by_priority =
      from(t in Ticket, group_by: t.priority, select: %{priority: t.priority, count: count(t.id)})
      |> Repo.all()

    by_queue =
      from(q in Queue,
        left_join: t in Ticket,
        on: t.queue_id == q.id,
        group_by: [q.id, q.name],
        order_by: [desc: count(t.id), asc: q.name],
        select: %{queue_id: q.id, queue_name: q.name, count: count(t.id)}
      )
      |> Repo.all()

    agent_workload =
      from(a in Agent,
        join: u in assoc(a, :user),
        left_join: t in Ticket,
        on:
          t.assigned_agent_id == a.id and
            t.status in ["open", "in_progress", "pending"],
        group_by: [a.id, u.full_name, a.department, a.max_capacity, a.is_available],
        order_by: [desc: count(t.id), asc: u.full_name],
        limit: 12,
        select: %{
          agent_id: a.id,
          full_name: u.full_name,
          department: a.department,
          max_capacity: a.max_capacity,
          is_available: a.is_available,
          active_tickets: count(t.id)
        }
      )
      |> Repo.all()

    %{items: recent_tickets} =
      list_tickets(%{page: 1, page_size: 6, sort_by: "updated_at", sort_order: "desc"})

    %{
      totals: %{
        all: open + in_progress + pending + resolved + closed,
        open: open,
        in_progress: in_progress,
        pending: pending,
        resolved: resolved,
        closed: closed
      },
      by_priority: by_priority,
      by_queue: by_queue,
      recently_updated: recent_tickets,
      agent_workload: agent_workload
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
