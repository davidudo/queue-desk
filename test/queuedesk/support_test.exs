defmodule QueueDesk.SupportTest do
  use QueueDesk.DataCase, async: true

  import QueueDesk.Fixtures
  alias QueueDesk.Support

  test "create, filter, update, comment, and tag tickets" do
    user = user_fixture(%{role: "support_agent"})
    queue = queue_fixture(%{name: "API & Integrations", slug: "api-integrations"})
    tag = tag_fixture(%{name: "webhook"})

    {:ok, ticket} =
      Support.create_ticket(
        %{
          "subject" => "Delayed order webhook",
          "description" => "Order webhooks are arriving 15 minutes late.",
          "priority" => "urgent",
          "queue_id" => queue.id,
          "requester_name" => "Hannah",
          "requester_email" => "hannah@nordic.io",
          "tag_ids" => [tag.id]
        },
        user
      )

    assert ticket.subject == "Delayed order webhook"
    assert ticket.status == "open"
    assert length(ticket.tags) == 1

    %{items: items, meta: meta} =
      Support.list_tickets(%{"search" => "Delayed", "status" => "open"})

    assert meta.total_count == 1
    assert hd(items).id == ticket.id

    {:ok, resolved} = Support.update_ticket(ticket.id, %{"status" => "resolved"}, user)
    assert resolved.status == "resolved"
    assert resolved.resolved_at != nil

    {:ok, reopened} = Support.update_ticket(ticket.id, %{"status" => "open"}, user)
    assert reopened.status == "open"
    assert reopened.resolved_at == nil

    {:ok, comment} =
      Support.add_comment(
        ticket.id,
        %{"body" => "Investigating EU workers", "is_internal" => true},
        user
      )

    assert comment.is_internal == true

    summary = Support.dashboard_summary()
    assert summary.totals.all >= 1
    assert summary.totals.open >= 1
  end
end
