defmodule QueueDeskWeb.PageControllerTest do
  use QueueDeskWeb.ConnCase

  test "GET / redirects unauthenticated users to /login", %{conn: conn} do
    conn = get(conn, ~p"/")
    assert redirected_to(conn) == ~p"/login"
  end
end
