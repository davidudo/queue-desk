defmodule QueueDesk.Audit.AuditLog do
  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "audit_logs" do
    field :actor_email, :string
    field :action, :string
    field :entity_type, :string
    field :entity_id, :string
    field :metadata, :map, default: %{}
    field :ip_address, :string

    belongs_to :actor, QueueDesk.Accounts.User

    timestamps(type: :utc_datetime, updated_at: false)
  end

  def changeset(log, attrs) do
    log
    |> cast(attrs, [
      :actor_id,
      :actor_email,
      :action,
      :entity_type,
      :entity_id,
      :metadata,
      :ip_address
    ])
    |> validate_required([:action, :entity_type])
  end
end
