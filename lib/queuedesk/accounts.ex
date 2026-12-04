defmodule QueueDesk.Accounts do
  @moduledoc """
  Accounts context: authentication, sessions, users, roles, and agents.
  """

  import Ecto.Query
  alias QueueDesk.Accounts.{Agent, Role, Session, User}
  alias QueueDesk.Audit
  alias QueueDesk.Repo

  @session_ttl_seconds 8 * 3600

  def hash_token(token) when is_binary(token) do
    :crypto.hash(:sha256, token) |> Base.encode16(case: :lower)
  end

  def authenticate_user(email, password, meta \\ %{})
      when is_binary(email) and is_binary(password) do
    normalized_email = email |> String.trim() |> String.downcase()

    user =
      User
      |> where([u], u.email == ^normalized_email)
      |> preload([:role, :agent])
      |> Repo.one()

    cond do
      is_nil(user) ->
        Pbkdf2.no_user_verify()
        {:error, :invalid_credentials}

      not user.is_active ->
        {:error, :invalid_credentials}

      not Pbkdf2.verify_pass(password, user.password_hash) ->
        {:error, :invalid_credentials}

      true ->
        token = :crypto.strong_rand_bytes(32) |> Base.url_encode64(padding: false)

        expires_at =
          DateTime.utc_now()
          |> DateTime.add(@session_ttl_seconds, :second)
          |> DateTime.truncate(:second)

        {:ok, session} =
          %Session{}
          |> Session.changeset(%{
            user_id: user.id,
            token_hash: hash_token(token),
            expires_at: expires_at,
            ip_address: meta[:ip_address],
            user_agent: meta[:user_agent]
          })
          |> Repo.insert()

        Audit.log(%{
          actor_id: user.id,
          actor_email: user.email,
          action: "auth.login",
          entity_type: "session",
          entity_id: session.id,
          ip_address: meta[:ip_address]
        })

        {:ok, %{user: user, token: token, expires_at: expires_at}}
    end
  end

  def get_user_by_session_token(token) when is_binary(token) do
    now = DateTime.utc_now()
    token_hash = hash_token(token)

    query =
      from(s in Session,
        join: u in assoc(s, :user),
        where: s.token_hash == ^token_hash,
        where: is_nil(s.revoked_at),
        where: s.expires_at > ^now,
        where: u.is_active == true,
        select: u
      )

    case Repo.one(query) do
      nil -> nil
      user -> Repo.preload(user, [:role, :agent])
    end
  end

  def get_user_by_session_token(_), do: nil

  def revoke_session(token, actor \\ nil, ip_address \\ nil) when is_binary(token) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)
    token_hash = hash_token(token)

    from(s in Session, where: s.token_hash == ^token_hash and is_nil(s.revoked_at))
    |> Repo.update_all(set: [revoked_at: now])

    if actor do
      Audit.log(%{
        actor_id: actor.id,
        actor_email: actor.email,
        action: "auth.logout",
        entity_type: "session",
        ip_address: ip_address
      })
    end

    :ok
  end

  def get_user(id) do
    User
    |> Repo.get(id)
    |> Repo.preload([:role, :agent])
  end

  def list_users do
    from(u in User,
      join: r in assoc(u, :role),
      left_join: a in assoc(u, :agent),
      preload: [role: r, agent: a],
      order_by: [asc: u.full_name]
    )
    |> Repo.all()
  end

  def create_user(attrs, actor, ip_address \\ nil) do
    role_name = attrs["role"] || attrs[:role] || "support_agent"

    with %Role{} = role <- Repo.get_by(Role, name: role_name) || {:error, :invalid_role},
         {:ok, %{user: user}} <-
           Repo.transaction(fn ->
             case %User{} |> User.create_changeset(attrs, role.id) |> Repo.insert() do
               {:ok, user} ->
                 department = attrs["department"] || attrs[:department] || "General Support"

                 case %Agent{}
                      |> Agent.create_changeset(%{department: department}, user.id)
                      |> Repo.insert() do
                   {:ok, _agent} ->
                     %{user: Repo.preload(user, [:role, :agent])}

                   {:error, changeset} ->
                     Repo.rollback(changeset)
                 end

               {:error, changeset} ->
                 Repo.rollback(changeset)
             end
           end) do
      Audit.log(%{
        actor_id: actor.id,
        actor_email: actor.email,
        action: "user.created",
        entity_type: "user",
        entity_id: user.id,
        metadata: %{email: user.email, role: user.role.name},
        ip_address: ip_address
      })

      {:ok, user}
    end
  end

  def update_user_role(user_id, attrs, actor, ip_address \\ nil) do
    role_name = attrs["role"] || attrs[:role]

    with %User{} = user <- Repo.get(User, user_id) || {:error, :not_found},
         %Role{} = role <- Repo.get_by(Role, name: role_name) || {:error, :invalid_role},
         {:ok, updated} <- user |> User.role_changeset(attrs, role.id) |> Repo.update() do
      updated = Repo.preload(updated, [:role, :agent], force: true)

      Audit.log(%{
        actor_id: actor.id,
        actor_email: actor.email,
        action: "user.role_updated",
        entity_type: "user",
        entity_id: updated.id,
        metadata: %{role: updated.role.name, is_active: updated.is_active},
        ip_address: ip_address
      })

      {:ok, updated}
    end
  end

  def list_agents do
    from(a in Agent,
      join: u in assoc(a, :user),
      join: r in assoc(u, :role),
      preload: [user: {u, role: r}],
      order_by: [asc: u.full_name]
    )
    |> Repo.all()
  end

  def update_agent(agent_id, attrs, actor, ip_address \\ nil) do
    with %Agent{} = agent <- Repo.get(Agent, agent_id) || {:error, :not_found},
         {:ok, updated} <- agent |> Agent.update_changeset(attrs) |> Repo.update() do
      updated = Repo.preload(updated, user: :role)

      Audit.log(%{
        actor_id: actor.id,
        actor_email: actor.email,
        action: "agent.updated",
        entity_type: "agent",
        entity_id: updated.id,
        metadata: %{
          department: updated.department,
          max_capacity: updated.max_capacity,
          is_available: updated.is_available
        },
        ip_address: ip_address
      })

      {:ok, updated}
    end
  end
end
