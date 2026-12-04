defmodule QueueDesk.Repo do
  use Ecto.Repo,
    otp_app: :queuedesk,
    adapter: Ecto.Adapters.Postgres
end
