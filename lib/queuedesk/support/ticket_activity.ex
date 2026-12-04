defmodule QueueDesk.Support.TicketActivity do
  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "ticket_activity" do
    field :action, :string
    field :field_name, :string
    field :old_value, :string
    field :new_value, :string

    belongs_to :ticket, QueueDesk.Support.Ticket
    belongs_to :actor, QueueDesk.Accounts.User

    timestamps(type: :utc_datetime, updated_at: false)
  end

  def changeset(activity, attrs) do
    activity
    |> cast(attrs, [:ticket_id, :actor_id, :action, :field_name, :old_value, :new_value])
    |> validate_required([:ticket_id, :action])
  end
end
