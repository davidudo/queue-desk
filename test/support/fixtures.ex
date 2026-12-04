defmodule QueueDesk.Fixtures do
  @moduledoc """
  Test fixtures for QueueDesk.
  """

  alias QueueDesk.Accounts.{Agent, Role, User}
  alias QueueDesk.Repo
  alias QueueDesk.Support.{Queue, Tag, Ticket}

  def ensure_role!(name) do
    case Repo.get_by(Role, name: name) do
      nil -> Repo.insert!(Role.changeset(%Role{}, %{name: name, description: name}))
      role -> role
    end
  end

  def user_fixture(attrs \\ %{}) do
    role_name = Map.get(attrs, :role, "support_agent")
    role = ensure_role!(role_name)
    uniq = System.unique_integer([:positive])

    email = Map.get(attrs, :email, "user#{uniq}@queuedesk.test")
    full_name = Map.get(attrs, :full_name, "Test User #{uniq}")
    password = Map.get(attrs, :password, "QueueDesk!Test2026")

    user =
      %User{}
      |> User.create_changeset(%{email: email, full_name: full_name, password: password}, role.id)
      |> Repo.insert!()

    %Agent{}
    |> Agent.create_changeset(%{department: "Technical Support", max_capacity: 25}, user.id)
    |> Repo.insert!()

    Repo.preload(user, [:role, :agent])
  end

  def queue_fixture(attrs \\ %{}) do
    uniq = System.unique_integer([:positive])

    %Queue{}
    |> Queue.create_changeset(%{
      name: Map.get(attrs, :name, "Queue #{uniq}"),
      slug: Map.get(attrs, :slug, "queue-#{uniq}"),
      description: Map.get(attrs, :description, "Test queue")
    })
    |> Repo.insert!()
  end

  def tag_fixture(attrs \\ %{}) do
    uniq = System.unique_integer([:positive])

    %Tag{}
    |> Tag.changeset(%{
      name: Map.get(attrs, :name, "tag-#{uniq}"),
      color: Map.get(attrs, :color, "#6366f1")
    })
    |> Repo.insert!()
  end

  def ticket_fixture(user, queue, attrs \\ %{}) do
    uniq = System.unique_integer([:positive])

    %Ticket{}
    |> Ticket.create_changeset(
      %{
        subject: Map.get(attrs, :subject, "Webhook timeout #{uniq}"),
        description:
          Map.get(attrs, :description, "Detailed description of the FlowOps incident #{uniq}."),
        priority: Map.get(attrs, :priority, "medium"),
        queue_id: queue.id,
        requester_name: Map.get(attrs, :requester_name, "Alex Mercer"),
        requester_email: Map.get(attrs, :requester_email, "alex@example.com")
      },
      user.id
    )
    |> Repo.insert!()
  end
end
