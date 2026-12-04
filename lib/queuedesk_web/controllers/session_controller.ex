defmodule QueueDeskWeb.SessionController do
  use QueueDeskWeb, :controller

  alias QueueDesk.Accounts
  alias QueueDeskWeb.Auth

  def create(conn, %{"email" => email, "password" => password}) do
    meta = %{
      ip_address: Auth.client_ip(conn),
      user_agent: get_req_header(conn, "user-agent") |> List.first()
    }

    case Accounts.authenticate_user(email, password, meta) do
      {:ok, %{token: token}} ->
        conn
        |> configure_session(renew: true)
        |> put_session(:user_token, token)
        |> put_flash(:info, "Welcome back to QueueDesk.")
        |> redirect(to: "/dashboard")

      {:error, :invalid_credentials} ->
        conn
        |> put_flash(:error, "Invalid email or password.")
        |> redirect(to: "/login")
    end
  end

  def delete(conn, _params) do
    token = get_session(conn, :user_token)
    user = conn.assigns[:current_user]

    if is_binary(token) do
      Accounts.revoke_session(token, user, Auth.client_ip(conn))
    end

    conn
    |> configure_session(drop: true)
    |> put_flash(:info, "You have been signed out.")
    |> redirect(to: "/login")
  end
end
