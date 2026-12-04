defmodule QueueDesk.Support.TicketTag do
  use Ecto.Schema

  @primary_key false
  @foreign_key_type :binary_id

  schema "ticket_tags" do
    belongs_to :ticket, QueueDesk.Support.Ticket, primary_key: true
    belongs_to :tag, QueueDesk.Support.Tag, primary_key: true

    timestamps(type: :utc_datetime, updated_at: false)
  end
end
