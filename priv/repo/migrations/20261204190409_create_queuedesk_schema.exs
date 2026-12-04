defmodule QueueDesk.Repo.Migrations.CreateQueuedeskSchema do
  use Ecto.Migration

  def change do
    execute "CREATE EXTENSION IF NOT EXISTS pgcrypto", "SELECT 1"

    # 1. Roles
    create table(:roles, primary_key: false) do
      add :id, :binary_id, primary_key: true, default: fragment("gen_random_uuid()")
      add :name, :string, size: 32, null: false
      add :description, :text, null: false, default: ""

      timestamps(type: :utc_datetime, updated_at: false)
    end

    create unique_index(:roles, [:name])

    create constraint(:roles, :roles_name_check,
             check: "name IN ('admin', 'supervisor', 'support_agent')"
           )

    # 2. Users
    create table(:users, primary_key: false) do
      add :id, :binary_id, primary_key: true, default: fragment("gen_random_uuid()")
      add :email, :string, size: 255, null: false
      add :full_name, :string, size: 120, null: false
      add :password_hash, :text, null: false
      add :role_id, references(:roles, type: :binary_id, on_delete: :restrict), null: false
      add :is_active, :boolean, null: false, default: true

      timestamps(type: :utc_datetime)
    end

    create unique_index(:users, [:email])

    # 3. Agents
    create table(:agents, primary_key: false) do
      add :id, :binary_id, primary_key: true, default: fragment("gen_random_uuid()")
      add :user_id, references(:users, type: :binary_id, on_delete: :delete_all), null: false
      add :department, :string, size: 80, null: false, default: "General Support"
      add :max_capacity, :integer, null: false, default: 25
      add :is_available, :boolean, null: false, default: true

      timestamps(type: :utc_datetime)
    end

    create unique_index(:agents, [:user_id])

    create constraint(:agents, :agents_max_capacity_check,
             check: "max_capacity > 0 AND max_capacity <= 500"
           )

    # 4. Sessions
    create table(:sessions, primary_key: false) do
      add :id, :binary_id, primary_key: true, default: fragment("gen_random_uuid()")
      add :user_id, references(:users, type: :binary_id, on_delete: :delete_all), null: false
      add :token_hash, :string, size: 128, null: false
      add :expires_at, :utc_datetime, null: false
      add :revoked_at, :utc_datetime
      add :ip_address, :string, size: 64
      add :user_agent, :text

      timestamps(type: :utc_datetime, updated_at: false)
    end

    create unique_index(:sessions, [:token_hash])
    create index(:sessions, [:user_id])

    # 5. Queues
    create table(:queues, primary_key: false) do
      add :id, :binary_id, primary_key: true, default: fragment("gen_random_uuid()")
      add :name, :string, size: 80, null: false
      add :slug, :string, size: 80, null: false
      add :description, :text, null: false, default: ""
      add :is_active, :boolean, null: false, default: true

      timestamps(type: :utc_datetime)
    end

    create unique_index(:queues, [:name])
    create unique_index(:queues, [:slug])

    # 6. Tags
    create table(:tags, primary_key: false) do
      add :id, :binary_id, primary_key: true, default: fragment("gen_random_uuid()")
      add :name, :string, size: 50, null: false
      add :color, :string, size: 7, null: false, default: "#6366f1"

      timestamps(type: :utc_datetime, updated_at: false)
    end

    create unique_index(:tags, [:name])

    create constraint(:tags, :tags_color_check, check: "color ~ '^#[0-9a-fA-F]{6}$'")

    # 7. Tickets
    create table(:tickets, primary_key: false) do
      add :id, :binary_id, primary_key: true, default: fragment("gen_random_uuid()")
      add :ticket_number, :serial, null: false
      add :subject, :string, size: 200, null: false
      add :description, :text, null: false
      add :status, :string, size: 20, null: false, default: "open"
      add :priority, :string, size: 20, null: false, default: "medium"
      add :queue_id, references(:queues, type: :binary_id, on_delete: :restrict), null: false
      add :assigned_agent_id, references(:agents, type: :binary_id, on_delete: :nilify_all)

      add :created_by_user_id, references(:users, type: :binary_id, on_delete: :restrict),
        null: false

      add :requester_name, :string, size: 120, null: false
      add :requester_email, :string, size: 255, null: false
      add :resolved_at, :utc_datetime

      timestamps(type: :utc_datetime)
    end

    create unique_index(:tickets, [:ticket_number])
    create index(:tickets, [:status])
    create index(:tickets, [:priority])
    create index(:tickets, [:queue_id])
    create index(:tickets, [:assigned_agent_id])
    create index(:tickets, [:updated_at])

    create constraint(:tickets, :tickets_status_check,
             check: "status IN ('open', 'in_progress', 'pending', 'resolved', 'closed')"
           )

    create constraint(:tickets, :tickets_priority_check,
             check: "priority IN ('low', 'medium', 'high', 'urgent')"
           )

    # 8. Ticket Tags
    create table(:ticket_tags, primary_key: false) do
      add :ticket_id, references(:tickets, type: :binary_id, on_delete: :delete_all),
        primary_key: true

      add :tag_id, references(:tags, type: :binary_id, on_delete: :delete_all), primary_key: true

      timestamps(type: :utc_datetime, updated_at: false)
    end

    # 9. Comments
    create table(:comments, primary_key: false) do
      add :id, :binary_id, primary_key: true, default: fragment("gen_random_uuid()")
      add :ticket_id, references(:tickets, type: :binary_id, on_delete: :delete_all), null: false
      add :author_id, references(:users, type: :binary_id, on_delete: :restrict), null: false
      add :body, :text, null: false
      add :is_internal, :boolean, null: false, default: false

      timestamps(type: :utc_datetime, updated_at: false)
    end

    create index(:comments, [:ticket_id, :inserted_at])

    # 10. Ticket Activity
    create table(:ticket_activity, primary_key: false) do
      add :id, :binary_id, primary_key: true, default: fragment("gen_random_uuid()")
      add :ticket_id, references(:tickets, type: :binary_id, on_delete: :delete_all), null: false
      add :actor_id, references(:users, type: :binary_id, on_delete: :nilify_all)
      add :action, :string, size: 64, null: false
      add :field_name, :string, size: 64
      add :old_value, :text
      add :new_value, :text

      timestamps(type: :utc_datetime, updated_at: false)
    end

    create index(:ticket_activity, [:ticket_id, :inserted_at])

    # 11. Audit Logs
    create table(:audit_logs, primary_key: false) do
      add :id, :binary_id, primary_key: true, default: fragment("gen_random_uuid()")
      add :actor_id, references(:users, type: :binary_id, on_delete: :nilify_all)
      add :actor_email, :string, size: 255
      add :action, :string, size: 100, null: false
      add :entity_type, :string, size: 64, null: false
      add :entity_id, :string, size: 128
      add :metadata, :map, null: false, default: %{}
      add :ip_address, :string, size: 64

      timestamps(type: :utc_datetime, updated_at: false)
    end

    create index(:audit_logs, [:inserted_at])
  end
end
