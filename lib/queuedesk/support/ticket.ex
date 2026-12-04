defmodule QueueDesk.Support.Ticket do
  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  @statuses ~w(open in_progress pending resolved closed)
  @priorities ~w(low medium high urgent)

  schema "tickets" do
    field :ticket_number, :integer, read_after_writes: true
    field :subject, :string
    field :description, :string
    field :status, :string, default: "open"
    field :priority, :string, default: "medium"
    field :requester_name, :string
    field :requester_email, :string
    field :resolved_at, :utc_datetime

    belongs_to :queue, QueueDesk.Support.Queue
    belongs_to :assigned_agent, QueueDesk.Accounts.Agent
    belongs_to :created_by_user, QueueDesk.Accounts.User

    many_to_many :tags, QueueDesk.Support.Tag,
      join_through: QueueDesk.Support.TicketTag,
      on_replace: :delete

    has_many :comments, QueueDesk.Support.Comment
    has_many :activities, QueueDesk.Support.TicketActivity

    timestamps(type: :utc_datetime)
  end

  def statuses, do: @statuses
  def priorities, do: @priorities

  def create_changeset(ticket, attrs, created_by_user_id) do
    ticket
    |> cast(attrs, [
      :subject,
      :description,
      :priority,
      :queue_id,
      :assigned_agent_id,
      :requester_name,
      :requester_email
    ])
    |> put_change(:created_by_user_id, created_by_user_id)
    |> put_change(:status, "open")
    |> validate_required([
      :subject,
      :description,
      :priority,
      :queue_id,
      :created_by_user_id,
      :requester_name,
      :requester_email
    ])
    |> update_change(:subject, &String.trim/1)
    |> update_change(:description, &String.trim/1)
    |> update_change(:requester_name, &String.trim/1)
    |> update_change(:requester_email, &String.trim/1)
    |> validate_length(:subject, min: 3, max: 200)
    |> validate_length(:description, min: 10, max: 10_000)
    |> validate_length(:requester_name, min: 2, max: 120)
    |> validate_format(:requester_email, ~r/^[^\s]+@[^\s]+$/,
      message: "must be a valid email address"
    )
    |> validate_length(:requester_email, max: 255)
    |> validate_inclusion(:priority, @priorities)
    |> foreign_key_constraint(:queue_id)
    |> foreign_key_constraint(:assigned_agent_id)
  end

  def update_changeset(ticket, attrs) do
    ticket
    |> cast(attrs, [
      :subject,
      :description,
      :status,
      :priority,
      :queue_id,
      :assigned_agent_id,
      :resolved_at
    ])
    |> validate_length(:subject, min: 3, max: 200)
    |> validate_length(:description, min: 10, max: 10_000)
    |> validate_inclusion(:status, @statuses)
    |> validate_inclusion(:priority, @priorities)
    |> foreign_key_constraint(:queue_id)
    |> foreign_key_constraint(:assigned_agent_id)
  end
end
