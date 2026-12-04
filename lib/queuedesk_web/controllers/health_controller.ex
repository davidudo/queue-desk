defmodule QueueDeskWeb.HealthController do
  use QueueDeskWeb, :controller

  def health(conn, _params) do
    json(conn, %{
      status: "ok",
      service: "queuedesk",
      timestamp: DateTime.utc_now() |> DateTime.to_iso8601()
    })
  end

  def ready(conn, _params) do
    case Ecto.Adapters.SQL.query(QueueDesk.Repo, "SELECT 1", []) do
      {:ok, _} ->
        json(conn, %{
          status: "ready",
          checks: %{database: "up"},
          timestamp: DateTime.utc_now() |> DateTime.to_iso8601()
        })

      {:error, _} ->
        conn
        |> put_status(:service_unavailable)
        |> json(%{
          status: "unavailable",
          checks: %{database: "down"},
          timestamp: DateTime.utc_now() |> DateTime.to_iso8601()
        })
    end
  end
end
