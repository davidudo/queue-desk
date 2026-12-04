defmodule QueueDeskWeb.WorkspaceLiveTest do
  use QueueDeskWeb.ConnCase, async: true

  import Phoenix.LiveViewTest
  import QueueDesk.Fixtures

  defp log_in_user(conn, user) do
    {:ok, %{token: token}} =
      QueueDesk.Accounts.authenticate_user(user.email, "QueueDesk!Test2026")

    conn
    |> Phoenix.ConnTest.init_test_session(%{})
    |> Plug.Conn.put_session(:user_token, token)
  end

  test "login page renders and quick-fill works", %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/login")
    assert has_element?(view, "#login-form")
    assert has_element?(view, "#quick-admin")

    view |> element("#quick-agent") |> render_click()
    assert render(view) =~ "agent1@queuedesk.local"
  end

  test "authenticated user can view dashboard, create ticket, and add comment", %{conn: conn} do
    user = user_fixture(%{role: "admin", password: "QueueDesk!Test2026"})
    queue = queue_fixture(%{name: "Technical Support", slug: "tech-support"})
    ticket = ticket_fixture(user, queue, %{subject: "Existing FlowOps issue"})

    conn = log_in_user(conn, user)

    # Dashboard
    {:ok, dash_view, _html} = live(conn, ~p"/dashboard")
    assert has_element?(dash_view, "#stat-total")

    # Tickets list
    {:ok, tickets_view, _html} = live(conn, ~p"/tickets")
    assert has_element?(tickets_view, "#tickets-list")
    assert render(tickets_view) =~ "Existing FlowOps issue"

    # Ticket detail + comment
    {:ok, detail_view, _html} = live(conn, ~p"/tickets/#{ticket.id}")
    assert has_element?(detail_view, "#add-comment-form")

    detail_view
    |> form("#add-comment-form", comment: %{body: "Checked worker logs", is_internal: true})
    |> render_submit()

    assert render(detail_view) =~ "Checked worker logs"
    assert render(detail_view) =~ "Internal Note"

    # Admin page
    {:ok, admin_view, _html} = live(conn, ~p"/admin")
    assert has_element?(admin_view, "#create-queue-form")
  end
end
