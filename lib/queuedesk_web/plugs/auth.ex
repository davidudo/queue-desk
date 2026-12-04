defmodule QueueDeskWeb.Auth do
  @moduledoc """
  Authentication plugs and LiveView on_mount hooks for browser and API requests.
  """

  import Plug.Conn
  import Phoenix.Controller

  alias QueueDesk.Accounts
  alias QueueDesk.RBAC

  @auth_cookie "queuedesk_token"

  # --- Browser Plugs ---

  def fetch_current_user(conn, _opts) do
    token = get_session(conn, :user_token)
    user = if is_binary(token), do: Accounts.get_user_by_session_token(token), else: nil

    conn
    |> assign(:current_user, user)
    |> assign(:current_token, token)
  end

  def require_authenticated_user(conn, _opts) do
    if conn.assigns[:current_user] do
      conn
    else
      conn
      |> put_flash(:error, "Please sign in to continue.")
      |> redirect(to: "/login")
      |> halt()
    end
  end

  def redirect_if_authenticated(conn, _opts) do
    if conn.assigns[:current_user] do
      conn
      |> redirect(to: "/dashboard")
      |> halt()
    else
      conn
    end
  end

  # --- API Plugs ---

  def fetch_api_user(conn, _opts) do
    token = extract_api_token(conn)
    user = if is_binary(token), do: Accounts.get_user_by_session_token(token), else: nil

    conn
    |> assign(:current_user, user)
    |> assign(:auth_token, token)
  end

  def require_api_user(conn, _opts) do
    if conn.assigns[:current_user] do
      conn
    else
      conn
      |> put_status(:unauthorized)
      |> json(%{
        error: %{code: "UNAUTHORIZED", message: "Authentication required"},
        request_id: conn.assigns[:request_id]
      })
      |> halt()
    end
  end

  def require_api_permission(conn, permission) do
    user = conn.assigns[:current_user]

    if user && RBAC.has_permission?(user, permission) do
      conn
    else
      conn
      |> put_status(:forbidden)
      |> json(%{
        error: %{code: "FORBIDDEN", message: "Missing required permission: #{permission}"},
        request_id: conn.assigns[:request_id]
      })
      |> halt()
    end
  end

  defp extract_api_token(conn) do
    case get_req_header(conn, "authorization") do
      ["Bearer " <> token | _] ->
        String.trim(token)

      _ ->
        conn = fetch_cookies(conn)
        conn.cookies[@auth_cookie]
    end
  end

  def auth_cookie_name, do: @auth_cookie

  def client_ip(conn) do
    case get_req_header(conn, "x-forwarded-for") do
      [ip | _] -> ip |> String.split(",") |> hd() |> String.trim()
      _ -> conn.remote_ip |> :inet.ntoa() |> to_string()
    end
  end

  # --- LiveView on_mount ---

  def on_mount(:mount_current_user, _params, session, socket) do
    {:cont, mount_current_user(socket, session)}
  end

  def on_mount(:ensure_authenticated, _params, session, socket) do
    socket = mount_current_user(socket, session)

    if socket.assigns.current_user do
      {:cont, socket}
    else
      {:halt, Phoenix.LiveView.redirect(socket, to: "/login")}
    end
  end

  def on_mount({:require_permission, permission}, _params, session, socket) do
    socket = mount_current_user(socket, session)
    user = socket.assigns.current_user

    cond do
      is_nil(user) ->
        {:halt, Phoenix.LiveView.redirect(socket, to: "/login")}

      RBAC.has_permission?(user, permission) ->
        {:cont, socket}

      true ->
        socket =
          socket
          |> Phoenix.LiveView.put_flash(:error, "You do not have permission to access that page.")
          |> Phoenix.LiveView.redirect(to: "/dashboard")

        {:halt, socket}
    end
  end

  defp mount_current_user(socket, session) do
    Phoenix.Component.assign_new(socket, :current_user, fn ->
      case session["user_token"] do
        token when is_binary(token) -> Accounts.get_user_by_session_token(token)
        _ -> nil
      end
    end)
  end
end
