defmodule QueueDesk.Accounts.User do
  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "users" do
    field :email, :string
    field :full_name, :string
    field :password_hash, :string
    field :password, :string, virtual: true, redact: true
    field :is_active, :boolean, default: true

    belongs_to :role, QueueDesk.Accounts.Role
    has_one :agent, QueueDesk.Accounts.Agent
    has_many :sessions, QueueDesk.Accounts.Session

    timestamps(type: :utc_datetime)
  end

  def create_changeset(user, attrs, role_id) do
    user
    |> cast(attrs, [:email, :full_name, :password, :is_active])
    |> put_change(:role_id, role_id)
    |> validate_required([:email, :full_name, :password, :role_id])
    |> update_change(:email, &String.downcase(String.trim(&1)))
    |> update_change(:full_name, &String.trim/1)
    |> validate_format(:email, ~r/^[^\s]+@[^\s]+$/, message: "must be a valid email address")
    |> validate_length(:email, max: 255)
    |> validate_length(:full_name, min: 2, max: 120)
    |> validate_length(:password, min: 8, max: 128)
    |> hash_password()
    |> unique_constraint(:email)
  end

  def role_changeset(user, attrs, role_id) do
    user
    |> cast(attrs, [:is_active])
    |> put_change(:role_id, role_id)
    |> validate_required([:role_id])
  end

  defp hash_password(%{valid?: true, changes: %{password: password}} = changeset) do
    changeset
    |> put_change(:password_hash, Pbkdf2.hash_pwd_salt(password))
    |> delete_change(:password)
  end

  defp hash_password(changeset), do: changeset
end
