defmodule QueueDesk.Accounts.Role do
  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  @valid_roles ~w(admin supervisor support_agent)

  schema "roles" do
    field :name, :string
    field :description, :string, default: ""

    has_many :users, QueueDesk.Accounts.User

    timestamps(type: :utc_datetime, updated_at: false)
  end

  def valid_roles, do: @valid_roles

  def changeset(role, attrs) do
    role
    |> cast(attrs, [:name, :description])
    |> validate_required([:name])
    |> validate_inclusion(:name, @valid_roles)
    |> unique_constraint(:name)
  end
end
