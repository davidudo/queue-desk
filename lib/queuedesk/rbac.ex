defmodule QueueDesk.RBAC do
  @moduledoc """
  Role-Based Access Control (RBAC) definitions and permission checks.
  """

  @all_permissions ~w(
    dashboard:read
    tickets:read
    tickets:create
    tickets:update
    tickets:assign
    tickets:resolve
    tickets:comment
    queues:read
    queues:manage
    tags:read
    tags:manage
    agents:read
    agents:manage
    users:read
    users:manage
    audit:read
  )

  @role_permissions %{
    "admin" => @all_permissions,
    "supervisor" => ~w(
      dashboard:read
      tickets:read
      tickets:create
      tickets:update
      tickets:assign
      tickets:resolve
      tickets:comment
      queues:read
      queues:manage
      tags:read
      tags:manage
      agents:read
      agents:manage
      users:read
      audit:read
    ),
    "support_agent" => ~w(
      dashboard:read
      tickets:read
      tickets:create
      tickets:update
      tickets:assign
      tickets:resolve
      tickets:comment
      queues:read
      tags:read
      agents:read
    )
  }

  def all_permissions, do: @all_permissions

  def has_permission?(%{role: %{name: role_name}}, permission) do
    has_permission?(role_name, permission)
  end

  def has_permission?(role_name, permission) when is_binary(role_name) do
    permission in Map.get(@role_permissions, role_name, [])
  end

  def has_permission?(_, _), do: false

  def has_any_permission?(user_or_role, permissions) when is_list(permissions) do
    Enum.any?(permissions, &has_permission?(user_or_role, &1))
  end
end
