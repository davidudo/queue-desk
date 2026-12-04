defmodule QueueDesk.Support.Queue do
  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "queues" do
    field :name, :string
    field :slug, :string
    field :description, :string, default: ""
    field :is_active, :boolean, default: true

    has_many :tickets, QueueDesk.Support.Ticket

    timestamps(type: :utc_datetime)
  end

  def create_changeset(queue, attrs) do
    queue
    |> cast(attrs, [:name, :slug, :description, :is_active])
    |> validate_required([:name, :slug])
    |> update_change(:name, &String.trim/1)
    |> update_change(:slug, &String.downcase(String.trim(&1)))
    |> validate_length(:name, min: 2, max: 80)
    |> validate_length(:slug, min: 2, max: 80)
    |> validate_length(:description, max: 500)
    |> validate_format(:slug, ~r/^[a-z0-9-]+$/,
      message: "must be lowercase alphanumeric with hyphens"
    )
    |> unique_constraint(:name)
    |> unique_constraint(:slug)
  end

  def update_changeset(queue, attrs) do
    queue
    |> cast(attrs, [:name, :description, :is_active])
    |> update_change(:name, &String.trim/1)
    |> validate_length(:name, min: 2, max: 80)
    |> validate_length(:description, max: 500)
    |> unique_constraint(:name)
  end
end
