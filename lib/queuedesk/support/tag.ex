defmodule QueueDesk.Support.Tag do
  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "tags" do
    field :name, :string
    field :color, :string, default: "#6366f1"

    many_to_many :tickets, QueueDesk.Support.Ticket, join_through: QueueDesk.Support.TicketTag

    timestamps(type: :utc_datetime, updated_at: false)
  end

  def changeset(tag, attrs) do
    tag
    |> cast(attrs, [:name, :color])
    |> validate_required([:name, :color])
    |> update_change(:name, &String.trim/1)
    |> update_change(:color, &String.trim/1)
    |> validate_length(:name, min: 2, max: 50)
    |> validate_format(:color, ~r/^#[0-9a-fA-F]{6}$/, message: "must be a 6-digit hex code")
    |> unique_constraint(:name)
  end
end
