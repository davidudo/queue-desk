defmodule QueueDeskWeb.API.V1.DashboardController do
  use QueueDeskWeb, :controller

  alias QueueDesk.Support
  alias QueueDeskWeb.API.V1.JSONHelpers
  import QueueDeskWeb.Auth, only: [require_api_permission: 2]

  plug :require_api_permission, "dashboard:read"

  def summary(conn, _params) do
    summary = Support.dashboard_summary()

    json(conn, %{
      data: %{
        totals: summary.totals,
        by_priority: summary.by_priority,
        by_queue: summary.by_queue,
        recently_updated: Enum.map(summary.recently_updated, &JSONHelpers.ticket_summary_json/1),
        agent_workload: summary.agent_workload
      }
    })
  end
end
