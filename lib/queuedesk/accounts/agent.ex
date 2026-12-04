defmodule QueueDesk.Accounts.Agent do
  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "agents" do
    field :department, :string, default: "General Support"
    field :max_capacity, :integer, default: 25
    field :is_available, :boolean, default: true

    belongs_to :user, QueueDesk.Accounts.User
    has_many :assigned_tickets, QueueDesk.Support.Ticket, foreign_key: :assigned_agent_id

    timestamps(type: :utc_datetime)
  end

  def create_changeset(agent, attrs, user_id) do
    agent
    |> cast(attrs, [:department, :max_capacity, :is_available])
    |> put_change(:user_id, user_id)
    |> validate_required([:user_id, :department, :max_capacity])
    |> validate_length(:department, min: 2, max: 80)
    |> validate_number(:max_capacity, greater_than_or_equal_to: 1, less_than_or_equal_to: 500)
    |> unique_constraint(:user_id)
  end

  def update_changeset(agent, attrs) do
    agent
    |> cast(attrs, [:department, :max_capacity, :is_available])
    |> validate_length(:department, min: 2, max: 80)
    |> validate_number(:max_capacity, greater_than_or_equal_to: 1, less_than_or_equal_to: 500)
  end
end
