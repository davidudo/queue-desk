defmodule QueueDeskWeb.API.V1.AuthController do
  use QueueDeskWeb, :controller

  alias QueueDesk.Accounts
  alias QueueDeskWeb.API.V1.JSONHelpers
  alias QueueDeskWeb.Auth

  action_fallback QueueDeskWeb.API.V1.FallbackController

  def login(conn, %{"email" => email, "password" => password}) do
    meta = %{
      ip_address: Auth.client_ip(conn),
      user_agent: get_req_header(conn, "user-agent") |> List.first()
    }

    with {:ok, %{user: user, token: token, expires_at: expires_at}} <-
           Accounts.authenticate_user(email, password, meta) do
      conn
      |> put_resp_cookie(Auth.auth_cookie_name(), token,
        http_only: true,
        same_site: "Lax",
        max_age: 8 * 3600
      )
      |> json(%{
        data: %{
          user: JSONHelpers.user_json(user),
          token: token,
          expires_at: DateTime.to_iso8601(expires_at)
        }
      })
    end
  end

  def login(conn, _params) do
    conn
    |> put_status(:unprocessable_entity)
    |> json(%{error: %{code: "VALIDATION_ERROR", message: "Email and password are required"}})
  end

  def logout(conn, _params) do
    if token = conn.assigns[:auth_token] do
      Accounts.revoke_session(token, conn.assigns[:current_user], Auth.client_ip(conn))
    end

    conn
    |> delete_resp_cookie(Auth.auth_cookie_name())
    |> json(%{data: %{logged_out: true}})
  end

  def me(conn, _params) do
    json(conn, %{data: %{user: JSONHelpers.user_json(conn.assigns.current_user)}})
  end
end
