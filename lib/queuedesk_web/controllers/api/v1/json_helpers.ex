defmodule QueueDeskWeb.API.V1.JSONHelpers do
  @moduledoc """
  JSON serialization helpers for API v1 responses.
  """

  def user_json(user) do
    %{
      id: user.id,
      email: user.email,
      full_name: user.full_name,
      role: user.role && user.role.name,
      is_active: user.is_active,
      agent_id: if(Ecto.assoc_loaded?(user.agent) && user.agent, do: user.agent.id, else: nil),
      created_at: user.inserted_at
    }
  end

  def agent_json(agent) do
    %{
      id: agent.id,
      user_id: agent.user_id,
      full_name: agent.user && agent.user.full_name,
      email: agent.user && agent.user.email,
      role: agent.user && agent.user.role && agent.user.role.name,
      department: agent.department,
      max_capacity: agent.max_capacity,
      is_available: agent.is_available
    }
  end

  def queue_json(queue) do
    %{
      id: queue.id,
      name: queue.name,
      slug: queue.slug,
      description: queue.description,
      is_active: queue.is_active,
      created_at: queue.inserted_at,
      updated_at: queue.updated_at
    }
  end

  def tag_json(tag) do
    %{
      id: tag.id,
      name: tag.name,
      color: tag.color,
      created_at: tag.inserted_at
    }
  end

  def ticket_summary_json(ticket) do
    %{
      id: ticket.id,
      ticket_number: ticket.ticket_number,
      subject: ticket.subject,
      status: ticket.status,
      priority: ticket.priority,
      requester_name: ticket.requester_name,
      requester_email: ticket.requester_email,
      queue:
        if(Ecto.assoc_loaded?(ticket.queue) && ticket.queue,
          do: %{id: ticket.queue.id, name: ticket.queue.name, slug: ticket.queue.slug},
          else: nil
        ),
      assigned_agent:
        if(Ecto.assoc_loaded?(ticket.assigned_agent) && ticket.assigned_agent,
          do: %{
            id: ticket.assigned_agent.id,
            full_name: ticket.assigned_agent.user && ticket.assigned_agent.user.full_name
          },
          else: nil
        ),
      tags:
        if(Ecto.assoc_loaded?(ticket.tags),
          do: Enum.map(ticket.tags, &tag_json/1),
          else: []
        ),
      resolved_at: ticket.resolved_at,
      created_at: ticket.inserted_at,
      updated_at: ticket.updated_at
    }
  end

  def ticket_detail_json(ticket) do
    ticket_summary_json(ticket)
    |> Map.merge(%{
      description: ticket.description,
      created_by_user:
        if(Ecto.assoc_loaded?(ticket.created_by_user) && ticket.created_by_user,
          do: %{
            id: ticket.created_by_user.id,
            full_name: ticket.created_by_user.full_name,
            email: ticket.created_by_user.email
          },
          else: nil
        ),
      comments:
        if(Ecto.assoc_loaded?(ticket.comments),
          do: Enum.map(ticket.comments, &comment_json/1),
          else: []
        ),
      activities:
        if(Ecto.assoc_loaded?(ticket.activities),
          do: Enum.map(ticket.activities, &activity_json/1),
          else: []
        )
    })
  end

  def comment_json(comment) do
    %{
      id: comment.id,
      ticket_id: comment.ticket_id,
      body: comment.body,
      is_internal: comment.is_internal,
      author:
        if(Ecto.assoc_loaded?(comment.author) && comment.author,
          do: %{
            id: comment.author.id,
            full_name: comment.author.full_name,
            email: comment.author.email
          },
          else: nil
        ),
      created_at: comment.inserted_at
    }
  end

  def activity_json(activity) do
    %{
      id: activity.id,
      action: activity.action,
      field_name: activity.field_name,
      old_value: activity.old_value,
      new_value: activity.new_value,
      actor:
        if(Ecto.assoc_loaded?(activity.actor) && activity.actor,
          do: %{id: activity.actor.id, full_name: activity.actor.full_name},
          else: nil
        ),
      created_at: activity.inserted_at
    }
  end

  def audit_log_json(log) do
    %{
      id: log.id,
      actor_id: log.actor_id,
      actor_email: log.actor_email,
      action: log.action,
      entity_type: log.entity_type,
      entity_id: log.entity_id,
      metadata: log.metadata,
      ip_address: log.ip_address,
      created_at: log.inserted_at
    }
  end

  def translate_errors(changeset) do
    Ecto.Changeset.traverse_errors(changeset, fn {msg, opts} ->
      Regex.replace(~r"%{(\w+)}", msg, fn _, key ->
        opts |> Keyword.get(String.to_existing_atom(key), key) |> to_string()
      end)
    end)
  end
end
