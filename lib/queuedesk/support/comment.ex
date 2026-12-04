defmodule QueueDesk.Support.Comment do
  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "comments" do
    field :body, :string
    field :is_internal, :boolean, default: false

    belongs_to :ticket, QueueDesk.Support.Ticket
    belongs_to :author, QueueDesk.Accounts.User

    timestamps(type: :utc_datetime, updated_at: false)
  end

  def changeset(comment, attrs, ticket_id, author_id) do
    comment
    |> cast(attrs, [:body, :is_internal])
    |> put_change(:ticket_id, ticket_id)
    |> put_change(:author_id, author_id)
    |> validate_required([:body, :ticket_id, :author_id])
    |> update_change(:body, &String.trim/1)
    |> validate_length(:body, min: 1, max: 5_000)
  end
end
