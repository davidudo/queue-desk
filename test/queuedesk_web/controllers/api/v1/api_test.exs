defmodule QueueDeskWeb.API.V1.APITest do
  use QueueDeskWeb.ConnCase, async: true

  import QueueDesk.Fixtures

  test "GET /health and /ready return 200", %{conn: conn} do
    health = get(conn, ~p"/health")
    assert %{"status" => "ok", "service" => "queuedesk"} = json_response(health, 200)

    ready = get(conn, ~p"/ready")
    assert %{"status" => "ready", "checks" => %{"database" => "up"}} = json_response(ready, 200)
  end

  test "unauthenticated API requests return 401", %{conn: conn} do
    conn = get(conn, ~p"/api/v1/tickets")
    assert %{"error" => %{"code" => "UNAUTHORIZED"}} = json_response(conn, 401)
  end

  test "login, RBAC enforcement, ticket lifecycle, and logout", %{conn: conn} do
    agent_user = user_fixture(%{role: "support_agent", password: "QueueDesk!Test2026"})
    admin_user = user_fixture(%{role: "admin", password: "QueueDesk!Test2026"})
    queue = queue_fixture()

    # Login as support_agent
    login_conn =
      post(conn, ~p"/api/v1/auth/login", %{
        email: agent_user.email,
        password: "QueueDesk!Test2026"
      })

    assert %{"data" => %{"token" => agent_token, "user" => %{"role" => "support_agent"}}} =
             json_response(login_conn, 200)

    authed_agent = put_req_header(conn, "authorization", "Bearer #{agent_token}")

    # Support agent cannot create queues (403)
    forbidden_conn =
      post(authed_agent, ~p"/api/v1/admin/queues", %{name: "New Q", slug: "new-q"})

    assert %{"error" => %{"code" => "FORBIDDEN"}} = json_response(forbidden_conn, 403)

    # Support agent can create a ticket
    create_conn =
      post(authed_agent, ~p"/api/v1/tickets", %{
        subject: "API rate limit 429 on bulk sync",
        description: "Customer hits 429 when syncing 10k orders in one batch.",
        priority: "high",
        queueId: queue.id,
        requesterName: "Samira",
        requesterEmail: "samira@retail.co"
      })

    assert %{"data" => %{"id" => ticket_id, "status" => "open"}} = json_response(create_conn, 201)

    # Add comment
    comment_conn =
      post(authed_agent, ~p"/api/v1/tickets/#{ticket_id}/comments", %{
        body: "Recommended batching at 500 records.",
        isInternal: false
      })

    assert %{"data" => %{"body" => "Recommended batching at 500 records."}} =
             json_response(comment_conn, 201)

    # Dashboard summary
    dash_conn = get(authed_agent, ~p"/api/v1/dashboard/summary")
    assert %{"data" => %{"totals" => %{"all" => all}}} = json_response(dash_conn, 200)
    assert all >= 1

    # Admin can create queue and view audit logs
    admin_login =
      post(conn, ~p"/api/v1/auth/login", %{
        email: admin_user.email,
        password: "QueueDesk!Test2026"
      })

    %{"data" => %{"token" => admin_token}} = json_response(admin_login, 200)
    authed_admin = put_req_header(conn, "authorization", "Bearer #{admin_token}")

    q_conn =
      post(authed_admin, ~p"/api/v1/admin/queues", %{name: "VIP Support", slug: "vip-support"})

    assert %{"data" => %{"slug" => "vip-support"}} = json_response(q_conn, 201)

    audit_conn = get(authed_admin, ~p"/api/v1/admin/audit-logs")
    assert %{"data" => logs} = json_response(audit_conn, 200)
    assert length(logs) >= 1

    # Logout revokes token
    logout_conn = post(authed_agent, ~p"/api/v1/auth/logout")
    assert %{"data" => %{"logged_out" => true}} = json_response(logout_conn, 200)

    revoked_conn = get(authed_agent, ~p"/api/v1/auth/me")
    assert json_response(revoked_conn, 401)
  end
end
